# service/complex_ask.py
"""
단지 묻기(2026-12-24, 임장 노트 지도 "주변시설" 아래).

"초등학교 가깝고 신축인 대단지" 처럼 물으면, 지금 고른 탭(아파트 · 오피스텔 · 연립다세대)의 단지 전체에서
그 조건에 맞는 곳을 골라 준다. 재료는 비슷한 단지 색인(`service/similar_complex.py`)이 이미 메모리에 만들어 둔
단지별 특징 12개(평당가 · 전세가율 · 연식 · 평형 · 규모 · 거래량 · 초등학교 · 중학교 · 공원 · 버스정류장 ·
편의점 · 병원 거리)다. 새로 DB 를 읽지 않는다.

- **질문을 조건으로 바꾸는 일을 AI 가 한다.** 질문을 조각으로 나눠 문장 임베딩(multilingual-e5-small,
  이 서버에서 직접 돌린다 — 유료 AI API 를 쓰지 않는다)으로 조건 목록의 예시 말과 견주고, 가장 가까운
  조건을 고른다. 그래서 "숲세권" → 공원 가까움, "갭 작은" → 전세가율 높음, "구축" → 오래된 단지처럼
  적어 두지 않은 말도 알아듣는다.
- **자주 쓰는 말은 낱말 규칙(`KEYWORDS`)으로 먼저 잡는다**(같은 날 사용자 지적: "너무 인식되지않는 말들이 많아").
  임베딩만으로는 104개 시험 질문 중 63개만 맞았다 — "학세권" · "교통 편한" · "고급" · "원룸" 같은 짧은 말이 문턱을
  넘지 못했다. 규칙에 걸린 말은 확실하게 받고, 규칙이 못 잡은 나머지만 임베딩으로 견준다.
- **자료가 없는 조건은 억지로 엮지 않는다.** 지하철역 · 조용함 · 학원가 · 전망 · 관리 · 주차는 자료가 없어
  "자료가 없어 빼고 찾았다" 로 돌려주고, 어느 조건에도 가깝지 않은 말은 "알아듣지 못한 말" 로 돌려준다.
- 숫자(10억 이하 · 34평 · 30평대 · 2015년 이후 · 10년 이내)와 지역 이름(시도 · 시군구 · 읍면동)은 글자로 읽는다.
  숫자를 임베딩으로 견주면 "34평" 이 "작은 평수" 에도 "대형 평형" 에도 비슷하게 재어진다(실측).
- **규칙 · 임베딩이 못 읽은 말만 작은 언어 모델에게 맡긴다**(`service/llm_reader.py`, Qwen3 1.7B, 2026-12-24 사용자
  요청 "작은 언어 모델 방식을 시험해보고싶어" 뒤 메모리를 올리고 붙였다). 모델이 고른 조건은 `by: "llm"` 을 단다.
  모델이 없거나 바쁘거나 늦으면 규칙 결과만 쓴다. 처음 보는 질문 50개에서 규칙 42 → 규칙 + 모델 43 이었다.
- **가격을 예측하지 않는다.** 가격 조건은 최근 2년 거래의 대표 평형 가운데값(평당가 × 대표 평형)으로 거른다.
- 순위는 조건마다 "그 탭 단지 전체에서 상위 몇 % 인지"(0 ~ 1)를 낸 뒤 평균과 가장 약한 조건을 함께 본다.
  처음에는 표준화 값(z)을 더했더니 초등학교까지 0m 인 1984년 단지가 "신축 대단지" 질문에서 1위였다 —
  한 조건이 끝없이 크게 재어져 나머지를 덮었다(실측). 조건이 없으면 거래가 많은 순이다.
"""
import logging
import re
import threading
import time
from collections import deque
from datetime import datetime, timedelta, timezone

import numpy as np

from service.similar_complex import FEATURES, KINDS, MIN_RENTS, similar_index
from service.text_embedder import MODEL_NAME, embedder
from service.llm_reader import llm_reader

logger = logging.getLogger("uvicorn")

KST = timezone(timedelta(hours=9))
QUESTION_MAX = 100
LIMIT_DEFAULT = 20
LIMIT_MAX = 50
PER_MINUTE = 40          # 한 곳(IP)에서 1분에 물을 수 있는 수
# 조각이 조건으로 받아들여지는 기준(코사인). e5 는 점수가 0.8 ~ 1.0 에 몰려 있어 문턱이 높다.
# 로컬 실측: "싼" 0.924 · "넓은" 0.936 · "작은" 0.916 은 맞고, "좋은" 0.898 · "관리" 0.886 · "34평" 0.896 은
# 엉뚱한 조건에 가까워 버려야 했다.
ACCEPT = 0.915
# 가장 가까운 조건이 다른 조건보다 이만큼은 더 가까워야 한다(둘이 비슷하면 어느 쪽인지 모르는 말이다).
MARGIN = 0.02

FEATURE_INDEX = {key: i for i, (key, _, _) in enumerate(FEATURES)}
FEATURE_WEIGHT = {key: w for key, _, w in FEATURES}

# (조건 이름, 특징, 방향, 예시 말). 방향 +1 = 값이 클수록, -1 = 작을수록(거리는 가까울수록) 맞는다.
# 이름의 {size_high} 같은 자리는 매물 종류에 따라 바꾼다(오피스텔 · 빌라는 "단지 규모" 대신 "대지 넓이").
INTENTS = [
    # 시설 이름만 적은 예시 말("공원")도 둔다 — "~가까운 곳" 끼리는 서로 0.9 넘게 닮아서, 그것만 있으면
    # "공원 가깝고" 가 초등학교 가까움과 0.02 차이도 안 나 버려졌다(빌라 탭 실측).
    ("초등학교 가까움", "elem_m", -1, ["초등학교가 가까운 곳", "초등학교", "초품아", "아이 학교 보내기 좋은 곳", "학군이 좋은 곳"]),
    ("중학교 가까움", "mid_m", -1, ["중학교가 가까운 곳", "중학교", "중학교 근처"]),
    ("공원 가까움", "park_m", -1, ["공원이 가까운 곳", "공원", "숲세권", "산책하기 좋은 곳"]),
    ("버스정류장 가까움", "bus_m", -1, ["버스 정류장이 가까운 곳", "버스 정류장", "버스 타기 편한 곳"]),
    ("편의점 가까움", "conv_m", -1, ["편의점이 가까운 곳", "편의점", "슬세권", "생활 편의시설이 가까운 곳"]),
    ("병원 가까움", "hosp_m", -1, ["병원이 가까운 곳", "병원", "의료시설 근처"]),
    ("{age_low}", "age", -1, ["신축", "새 아파트", "새 집", "지은 지 얼마 안 된 곳"]),
    ("{age_high}", "age", 1, ["구축", "오래된 아파트", "오래된 곳", "오래돼서", "낡은 곳", "재건축 기대되는 곳"]),
    ("평당가 낮음", "price", -1, ["저렴한 곳", "싼 곳", "싸고", "가성비 좋은 곳", "가격이 낮은 곳"]),
    ("평당가 높음", "price", 1, ["비싼 아파트", "고가 단지", "부촌"]),
    ("{size_high}", "size", 1, ["대단지", "세대수가 많은 단지"]),
    ("{size_low}", "size", -1, ["나홀로 아파트", "소규모 단지"]),
    # 임베딩은 반대말을 거의 같게 본다("큰 평수" 가 "작은 평수" 에 더 가까웠다 — 실측). 양쪽에 같은 꼴의 말을
    # 함께 둬야 제 짝이 이긴다.
    ("큰 평형", "pyeong", 1, ["넓은 평수", "큰 평수", "넓은 집", "큰 집", "대형 평형"]),
    ("작은 평형", "pyeong", -1, ["작은 평수", "좁은 평수", "작은 집", "소형 평형"]),
    ("전세가율 높음", "jeonse", 1, ["전세가율이 높은 곳", "갭이 작은 곳"]),
    ("전세가율 낮음", "jeonse", -1, ["전세가율이 낮은 곳", "깡통전세 걱정 없는 곳", "전세 안전한 곳"]),
    ("거래 많음", "volume", 1, ["거래가 많은 곳", "거래가 활발한 단지"]),
]
# 사람들이 자주 묻지만 자료가 없는 조건. 같은 방식으로 견줘, 여기에 가장 가까우면 "자료 없음" 으로 알린다
# (없으면 "역세권" 이 편의점 가까움으로, "조용한" 이 넓은 평형으로 엮였다 — 실측).
UNSUPPORTED = [
    ("지하철역 거리", ["지하철역이 가까운 곳", "역세권", "전철역 가까운 곳"]),
    ("소음", ["조용한 곳", "소음이 적은 곳"]),
    ("학원가", ["학원가", "학원이 많은 곳"]),
    ("전망", ["한강뷰", "전망이 좋은 곳"]),
    ("관리 상태", ["관리가 잘 되는 곳"]),
    ("주차", ["주차가 편한 곳"]),
    ("대형마트 · 백화점 거리", ["마트가 가까운 곳", "백화점 근처"]),
    ("브랜드", ["브랜드 아파트"]),
    ("층 · 향", ["남향", "고층"]),
    ("어린이집 · 유치원 거리", ["어린이집 가까운 곳", "유치원 근처"]),
    ("고등학교 거리", ["고등학교 가까운 곳"]),
    ("대학교 거리", ["대학교 근처"]),
    ("치안", ["치안이 좋은 곳"]),
    ("관리비", ["관리비가 싼 곳"]),
    ("개발 호재", ["호재가 있는 곳", "개발 계획"]),
]

# 자주 쓰는 말의 낱말 규칙. 조각 안에서 가장 긴 것부터 겹치지 않게 고른다 — 그래서 "갭 작은" 이 "작은"(작은 평형)을,
# "작은 단지" 가 "작은" 을, "비싼" 이 "싼" 을, "대형마트" 가 "대형" 을 먼저 가져간다. 키는 INTENTS 의 이름(자리 표시
# 그대로) 또는 UNSUPPORTED 의 이름이다. 걸리지 않은 말은 임베딩이 맡는다.
KEYWORDS = {
    "초등학교 가까움": [r"초등\s*학교", r"초등", r"초품아", r"학군", r"학세권", r"(?<![중등고대])학교",
                    r"(?:애|아이|아기|자녀|애들|아이들|자식)\S*\s*(?:키우|기르|키울|보내)\S*(?:\s*좋\S*)?",
                    r"(?:키우|기르)기\s*좋\S*", r"육아", r"교육\s*환경"],
    "중학교 가까움": [r"중\s*학교", r"중학", r"중품아"],
    "공원 가까움": [r"반려\s*(?:견|동물|묘)\S*", r"강아지\S*", r"(?<![가-힣])개\s*(?:키우|산책)\S*",r"(?:(?:큰|넓은)\s*)?공원", r"숲세권", r"공세권", r"숲", r"녹지", r"산책\S*", r"자연\S*", r"둘레길", r"초록",
                 r"(?:녹지|공원|숲)\s*(?:이\s*|가\s*)?(?:많|넓|크|큰)\S*"],
    "버스정류장 가까움": [r"버스\S*(?:\s*(?:타기|이용)\s*(?:편|좋)\S*)?", r"버세권", r"정류장", r"출퇴근\S*(?:\s*(?:편|좋)\S*)?",
                    r"통근", r"(?:대중)?교통(?:이|은|도)?(?:\s*(?:편리|편하|편한|좋)\S*)?"],
    "편의점 가까움": [r"(?:살기|생활하기|지내기)\s*(?:편|편리)\S*",r"편의점", r"편세권", r"슬세권", r"편의\s*시설", r"상권", r"상가", r"인프라", r"편리\S*",
                  r"생활(?:이)?(?:\s*(?:편리|편하|편한|좋|인프라|시설|권)\S*)?"],
    "병원 가까움": [r"(?:(?:큰|대형|대학|종합)\s*)?병원", r"병세권", r"의료\S*", r"응급실", r"어르신", r"노인", r"(?:노)?부모\S*",
                 r"모시\S*", r"노후\s*(?:생활|대비)"],
    "{age_low}": [r"준?신축", r"새\s*(?:아파트|집|건물|단지|오피스텔|빌라)", r"새집", r"새로\s*(?:지은|생긴|지어진|들어선|분양)\S*", r"신규",
                  r"(?:생긴|지어진|입주한)\s*지\s*(?:얼마|오래)\s*안\s*\S*",
                  r"(?:최근|요즘|얼마\s*안\s*돼)\S*\s*지은", r"지은\s*지\s*(?:얼마|오래)\s*안\s*\S*",
                  r"지은\s*지\s*몇\s*년\s*안\s*\S*", r"연식\s*(?:이\s*)?(?:짧|좋|최근|새|얼마\s*안)\S*", r"최신", r"깨끗한"],
    "{age_high}": [r"구축", r"오래\s*된", r"오래돼\S*", r"오래되\S*", r"낡\S*", r"노후(?!\s*(?:생활|대비))\S*", r"재건축\S*",
                   r"재개발\S*", r"리모델링\S*", r"연식\s*(?:이\s*)?(?:오래|많|있)\S*", r"옛날",
                   r"지은\s*지\s*오래(?!\s*안)\S*"],
    "평당가 낮음": [r"(?:예산|돈|자금|여유|형편)\S*\s*(?:이\s*|가\s*)?(?:넉넉하지\s*않|많지\s*않|적|부족|없|빠듯|모자)\S*",
                 r"(?:가격|값|돈)\s*대비\S*", r"저렴\S*", r"싼", r"싸\S*", r"값싼", r"가성비\S*", r"저평가\S*", r"합리적\S*", r"저가", r"착한",
                 r"(?:가격|값|평당가|평단가|시세)\s*(?:이\s*|가\s*)?(?:착한|착하|낮|싼|싸|저렴|합리)\S*",
                 r"부담\s*(?:없|적|덜)\S*"],
    "평당가 높음": [r"비싸\S*", r"비싼", r"고가", r"고급\S*", r"부촌", r"부자\S*", r"대장\S*", r"럭셔리", r"프리미엄",
                 r"하이엔드", r"상급지", r"(?:가격|값|평당가|평단가|시세)\s*(?:이\s*|가\s*)?(?:높|비싸|비싼)\S*"],
    "{size_high}": [r"대단지", r"대규모\S*", r"매머드", r"(?:큰|대형)\s*(?:단지|규모)\S*", r"단지\s*(?:가\s*)?(?:큰|크|넓)\S*",
                    r"규모\s*(?:가\s*)?(?:큰|크)\S*", r"세대\s*수?\s*(?:가\s*)?많\S*", r"(?:[5-9]\d{2}|\d{4})\s*세대\S*(?:\s*이상)?"],
    "{size_low}": [r"소규모\S*", r"나홀로", r"(?:작은|소)\s*(?:단지|규모)\S*", r"단지\s*(?:가\s*)?작\S*", r"세대\s*수?\s*(?:가\s*)?적\S*",
                   r"한\s*동짜리"],
    "큰 평형": [r"넓\S*", r"(?:큰|대형)\s*평\S*", r"평수\s*(?:가\s*)?(?:넓|큰|크)\S*", r"대형", r"큰\s*집",
              r"방\s*(?:이\s*)?(?:많|넉넉|[3-5]\s*개)\S*", r"(?:[3-6]인|다자녀|대)\s*가족\S*", r"가족\S*"],
    "작은 평형": [r"작은\s*평\S*", r"(?:중)?소형\S*", r"좁\S*", r"평수\s*(?:가\s*)?(?:작|좁)\S*", r"작지(?=\s*않)", r"원룸", r"투룸",
              r"1인\S*", r"혼자", r"신혼\S*", r"작은\s*집", r"싱글", r"자취", r"작은"],
    "전세가율 높음": [r"전세\s*(?:를\s*)?(?:놓|주)\S*",r"전세가율\s*(?:이\s*)?(?:높|큰)\S*", r"갭\s*(?:이\s*)?(?:작|적|좁|없)\S*", r"갭\s*투자\S*", r"전세\s*(?:를\s*)?(?:끼|안고)\S*", r"갭투\S*",
                  r"소액\s*투자\S*", r"적은\s*돈\S*", r"투자금\s*(?:이\s*)?(?:적|작)\S*"],
    "전세가율 낮음": [r"전세가율\s*(?:이\s*)?(?:낮|작)\S*", r"깡통\S*", r"전세\s*(?:가\s*)?(?:안전|안심)\S*", r"전세\s*사기",
                  r"역전세", r"보증금\s*(?:떼일|안전)\S*"],
    "거래 많음": [r"(?:되)?팔기\s*(?:쉬|좋|편)\S*", r"매도\S*\s*(?:쉬|좋|편)\S*",r"거래\s*(?:가\s*)?(?:잘|많|활발|잦|꾸준|빈번|자주)\S*", r"손바뀜\S*", r"(?:많이|자주)\s*찾\S*", r"거래량\S*", r"인기\S*", r"환금성\S*", r"잘\s*팔리\S*",
              r"수요\s*(?:가\s*)?많\S*", r"선호\S*", r"매매\s*(?:가\s*)?(?:많|활발)\S*"],
    "지하철역 거리": [r"초?역세권", r"지하철\S*", r"전철\S*", r"(?:^|(?<=\s))역(?=$|\s|이|에|과|까지|근처|가까|앞|주변)",
                  r"(?:GTX|gtx)\S*"],
    "소음": [r"조용\S*", r"소음\S*", r"시끄럽\S*", r"한적\S*", r"층간\s*소음"],
    "학원가": [r"학원\S*"],
    "전망": [r"(?<![리터])뷰", r"전망\S*", r"조망\S*", r"한강\s*(?:뷰|조망|전망|보이|이\s*보이)\S*", r"바다", r"오션"],
    "관리 상태": [r"관리(?!비)\S*"],
    "주차": [r"주차\S*"],
    "대형마트 · 백화점 거리": [r"(?:대형\s*)?(?<!스)마트", r"이마트|홈플러스|코스트코", r"백화점", r"몰세권", r"쇼핑\S*", r"스세권"],
    "브랜드": [r"브랜드\S*", r"래미안", r"자이", r"힐스테이트", r"푸르지오", r"아이파크", r"롯데캐슬", r"e편한세상", r"더샵"],
    "층 · 향": [r"[남동서북]향", r"(?:고|저|로얄|중)층"],
    "어린이집 · 유치원 거리": [r"어린이집", r"유치원"],
    "고등학교 거리": [r"고등\s*학교", r"고교"],
    "대학교 거리": [r"대학교\S*", r"대학가", r"캠퍼스"],
    "치안": [r"치안\S*", r"안전한\s*동네", r"(?:CCTV|cctv)"],
    "관리비": [r"관리비\S*(?:\s*(?:가\s*)?(?:싼|저렴|적|낮)\S*)?"],
    "개발 호재": [r"호재\S*", r"개발\s*계획"],
}
# 낱말 규칙에 걸린 조각에서 남은 말 가운데 조건이 아닌 것(꾸밈 · 조사 · 부탁하는 말). 이것만 남으면 그냥 버린다.
# 자료는 없지만 가까운 자료로 대신 찾을 수 있는 말. (자료 없는 조건 이름, 대신 쓰는 조건 이름, 낱말 규칙).
# "공기 좋은 아파트" 를 "모르는 말" 로 끝내면 쓸 수 있는 답이 없다(2026-12-24 사용자 지적: "공기 좋은 아파트 추천 해줘
# 이런식은 인식이 되지않는거야?"). 대기질 자료가 없어 공원 거리로 대신 찾고, 응답의 unsupported 에 `instead` 를 붙여
# 화면이 "공기 질 자료는 없어 공원 가까운 곳으로 대신 찾았습니다" 를 적게 한다 — 대신 찾았다는 사실을 숨기지 않는다.
PROXIES = [
    ("공기 질", "공원 가까움", [r"공기\S*(?:\s*(?:좋|맑|깨끗|쾌적)\S*)?", r"미세\s*먼지\S*(?:\s*(?:적|없|덜|낮)\S*)?",
                            r"대기\s*(?:질|오염)\S*(?:\s*(?:좋|적|낮)\S*)?", r"쾌적\S*", r"맑은",
                            r"(?:주거\s*)?환경\s*(?:이\s*)?(?:좋|쾌적|깨끗)\S*", r"공해\s*(?:가\s*)?(?:없|적)\S*"]),
    # 산 · 하천 위치 자료가 없다(map 스키마에 없음). 도시공원 표에는 산자락 근린공원 · 수변공원이 많아 가장 가깝다.
    ("산", "공원 가까움", [r"(?<![가-힣])(?:뒷)?산(?=$|\s|이|에|을|과|자락|아래|밑|근처|주변|옆|앞|가까)", r"뒷산",
                        r"등산\S*", r"산자락", r"계곡\S*", r"(?<![가-힣])숲속"]),
    ("하천 · 호수", "공원 가까움", [r"한강(?!\s*(?:뷰|조망|전망|보이|이\s*보이))\S*", r"호수\S*", r"하천\S*", r"천변", r"강변", r"개천\S*", r"냇가", r"수변\S*",
                                r"(?<![가-힣])강(?=$|\s|이|가|에|을|과|근처|주변|옆|앞|가까)"]),
]
# 자료가 없는 장소(회사 · 시청 · 대학교 …)를 "X 근처" 로 물으면 "알아듣지 못한 말" 대신 "X 위치 자료가 없다" 로 알린다
PLACE_STOP = {"우리", "우리집", "저희", "여기", "거기", "저기", "내", "제", "그", "이", "저", "동네", "지역", "근처", "주변"}
PLACE_NEAR = re.compile(r"^(\S{1,8}?)(?:이|가|은|는|랑|과|와)?\s*(?:주변|근처|가까운|가깝고|가까이|가까웠으면|옆|앞|인근|근방|부근|도보|걸어서)")
GENERIC = {
    "가까운", "가깝고", "가까이", "가깝게", "가까워", "가까운데", "근처", "근처에", "주변", "주변에", "인근", "옆", "옆에", "앞",
    "도보", "도보권", "좋은", "좋고", "좋아", "좋게", "좋은데", "많은", "많고", "많이", "편한", "편하고", "있는", "있고", "있으면",
    "위주", "곳", "데", "동네", "지역", "쪽", "이면", "인", "이고", "이랑", "랑", "하고", "와", "과", "이", "가", "은", "는", "을",
    "를", "도", "에", "의", "로", "으로", "에서", "살기", "살", "사는", "곳이", "곳으로", "용", "위한", "하기", "하는", "된", "되는",
    "괜찮은", "적당한", "정도", "좀", "더", "가장", "제일", "아주", "매우", "너무", "엄청", "진짜", "잘", "할", "만한", "만", "쪽으로",
}
# 조건이 아닌 막연한 말. 조각이 이것과 GENERIC 뿐이면 모르는 말로 띄우지 않고 조용히 버린다
# ("전세 끼고 사기 좋은 곳" 의 "사기 좋은" 까지 모른다고 하면 알아들은 것도 의심하게 된다).
VAGUE = {"사기", "살기", "투자하기", "투자", "살", "사는", "살고", "싶은", "싶어", "괜찮", "무난한", "괜찮은곳", "좋은곳"}
# 부탁하는 말("추천해줘" · "찾아주세요" · "있을까?")은 조건이 아니다 — 남으면 "알아듣지 못한 말" 로 보였다.
REQUEST = re.compile(r"^(?:추천|찾아|알려|보여|있을|있나|있어|있니|있는지|어디|뭐|무엇|해줘|해주세요|부탁|원해|원함|싶어|싶은|궁금|골라|뽑아)\S*[?？!.]*$")

# 질문을 조건 조각으로 나누는 자리: 쉼표 · 그리고 · "~고 " · "~면서 "
SPLIT = re.compile(r"\s*(?:,|，|/|\+|&|그리고|및)\s*|(?<=[가-힣]고)\s+|(?<=면서)\s+")
# 조건이 아닌 말(조각을 만들 때 뺀다). "아파트" 하나만 남으면 "신축" 에 0.937 로 가깝게 재어졌다(실측).
FILLER = {
    "곳", "데", "단지", "아파트", "오피스텔", "빌라", "집", "추천", "추천해줘", "알려줘", "찾아줘", "보여줘",
    "어디", "어디야", "좀", "곳은", "곳을", "데가", "있는", "인", "중에", "중", "근처", "주변", "쪽",
}
REGION_TAIL = re.compile(r"(에서|에|의|쪽|근처|주변)$")
# 이 말 앞의 조건은 반대로 읽는다("대단지 아니고 소규모" → 소규모). 임베딩은 부정을 거의 못 읽는다 —
# 그대로 두면 "대단지 아니고" 가 대단지로 잡혔다(실측).
NEGATION = {"아니고", "아닌", "아니면서", "말고", "빼고", "제외", "제외하고", "싫어", "싫은", "싫고", "않은", "않고", "않는"}
NEGATION_RE = re.compile(r"(아니고|아닌|아니면서|말고|빼고|제외|싫|지\s*않)")
# 꾸미는 말(가까운 · 넓은 · 싼 · 신축인 · 가깝고)의 끝 글자. 꾸미는 말 둘을 한 조각으로 묶지 않는다 —
# "가까운 넓은" 이 공원 가까움으로 또렷하게 잡혀 그 안의 "넓은"(큰 평형)을 덮어 버렸다(실측).
MODIFIER_END = set("은는운인한던고된린진쁜싼큰운울른")

# 숫자 조건
PRICE = re.compile(r"(\d+(?:\.\d+)?)\s*억(?:\s*(\d)\s*천)?(?:\s*원)?\s*(이하|아래|미만|이내|안쪽|밑|까지|이상|넘는|초과|부터|대)?")
PYEONG = re.compile(r"(\d{2,3})\s*평\s*(대|형대|형)?\s*(이상|넘는|초과|이하|미만|이내|아래)?")
BUILT_AFTER = re.compile(r"((?:19|20)\d{2})\s*년\s*(이후|이상|부터|넘어|후)")
DECADE = re.compile(r"((?:19|20)?\d0)\s*년대(?:\s*(?:에|초|중반|후반|말))?(?:\s*(?:지은|지어진|준공된?|입주한?))?")
AGE_WITHIN = re.compile(r"(?:준공|지은\s*지|지어진\s*지|입주(?:한\s*지)?|연식)?\s*(\d{1,2})\s*년\s*(이내|안|미만|이하|안쪽)(?:\s*(?:된|되는|짜리|인))?")


def _now() -> datetime:
    return datetime.now(KST)


def _eok(manwon: float) -> str:
    eok = manwon / 10000
    return f"{eok:.1f}억".replace(".0억", "억") if eok >= 1 else f"{int(round(manwon)):,}만"


class ComplexAsk:
    def __init__(self):
        self._lock = threading.Lock()
        self._intent_vectors = None   # (벡터, 조각마다 조건 번호, 조건 목록)
        self._regions = {}            # 종류 → (만든 시각, 지역 이름표)
        self._ranks = {}              # 종류 → (만든 시각, 특징별 백분위 행렬)
        self._recent = {}
        self._day = None
        self._questions_today = 0
        self._total_ms_today = 0
        self._last_question_at = None

    # ---------- 상태 ----------

    def status(self) -> dict:
        files = embedder.files_present()
        types = []
        for kind in ("apt", "offi", "rh"):
            st = similar_index._kind_status(kind)
            types.append({
                "type": kind,
                "property_type": st["property_type"],
                "label": st["label"],
                "ready": bool(st["ready"]) and files and not embedder.load_error,
                "reason": st["reason"] if st["ready"] is False else ("MODEL_MISSING" if not files else "READY"),
                "complexes": st.get("complexes", 0),
            })
        if not files:
            reason = "MODEL_MISSING"
        elif embedder.load_error:
            reason = "LOAD_FAILED"
        elif any(t["ready"] for t in types):
            reason = "READY"
        else:
            reason = types[0]["reason"]
        with self._lock:
            self._roll_day()
            asked = self._questions_today
            avg = round(self._total_ms_today / asked) if asked else None
            last = self._last_question_at
        return {
            "ready": reason == "READY",
            "reason": reason,
            "model": MODEL_NAME,
            "model_loaded": embedder.loaded,
            "questions_today": asked,
            "avg_ms_today": avg,
            "last_question_at": last.strftime("%Y-%m-%d %H:%M:%S") if last else None,
            "types": types,
            "llm": llm_reader.status(),
        }

    def _roll_day(self):
        today = _now().strftime("%Y-%m-%d")
        if today != self._day:
            self._day = today
            self._questions_today = 0
            self._total_ms_today = 0

    def allow(self, client: str) -> bool:
        now = time.monotonic()
        with self._lock:
            stamps = self._recent.setdefault(client, deque())
            while stamps and now - stamps[0] > 60:
                stamps.popleft()
            if len(stamps) >= PER_MINUTE:
                return False
            stamps.append(now)
            if len(self._recent) > 5000:
                self._recent = {k: v for k, v in self._recent.items() if v and now - v[-1] <= 60}
            return True

    # ---------- 조건 목록 ----------

    def _intents(self):
        if self._intent_vectors is None:
            entries = [("intent", i, p) for i, (_, _, _, ps) in enumerate(INTENTS) for p in ps]
            entries += [("unsupported", i, p) for i, (_, ps) in enumerate(UNSUPPORTED) for p in ps]
            vectors = embedder.embed([p for _, _, p in entries], True)
            self._intent_vectors = (vectors, [(kind, i) for kind, i, _ in entries])
        return self._intent_vectors

    @staticmethod
    def _opposite(owner):
        """같은 특징의 반대 방향 조건. 없으면 None."""
        kind, idx = owner
        if kind != "intent":
            return None
        _, feature, direction, _ = INTENTS[idx]
        for j, (_, f, d, _) in enumerate(INTENTS):
            if f == feature and d == -direction:
                return ("intent", j)
        return None

    @staticmethod
    def _label(template: str, k: dict) -> str:
        size_high, size_low = k["size_words"]
        age_high, age_low = k.get("age_words") or ("오래된 단지", "신축")
        return template.format(size_high=size_high, size_low=size_low, age_high=age_high, age_low=age_low)

    def _percentiles(self, data) -> np.ndarray:
        """특징마다 단지 전체에서의 백분위(0 = 가장 작음, 1 = 가장 큼). 색인이 바뀔 때만 다시 센다."""
        kind = data["kind"]
        cached = self._ranks.get(kind)
        if cached and cached[0] == data["built_at"]:
            return cached[1]
        x = data["x"]
        n = x.shape[0]
        pct = np.empty_like(x, dtype=np.float32)
        for col in range(x.shape[1]):
            order = np.argsort(x[:, col], kind="stable")
            ranks = np.empty(n, dtype=np.float32)
            ranks[order] = np.arange(n, dtype=np.float32)
            # 같은 값(채워 넣은 가운데값 · 거리 상한)은 같은 백분위로 — 순서만으로 나누면 우연히 앞뒤가 갈린다
            values = x[:, col]
            uniq, inverse = np.unique(values, return_inverse=True)
            mean_rank = np.bincount(inverse, weights=ranks) / np.bincount(inverse)
            pct[:, col] = mean_rank[inverse] / max(1, n - 1)
        self._ranks[kind] = (data["built_at"], pct)
        return pct

    # ---------- 지역 이름 ----------

    def _region_names(self, data) -> dict:
        kind = data["kind"]
        cached = self._regions.get(kind)
        if cached and cached[0] == data["built_at"]:
            return cached[1]
        sido, sgg, umd, stems = {}, {}, {}, {}
        for code, name in data["sido_names"].items():
            name = str(name or "")
            aliases = {name, name[:2]}
            # 충청북도 → 충북, 경상남도 → 경남 (네 글자 '도' 만)
            if len(name) == 4 and name.endswith("도"):
                aliases.add(name[0] + name[2])
            for a in aliases:
                if len(a) >= 2:
                    sido.setdefault(a, set()).add(code)
        for r in data["items"]:
            name = str(r.get("sgg_nm") or "")
            for part in {name, name.replace(" ", ""), *name.split()}:
                if len(part) >= 2 and part[-1] in "시군구":
                    sgg.setdefault(part, set()).add(r["sgg_cd"])
                    stem = part[:-1]
                    if len(stem) >= 2:
                        stems.setdefault(stem, set()).add(r["sgg_cd"])
            u = str(r.get("umd_nm") or "")
            if len(u) >= 2 and u[-1] in "동읍면가리로":
                umd.setdefault(u, set()).add(r["sgg_cd"])
        for stem, codes in stems.items():
            # 시도 별칭("광주" · "부산")과 같은 꼴은 시도로 둔다
            if stem not in sido:
                sgg.setdefault(stem, codes)
        names = {"sido": sido, "sgg": sgg, "umd": umd}
        self._regions[kind] = (data["built_at"], names)
        return names

    def _find_regions(self, data, question: str):
        """질문 속 지역 이름을 찾아 (거르개, 알아들은 지역, 지역을 뺀 질문)을 돌려준다."""
        names = self._region_names(data)
        found = {"sido": set(), "sgg": set(), "umd": []}
        labels = []
        rest = []
        for word in question.split():
            core = REGION_TAIL.sub("", word)
            if core in names["sido"]:
                found["sido"] |= names["sido"][core]
                labels.append(core)
            elif core in names["sgg"]:
                found["sgg"] |= names["sgg"][core]
                labels.append(core)
            elif core in names["umd"]:
                found["umd"].append(core)
                labels.append(core)
            else:
                rest.append(word)
        return found, labels, " ".join(rest)

    # ---------- 숫자 조건 ----------

    @staticmethod
    def _numbers(question: str):
        filters = []
        text = question

        def cut(match):
            nonlocal text
            text = text.replace(match.group(0), " ", 1)

        for m in PRICE.finditer(question):
            value = float(m.group(1)) * 10000 + (int(m.group(2)) * 1000 if m.group(2) else 0)
            word = m.group(3) or ""
            if word in ("이상", "넘는", "초과", "부터"):
                filters.append(("price_min", value, f"대표 평형 {_eok(value)} 이상"))
            elif word == "대":
                filters.append(("price_min", value, f"대표 평형 {_eok(value)}대"))
                filters.append(("price_max", value + 10000, ""))
            else:
                filters.append(("price_max", value, f"대표 평형 {_eok(value)} 이하"))
            cut(m)
        for m in PYEONG.finditer(question):
            p = int(m.group(1))
            if not 5 <= p <= 120:
                continue
            band, word = m.group(2) or "", m.group(3) or ""
            if word in ("이상", "넘는", "초과"):
                filters.append(("pyeong_min", p, f"{p}평 이상"))
            elif word in ("이하", "미만", "이내", "아래"):
                filters.append(("pyeong_max", p, f"{p}평 이하"))
            elif band in ("대", "형대"):
                lo = p // 10 * 10
                filters.append(("pyeong_min", lo, f"{lo}평대"))
                filters.append(("pyeong_max", lo + 9, ""))
            else:
                filters.append(("pyeong_min", p - 2, f"{p}평 안팎"))
                filters.append(("pyeong_max", p + 2, ""))
            cut(m)
        for m in DECADE.finditer(question):
            y = int(m.group(1))
            y = y + 1900 if y < 100 and y >= 50 else (y + 2000 if y < 100 else y)
            if 1950 <= y <= _now().year:
                filters.append(("built_min", y, f"{y}년대 준공"))
                filters.append(("built_max", y + 9, ""))
                cut(m)
        for m in BUILT_AFTER.finditer(question):
            filters.append(("built_min", int(m.group(1)), f"{m.group(1)}년 이후 준공"))
            cut(m)
        for m in AGE_WITHIN.finditer(text):
            n = int(m.group(1))
            if 1 <= n <= 60:
                filters.append(("built_min", _now().year - n, f"준공 {n}년 이내"))
                cut(m)
        return filters, text

    # ---------- 조건 알아듣기 ----------

    @staticmethod
    def _is_filler(word: str) -> bool:
        return word in FILLER or bool(REQUEST.match(word))

    @staticmethod
    def _keywords(clause: str):
        """낱말 규칙으로 조각을 읽는다. (걸린 것 [(조건, 걸린 말)], 걸린 말을 지운 나머지)."""
        neg = NEGATION_RE.search(clause)
        neg_pos = neg.start() if neg else None
        found = []
        for owner, rx in KEYWORD_RX:
            for m in rx.finditer(clause):
                if m.end() > m.start():
                    found.append((m.end() - m.start(), m.start(), m.end(), owner))
        found.sort(key=lambda f: (-f[0], f[1]))
        taken, hits = [], []
        chosen = []
        for _, s, e, owner in found:
            if any(s < te and ts < e for ts, te in taken):
                continue
            taken.append((s, e))
            chosen.append((s, e, owner))
        # 부정은 그 앞에 있는 조건 가운데 가장 가까운 하나에만 건다
        # ("신축인데 너무 비싸지 않은" 에서 신축까지 뒤집혀 오래된 단지가 됐다 — 실측)
        flip_at = None
        if neg is not None:
            before = [s for s, e, _ in chosen if s < neg.start() and e <= neg.end()]
            flip_at = max(before) if before else None
        for s, e, owner in chosen:
            if s == flip_at:
                owner = ComplexAsk._opposite(owner)
                if owner is None:
                    continue
            hits.append((s, owner, clause[s:e].strip()))
        hits.sort()
        rest = clause
        for s, e in sorted(taken, reverse=True):
            rest = rest[:s] + " " + rest[e:]
        return [(o, w) for _, o, w in hits], rest

    @classmethod
    def _spans(cls, clauses_in):
        clauses, spans = [], []
        for c in clauses_in:
            words = (c or "").split()
            # 조건이 아닌 말은 앞뒤에서만 뗀다 — 가운데 것은 두어야 "새 아파트" 가 신축으로 읽힌다
            while words and cls._is_filler(words[-1]):
                words.pop()
            while words and cls._is_filler(words[0]):
                words.pop(0)
            if not words:
                continue
            # 부정어가 있으면 그 앞과 뒤를 따로 읽는다. 앞쪽 조각은 negated 로 표시한다.
            parts = [(words, False)]
            neg_at = next((i for i, w in enumerate(words) if w in NEGATION), None)
            if neg_at is not None:
                parts = [(words[:neg_at], True), (words[neg_at + 1:], False)]
            clause = " ".join(words)
            clauses.append(clause)
            for part, negated in parts:
                part = [w for w in part if not cls._is_filler(w) or len(part) > 1]
                if not part:
                    continue
                spans.append((" ".join(part), clause, negated))
                if len(part) > 1:
                    spans += [(w, clause, negated) for w in part if not cls._is_filler(w)]
                    spans += [
                        (part[i] + " " + part[i + 1], clause, negated)
                        for i in range(len(part) - 1)
                        if not (part[i][-1] in MODIFIER_END and part[i + 1][-1] in MODIFIER_END)
                    ]
        seen, out = set(), []
        for s, c, n in spans:
            if (s, n) not in seen:
                seen.add((s, n))
                out.append((s, c, n))
        return clauses, out

    def _understand(self, text: str, k: dict):
        picked = {}       # 조건 번호 → (닮음, 조각)
        missing = {}      # 자료 없는 조건 번호 → 조각
        used_clauses = set()
        embed_in, quiet = [], set()
        for clause in (c.strip() for c in SPLIT.split(text.strip()) if c and c.strip()):
            hits, rest = self._keywords(clause)
            # "회사 근처" · "시청 가까운" — 자료가 없는 장소. 조건 낱말에 걸리지 않은 장소 이름만 본다
            place = PLACE_NEAR.match(rest.strip())
            # 원래 조각에 그대로 있는 말일 때만(조건 낱말을 지운 자리를 건너 "아이 학교 근처" → "아 근처" 로 붙지 않게)
            if (place and place.group(0) in clause and place.group(1) not in GENERIC and place.group(1) not in FILLER
                    and place.group(1) not in PLACE_STOP and not REQUEST.match(place.group(1))):
                missing.setdefault(("place", place.group(1)), place.group(0))
                rest = rest.replace(place.group(0), " ", 1)
                if not hits:
                    hits = [None]   # 이 조각은 알아들은 것으로 친다(나머지는 조용히 한 번 더 본다)
            for hit in hits:
                if hit is None:
                    continue
                (kind, idx), word = hit
                if kind == "proxy":
                    label, intent_idx = idx
                    missing.setdefault(("proxy", label, intent_idx), word)
                    if 1.0 > picked.get(intent_idx, (0.0, ""))[0]:
                        picked[intent_idx] = (1.0, word)
                elif kind == "unsupported":
                    missing.setdefault(idx, word)
                elif 1.0 > picked.get(idx, (0.0, ""))[0]:
                    picked[idx] = (1.0, word)
            if hits:
                # 규칙에 걸린 조각의 나머지는 임베딩으로 한 번 더 보되, 못 알아들어도 "모르는 말" 로 내지 않는다
                # (조각은 이미 알아들었다 — "자연 친화적인" 의 "친화적인" 까지 모른다고 하면 오히려 헷갈린다)
                left = [w for w in rest.split() if w not in GENERIC and w not in NEGATION and not self._is_filler(w)]
                if left:
                    embed_in.append(" ".join(left))
                    quiet.add(" ".join(left))
            elif all(w in GENERIC or w in VAGUE or w in NEGATION or self._is_filler(w) for w in clause.split()):
                continue
            else:
                embed_in.append(clause)
        clauses, spans = self._spans(embed_in)
        if not spans:
            unknown = self._places([c for c in clauses if c not in quiet], missing)   # missing 을 채우므로 먼저 부른다
            return self._finish(picked, missing, k), self._unsupported_out(missing, k), unknown
        vectors, owners = self._intents()
        sims = embedder.embed([s for s, _, _ in spans], True) @ vectors.T
        accepted = []     # (조각, 조건, 닮음) — 한 낱말 조각이 더 긴 조각에 덮이는지 볼 때 쓴다
        for row, (span, clause, negated) in enumerate(spans):
            order = np.argsort(-sims[row])
            best = int(order[0])
            score = float(sims[row, best])
            # 같은 조건의 다른 예시 말이 아닌, 다른 조건 중 가장 가까운 것
            runner = next((float(sims[row, j]) for j in order[1:] if owners[int(j)] != owners[best]), 0.0)
            if score >= ACCEPT and score - runner >= MARGIN:
                owner = owners[best]
                if negated:
                    owner = self._opposite(owner)
                    if owner is None:   # 반대가 없는 조건("병원 가까운 곳 말고")은 빼고 알아듣지 못한 말로 둔다
                        continue
                accepted.append((span, owner, score, clause))
        for span, owner, score, clause in accepted:
            # "갭 작은"(전세가율 0.974) 안의 "작은"(작은 평형 0.916)처럼, 두 낱말 조각이 다른 조건으로 훨씬 또렷하게
            # 잡혔으면 그 안의 한 낱말은 버린다. 차이가 작으면 둘 다 둔다("신축인 대단지" 안의 "신축인").
            # 세 낱말 넘는 조각(문장 전체)으로는 덮지 않는다 — "초등학교 가까운 넓은" 이 "넓은" 을 덮었다.
            if " " not in span and any(
                o != owner and len(s.split()) == 2 and span in s.split() and sc >= score + 0.03 for s, o, sc, _ in accepted
            ):
                continue
            kind, idx = owner
            used_clauses.add(clause)
            if kind == "unsupported":
                missing.setdefault(idx, span)
            elif score > picked.get(idx, (0.0, ""))[0]:
                picked[idx] = (score, span)
        unknown = [c for c in clauses if c not in used_clauses and c not in quiet]
        unknown = self._places(unknown, missing)
        return self._finish(picked, missing, k), self._unsupported_out(missing, k), unknown

    def _read(self, text: str, k: dict, use_llm: bool = True):
        """규칙 · 임베딩으로 읽고, 못 읽은 말이 남으면 언어 모델에게 맡겨 더한다. 마지막 값은 모델 결과를 썼는지."""
        understood, unsupported, unknown = self._understand(text, k)
        # 규칙이 못 읽은 조각만 넘긴다. 규칙이 "자료 없음" 만 찾은 질문까지 통째로 넘겨 보았더니 모델이 조건을 지어냈다
        # ("바다 보이는 아파트" → 공원 · "치안 좋고 조용한 동네" → 큰 평형 · 병원, 2026-12-24 시험) — 넘기지 말 것.
        if not (use_llm and unknown and llm_reader.ready):
            return understood, unsupported, unknown, False
        leftover = " ".join(unknown)
        if len(re.sub(r"[^가-힣A-Za-z]", "", leftover)) < 2:
            return understood, unsupported, unknown, False
        got = llm_reader.read(leftover, *LLM_NAMES)
        if not got or not (got["conditions"] or got["no_data"] or got["places"]):
            return understood, unsupported, unknown, False
        have = {u["feature"] for u in understood}
        new = []
        for name in got["conditions"]:
            idx = LLM_COND_INDEX[name]
            new.append(idx)
        for name in got["no_data"]:
            if name in PROXY_INSTEAD:
                new.append(PROXY_INSTEAD[name])
        new = list(dict.fromkeys(new))   # 같은 조건이 두 번 와도(공원 가까움 + 하천 → 공원 가까움) 한 번으로
        features = [INTENTS[i][1] for i in new]
        added = False
        for idx in new:
            feature = INTENTS[idx][1]
            # 규칙이 이미 정한 특징은 건드리지 않고, 모델이 같은 특징의 두 방향을 함께 고르면 둘 다 버린다
            if feature in have or features.count(feature) > 1:
                continue
            have.add(feature)
            understood.append({"label": self._label(INTENTS[idx][0], k), "feature": feature, "direction": INTENTS[idx][2],
                               "from": leftover, "similarity": None, "by": "llm"})
            added = True
        labels = {u["label"] for u in unsupported}
        for name in got["no_data"]:
            if name in labels:
                continue
            entry = {"label": name, "from": leftover, "by": "llm"}
            if name in PROXY_INSTEAD:
                entry["instead"] = self._label(INTENTS[PROXY_INSTEAD[name]][0], k)
            unsupported.append(entry)
            added = True
        for place in got["places"]:
            label = f"{place} 위치"
            if place in PLACE_STOP or place in GENERIC or place in FILLER or label in labels:
                continue
            unsupported.append({"label": label, "from": leftover, "by": "llm"})
            added = True
        return understood, unsupported, ([] if added else unknown), added

    @staticmethod
    def _places(unknown, missing):
        """모르는 말 가운데 "X 근처" 꼴은 "X 위치" 자료 없음으로 옮긴다."""
        left = []
        for c in unknown:
            m = PLACE_NEAR.match(c)
            if m and m.group(1) not in GENERIC and m.group(1) not in FILLER and m.group(1) not in PLACE_STOP:
                missing.setdefault(("place", m.group(1)), c)
            else:
                left.append(c)
        return left

    def _unsupported_out(self, missing, k):
        out = []
        for key, span in missing.items():
            if isinstance(key, tuple) and key[0] == "place":
                out.append({"label": f"{key[1]} 위치", "from": span})
            elif isinstance(key, tuple):   # ("proxy", 자료 없는 조건 이름, 대신 쓴 조건 번호)
                _, label, intent_idx = key
                out.append({"label": label, "from": span, "instead": self._label(INTENTS[intent_idx][0], k)})
            else:
                out.append({"label": UNSUPPORTED[key][0], "from": span})
        return out

    def _finish(self, picked, missing, k):
        # 같은 특징의 반대 방향이 둘 다 걸리면(예: "전세가율" 이 높음 · 낮음에 모두 가깝다) 더 가까운 쪽만 둔다
        by_feature = {}
        for idx, (score, span) in picked.items():
            feature = INTENTS[idx][1]
            if feature not in by_feature or score > picked[by_feature[feature]][0]:
                by_feature[feature] = idx
        understood = [
            {
                "label": self._label(INTENTS[idx][0], k),
                "feature": INTENTS[idx][1],
                "direction": INTENTS[idx][2],
                "from": picked[idx][1],
                "similarity": round(picked[idx][0], 3),
            }
            for idx in sorted(by_feature.values(), key=lambda i: -picked[i][0])
        ]
        return understood

    # ---------- 묻기 ----------

    def ask(self, kind: str, question: str, sido: str = "", sgg: str = "", limit: int = LIMIT_DEFAULT) -> dict:
        started = time.monotonic()
        k = KINDS[kind]
        question = re.sub(r"\s+", " ", (question or "")).strip()[:QUESTION_MAX]
        data = similar_index._data.get(kind)
        base = {"question": question, "type": kind, "property_type": k["api"], "label": k["label"]}
        if data is None:
            return {**base, "ready": False, "reason": similar_index._kind_reason(kind)}
        if not embedder.files_present():
            return {**base, "ready": False, "reason": "MODEL_MISSING"}
        try:
            regions, region_labels, rest = self._find_regions(data, question)
            filters, rest = self._numbers(rest)
            understood, unsupported, unknown, llm_used = self._read(rest, k)
        except Exception as exc:  # 모델을 못 올린 경우
            embedder.load_error = type(exc).__name__
            logger.warning("단지 묻기: 질문을 읽지 못했습니다(%s)", type(exc).__name__)
            return {**base, "ready": False, "reason": "LOAD_FAILED"}

        items = data["items"]
        n = len(items)
        mask = np.ones(n, dtype=bool)
        scope = "all"
        scope_label = f"전국 {k['label']}"
        if regions["sido"] or regions["sgg"] or regions["umd"]:
            scope = "question"
            scope_label = " · ".join(region_labels)
            if regions["sgg"]:
                sgg_set = regions["sgg"]
                if regions["sido"]:  # "서울 중구" — 같은 이름 시군구가 여럿이면 시도로 좁힌다
                    narrowed = {c for c in sgg_set if c[:2] in regions["sido"]}
                    sgg_set = narrowed or sgg_set
                mask &= np.isin(data["sgg"], list(sgg_set))
            elif regions["sido"]:
                mask &= np.isin(data["sido"], list(regions["sido"]))
            if regions["umd"]:
                umd_set = set(regions["umd"])
                mask &= np.array([str(r.get("umd_nm") or "") in umd_set for r in items])
        elif re.fullmatch(r"\d{5}", sgg or ""):
            scope = "sgg"
            mask &= data["sgg"] == sgg
            name = next((r.get("sgg_nm") for r in items if r["sgg_cd"] == sgg), None)
            scope_label = name or sgg
        elif re.fullmatch(r"\d{2}", sido or ""):
            scope = "sido"
            mask &= data["sido"] == sido
            scope_label = data["sido_names"].get(sido, sido)

        price = np.array([r["ppp"] * (r.get("main_pyeong") or 0) for r in items], dtype=float)
        pyeong = np.array([r.get("main_pyeong") or 0 for r in items], dtype=float)
        built = np.array([r.get("build_year") or 0 for r in items], dtype=float)
        for key, value, _ in filters:
            if key == "price_max":
                mask &= (price > 0) & (price <= value)
            elif key == "price_min":
                mask &= price >= value
            elif key == "pyeong_min":
                mask &= pyeong >= value
            elif key == "pyeong_max":
                mask &= (pyeong > 0) & (pyeong <= value)
            elif key == "built_min":
                mask &= built >= value
            elif key == "built_max":
                mask &= (built > 0) & (built <= value)
        candidates = np.nonzero(mask)[0]

        pct = self._percentiles(data)
        volume = pct[:, FEATURE_INDEX["volume"]]
        if understood:
            fits = np.column_stack([
                pct[:, FEATURE_INDEX[u["feature"]]] if u["direction"] > 0 else 1 - pct[:, FEATURE_INDEX[u["feature"]]]
                for u in understood
            ])
            # 평균 + 가장 약한 조건의 절반 — 모든 조건을 고르게 채운 곳이 한 조건만 뛰어난 곳보다 앞선다.
            # 같은 점수면 거래가 많은 곳(값이 믿을 만한 곳)을 앞에.
            score = fits.mean(axis=1) + 0.5 * fits.min(axis=1) + 0.02 * volume
            order_note = "조건에 잘 맞는 순서"
        else:
            score = volume.astype(float)
            order_note = "거래가 많은 순서"
        limit = max(1, min(LIMIT_MAX, int(limit or LIMIT_DEFAULT)))
        picked = candidates[np.argsort(-score[candidates])[:limit]] if candidates.size else np.array([], dtype=int)

        reason = "OK"
        if not understood and not filters and not region_labels:
            reason = "NOT_UNDERSTOOD"
            picked = np.array([], dtype=int)
        elif candidates.size == 0:
            reason = "NO_MATCH"

        body = {
            **base,
            "ready": True,
            "reason": reason,
            "understood": understood,
            "filters": [label for _, _, label in filters if label],
            "regions": region_labels,
            "unsupported": unsupported,
            "unknown": unknown,
            "llm_used": llm_used,
            "scope": scope,
            "scope_label": scope_label,
            "order": order_note,
            "candidates": int(candidates.size),
            "total": n,
            "window_from": data["window_from"],
            "built_at": data["built_at"],
            "items": [self._item(data, int(j), rank + 1, understood) for rank, j in enumerate(picked)],
            "model": MODEL_NAME,
        }
        took = round((time.monotonic() - started) * 1000)
        body["took_ms"] = took
        with self._lock:
            self._roll_day()
            self._questions_today += 1
            self._total_ms_today += took
            self._last_question_at = _now()
        return body

    @staticmethod
    def _item(data, j, rank, understood) -> dict:
        k = KINDS[data["kind"]]
        r = data["items"][j]
        jeonse = float(data["jeonse"][j]) if (r.get("rent_n") or 0) >= MIN_RENTS and r.get("jpp") else None
        facts = []
        for u in understood:
            f = u["feature"]
            if f.endswith("_m") and r.get(f) is not None:
                facts.append(f"{u['label'].replace(' 가까움', '')} {r[f]:,}m")
            elif f == "age" and r.get("build_year"):
                facts.append(f"{r['build_year']}년 준공")
            elif f == "price":
                facts.append(f"평당 {_eok(r['ppp'])}")
            elif f == "pyeong" and r.get("main_pyeong"):
                facts.append(f"대표 {r['main_pyeong']}평")
            elif f == "size" and r.get("site_m2"):
                facts.append(f"{k['size_label']} {r['site_m2'] / 10000:.1f}만㎡" if r["site_m2"] >= 10000 else f"{k['size_label']} {int(r['site_m2']):,}㎡")
            elif f == "jeonse" and jeonse is not None:
                facts.append(f"전세가율 {jeonse * 100:.0f}%")
            elif f == "volume":
                facts.append(f"매매 {r.get('trade_n', 0)}건")
        main_price = r["ppp"] * r["main_pyeong"] if r.get("main_pyeong") else None
        return {
            "rank": rank,
            "apt_seq": r["apt_seq"],
            "apt_nm": r["apt_nm"],
            "property_type": k["api"],
            "sgg_cd": r["sgg_cd"],
            "sgg_nm": r.get("sgg_nm"),
            "sido_nm": data["sido_names"].get(str(r["sgg_cd"])[:2]),
            "umd_nm": r.get("umd_nm"),
            "lon": r["lon"],
            "lat": r["lat"],
            "build_year": r.get("build_year"),
            "main_pyeong": r.get("main_pyeong"),
            "price_per_pyeong": int(round(r["ppp"])),
            "main_price": int(round(main_price)) if main_price else None,
            "trade_count": r.get("trade_n"),
            "jeonse_ratio": round(jeonse, 3) if jeonse is not None else None,
            "facts": facts,
        }


def _compile_keywords():
    names = {name: ("intent", i) for i, (name, _, _, _) in enumerate(INTENTS)}
    names.update({name: ("unsupported", i) for i, (name, _) in enumerate(UNSUPPORTED)})
    out = []
    for name, patterns in KEYWORDS.items():
        owner = names[name]   # 이름이 틀리면 기동할 때 바로 드러나게 KeyError 로 둔다
        out += [(owner, re.compile(p)) for p in patterns]
    for label, instead, patterns in PROXIES:
        owner = ("proxy", (label, names[instead][1]))
        out += [(owner, re.compile(p)) for p in patterns]
    return out


KEYWORD_RX = _compile_keywords()

# 언어 모델에게 주는 이름(아파트 탭 말로 고정한다 — 종류마다 "대단지" · "넓은 대지" 처럼 다른 이름은 돌려줄 때 바꾼다)
_APT = KINDS["apt"]
LLM_COND_INDEX = {ComplexAsk._label(t, _APT): i for i, (t, *_rest) in enumerate(INTENTS)}
PROXY_INSTEAD = {label: LLM_COND_INDEX[instead] for label, instead, _ in PROXIES}
LLM_NAMES = (list(LLM_COND_INDEX), [n for n, _ in UNSUPPORTED] + list(PROXY_INSTEAD))
llm_reader.configure(*LLM_NAMES)

complex_ask = ComplexAsk()
