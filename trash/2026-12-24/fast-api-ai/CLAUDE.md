# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 프로젝트 개요

FastAPI 기반 백엔드 서비스(`fast-api-ai`)로, Spring Cloud 기반 MSA(Eureka + Gateway) 생태계에 클라이언트로 등록되어 동작하는 마이크로서비스입니다. Kubernetes 환경에서 Gateway 뒤에 배치되며, 이름에서 알 수 있듯 AI 기능을 담당합니다. 첫 기능은 **비슷한 단지 찾기**(2026-12-24, 임장 노트)이고, 유료 AI API 없이 우리 데이터로 직접 계산합니다.

## 개발 명령어

- 의존성 설치: `pip install -r requirements.txt`
- 로컬 서버 실행: `python main.py` (내부적으로 `uvicorn`을 `settings.PORT`(기본 8000)로 구동)
  - 리로드가 필요하면 `uvicorn main:app --host 0.0.0.0 --port 8000 --reload` 사용
- Docker 빌드/실행: `docker build -t fast-api-ai .` → `docker run -p 8000:8000 fast-api-ai`
- 테스트/린트: 현재 테스트 스위트(pytest 등)와 린터(ruff/black 등)가 구성되어 있지 않음. 새로 도입 시 `requirements.txt`에 명시할 것

## 아키텍처

- [main.py](main.py): FastAPI 앱 엔트리포인트. `eureka`를 `lifespan`으로 주입하고, `root_path="/fast-api-ai"`로 설정(Gateway 하위 경로 매핑용). 라우터는 여기서 `app.include_router()`로 명시적으로 등록해야 실제로 노출됨
- [core/config.py](core/config.py): `pydantic-settings` 기반 전역 설정 싱글턴(`settings`). `APP_NAME`, `PORT`, `EUREKA_SERVER`, `INSTANCE_IP`, 실거래 DB 접속(`AI_DB_URL`·`AI_DB_USERNAME`·`AI_DB_PASSWORD`)과 비슷한 단지 색인 시각(`SIMILAR_REBUILD_HOUR`·`SIMILAR_REBUILD_MINUTE`·`SIMILAR_BUILD_ON_START`)을 관리
  - `INSTANCE_IP`는 `POD_IP` 환경변수를 우선 사용하고, 없으면(로컬 개발) 무조건 `127.0.0.1`로 고정됨 — 이 값이 Eureka에 등록되는 주소이므로 임의로 IP 자동탐지 로직을 되살리지 말 것(과거 `socket` 기반 자동탐지 방식에서 의도적으로 변경된 이력이 주석으로 남아 있음)
- [core/eureka.py](core/eureka.py): `@asynccontextmanager`로 구현된 Eureka 등록/해제 로직. FastAPI `lifespan`에 주입되어 앱 시작 시 `eureka_client.init_async()`, 종료 시 `eureka_client.stop_async()` 호출
- [routes/](routes/): 도메인별 하위 폴더 + `APIRouter` 조합으로 구성(예: [routes/test/connect_test.py](routes/test/connect_test.py)는 `prefix="/test"`). 새 라우터를 추가하면 반드시 `main.py`에 `include_router()`로 등록해야 함
- [db/connection.py](db/connection.py): 실거래 DB **읽기 전용** 연결. url 은 JDBC 꼴(`jdbc:postgresql://…`, 운영 Secret `openapi-db-credentials` 그대로)도 받는다. 연결마다 `default_transaction_read_only=on` · `statement_timeout` 을 건다 — **이 서비스에서 DB 에 쓰지 말 것**(개발 DB = 운영 DB)
- [service/](service/): 계산 계층. [service/similar_complex.py](service/similar_complex.py) 가 비슷한 단지 색인을 만든다(아래 "비슷한 단지 찾기"). [service/complex_ask.py](service/complex_ask.py) 는 그 색인으로 말로 단지를 찾고, [service/text_embedder.py](service/text_embedder.py) 가 문장 임베딩 모델을 돌린다(아래 "단지 묻기")

## 참고

- **부동산 실거래 조회는 이 저장소에 두지 않는다**(2026-10-12). 한동안 `routes/estate/` 로 서비스했지만,
  이 서비스는 AI 기능만 담기로 하고 `sj-lab-estate`(Spring Boot, 게이트웨이 `/estate/**`)로 옮겼다.
  옛 코드는 `sj-lab/trash/2026-10-12/fast-api-ai/` 에 있다. psycopg 는 비슷한 단지 찾기(2026-12-24)가 DB 를 읽게 되어 다시 켰다 — 조회 API 를 이 저장소에 되살리지는 말 것.
- `requirements.txt`에는 향후 AI/RAG 기능(PyTorch, transformers, OpenAI SDK, tiktoken, numpy/pandas 등)을 위한 의존성이 주석 처리된 채로 미리 정리되어 있음. 실제로 해당 기능을 구현할 때 필요한 항목만 주석 해제할 것(2026-12-24 numpy · scikit-learn · psycopg 를 켰다). **유료 AI API(OpenAI 등)는 쓰지 않는다**(사용자 지정) — 모델은 이 서버에서 직접 돌린다
- `Dockerfile`은 `python:3.12.7-slim` 기반이며 OpenCV 등 CNN 이미지 처리에 필요한 `libgl1-mesa-glx`, 빌드 도구용 `build-essential`, 헬스체크용 `curl`을 설치함 — 이미지 처리 관련 의존성을 추가로 쓸 경우 이 목록도 함께 검토할 것
- 커밋 메시지는 `[fix]`, `[feat]`, `[test]`, `[refactor]` 형태의 접두사 컨벤션을 사용함
- 코드 내 주석은 한글로 작성되어 있고 설정값의 의도(예: `INSTANCE_IP` 고정 이유)를 설명하는 용도로 쓰이는 경우가 많음 — 이런 맥락 주석은 삭제하지 말고 유지할 것

## 비슷한 단지 찾기 (2026-12-24)

- 경로: `GET /similar/status`(색인 상태) · `GET /similar/{propertyType}/{seq}?limit=`(`apt` · `offi` · `villa`, 게이트웨이 `/fast-api-ai/similar/...`). 로그인 불필요. **공개 API(`sj-lab-openapi`)가 `/v1/similar/{propertyType}/{seq}` 로 중계한다**(2026-12-24, 카탈로그 묶음 `ai`, 원천 이름 `fast-api-ai`). 그래서 이 경로나 응답 키(`ready` · `items` · `NOT_SUPPORTED` 등)를 바꾸면 카탈로그 설명도 함께 고친다. 상태 주소는 운영 정보라 공개하지 않고 관리자 수집 현황(`AiIndexStatusService`)이 읽는다 — 그 응답의 `types` · `complexes` · `built_at` · `ready` 를 바꿔도 관리자 쪽을 함께 고친다. 새 라우트를 더하면 `python C:\developer\workspace\sj-lab\scripts\check-feature-sync.py` 가 공개 API 판단을 요구한다. 옛 주소 `/similar/apt/{aptSeq}` 도 같은 라우트로 그대로 된다.
- **오피스텔 · 연립다세대도 본다**(같은 날 사용자 요청: "비슷한단지 기능이 오피스텔, 빌라다가구에도 있으면 좋겠어"). 종류마다 색인을 **따로** 둔다(`KINDS` · `KIND_ORDER`) — 아파트와 오피스텔을 한 목록에 섞으면 평당가 · 평형이 서로 다른 시장이라 이웃이 모두 한쪽으로 쏠린다. 표 이름 · 키 칸 · 이름 칸은 `KINDS` 한 곳에서 SQL 을 만들어 쓴다(`_sql_*`).
  - 오피스텔 · 연립다세대 거래 표는 단지 키가 없어 **(시군구, 읍면동, 지번, 이름) 자연키로** 단지 표와 잇는다(`natural: True`). 그래서 묶는 칸도 그 넷이다. 단지 표는 시군구마다 읽어 키로 맞춘다.
  - 거리 질의는 **그 시군구에서 색인에 든 단지만** 잰다(`seq = any(%(seqs)s)`). 연립다세대는 단지 표가 26.7만 줄이라 다 재면 한 곳에 몇 초다.
  - **단독 · 다가구(빌라 탭의 `…-S…` 키)는 견주지 않는다** — 읍면동마다 한 곳으로 모아 보여 주는 핀이라 "단지" 가 아니다. 200 + `available:false` + `NOT_SUPPORTED` 로 답하고 화면은 탭을 그리지 않는다.
  - 오피스텔 · 빌라는 건물 한 동이라 "단지 규모" 를 **"대지 넓이"** 로, 오래된 쪽 유형 이름을 "오래된 건물" 로 부른다(`size_label` · `size_words` · `size_reasons` · `age_words`). 화면 설명 창의 말(`SimilarComplexes.js` 의 `KIND_TEXT`)과 맞춰 둘 것.
  - **유형 이름이 겹치지 않게 한다**(같은 날). 오피스텔에서 "가격 낮음 · 오래된 건물" 이 두 무리에 붙어 서로 다른 유형이 같은 유형으로 읽혔다. 평소에는 평균에서 0.45 넘게 벗어난 특징을 세 개까지 쓰고, 앞서 붙인 이름과 같으면 다음 특징을 하나씩 더 붙인다(기준보다 약한 특징이어도). 아파트 이름은 그대로였다.
  - 2026-12-24 로컬 실측: 아파트 27,827곳 118.7초 · 오피스텔 5,421곳 29.9초 · 연립다세대 25,363곳 61.1초(차례로 만든다, 한 종류가 끝날 때마다 바꿔 끼운다). `GET /similar/status` 의 `types` 에 종류마다 상태가 있고 맨 위 칸은 아파트 값 그대로다(옛 화면 대비). 한 종류라도 실패하면 10분 뒤 다시 만든다.
- **기동하면 뒤쪽 스레드가 색인을 만든다**(전국 2분 안팎, 로컬 실측 127초). 그동안은 200 + `ready:false`(`BUILDING`) 다. 그 뒤 매일 06:40(한국 시각, 수집 배치가 끝난 뒤) 다시 만들고, 실패하면 전에 만든 색인을 계속 쓴다.
- **시군구마다 나눠 읽는다.** 전국을 한 문장으로 묶으면 실거래 표 전체를 훑어 33초였다. 시군구로 나누면 `(sgg_cd, deal_year, deal_month)` 인덱스를 타 한 곳에 0.2 ~ 2초다. 사이에 50ms 씩 쉰다(운영 DB 와 같은 인스턴스).
- **`+ 0` 을 지우지 말 것.** 전세 집계에서 `monthly_rent + 0 = 0` · `exclu_use_ar + 0 > 0` · `deposit + 0 > 0` 은 넓은 자연키 인덱스 대신 기간 인덱스를 타게 하려고 붙였다(5.9초 → 0.29초). 기간도 `deal_year >= 연도` 하나로 둔다(`deal_year * 100 + deal_month` 같은 식은 인덱스를 못 탄다).
- 평형 식은 `sj-lab-estate` 와 같다(`round(전용 ÷ 3.3058 ÷ 0.75)`). 해제 거래(`cdeal_type='O'`)는 뺀다. 주변 시설 거리는 KNN(`geom <-> 점`)으로 고르고 지구 거리(m)로 다시 잰다 — 편의점 표의 `geom` 을 `ST_SetSRID` 로 감싸지 말 것(인덱스를 잃는다).
- 특징 12개(평당가 · 전세가율 · 준공 연차 · 대표 평형 · 단지 규모 · 거래량 · 초등학교 · 중학교 · 공원 · 버스정류장 · 편의점 · 병원 거리)를 표준화하고 무게를 곱해 유클리드 거리(특징 거리)를 잰다.
  - **단지 규모**(2026-12-24 사용자 요청: "단지수도 고려해 줄 수 있어?")는 세대수가 아니라 **단지 영역(필지) 넓이**다 — 실거래 원천에 세대수가 없다. `estate.apt_complex.boundary`(3857)의 넓이에 cos²(위도)를 곱해 되돌린다(geography 값과 0.2% 안쪽, 4.4만 개 0.1초). 로그로 펴고 300㎡ ~ 40만㎡ 로 자르며 없으면(0.5%) 가운데값, 무게 0.8. 필지를 같이 쓰는 단지(개포주공6 · 7)는 넓이가 같고 몇 곳(파크리오)은 작게 잡혀 있다. 진짜 세대수는 K-apt(공동주택관리정보시스템)를 받아야 한다. 이유 줄에는 1.5배 안쪽이면 "단지 규모 비슷", 두 배 넘게 다르면 "단지 더 큼/작음" 을 붙인다. 화면 설명 창(`sj-lab-estate-web` `SimilarComplexes.js` 의 `CRITERIA`)도 함께 고쳤다. 무게는 300곳으로 재서 정했다 — 규모 무게 0 · 0.8 · 1.2 에서 넓이가 두 배 안쪽인 결과가 54% · 70% · 79%, 평당가 차이 가운데값이 10.9% · 11.3% · 11.8% 였다. 넓이가 어림값이라 평당가를 덜 흔드는 0.8 로 두었다.
- **결과는 한 목록이고 20km 안에서만 고른다**(같은 날 사용자 지적으로 바꿈). 처음 판은 `scope=near|sido|all` 로 가까운 곳 · 같은 시도 · 전국을 따로 골랐는데 "같은 시도는 경기도 · 서울 단위라 보던 지역과 너무 다르다" 는 말을 들었다. 지금은 `sqrt(특징 거리² + 벌점²)` 으로 순위를 매기고 벌점은 `0.09 × km + 0.25 × (다른 시군구) + 0.35 × (다른 시도)` 다(`GEO_*` 상수). 단지 300곳 표본에서 20km 를 넘은 결과 0줄 · 가장 먼 곳 17.5km · 같은 구 76% 였다. `scope` 는 이제 받지 않는다(옛 화면이 붙여 보내도 FastAPI 가 무시한다). k-평균(8개)으로 "단지 유형" 이름을 붙인다. **가격을 예측하지 않는다**(임장 노트가 하지 않는 일).
- 재작년 1월부터 매매가 3건 이상이고 좌표가 있는 아파트만 색인에 든다(2026-12-24 기준 27,827 / 44,390곳). 빠진 단지는 `available:false` + `NOT_IN_INDEX` 로 답하고 화면은 그 사실을 적는다.
- 메모리는 로컬 실측 약 220MB(아파트만) → 세 종류를 든 뒤 약 235MB(전용 메모리)다. 차트는 그때 요청 384Mi · 한도 768Mi 였고, 같은 날 단지 묻기 언어 모델을 붙이며 요청 2560Mi · 한도 3Gi 로 올렸다.
- 로컬 실행: DB 값은 `sj-lab/.claude/settings.local.json` 의 `ESTATE_DB_URL`·`ESTATE_DB_USERNAME`·`ESTATE_DB_PASSWORD` 를 `AI_DB_*` 로 넣어 띄운다(값을 파일에 적지 말 것). 설정이 없으면 그 기능만 꺼진다(`NOT_CONFIGURED`).

## 단지 묻기 (2026-12-24)

- 경로: `GET /ask/status` · `GET /ask/{propertyType}?q=&sido=&sgg=&limit=`(`apt` · `offi` · `villa`, 게이트웨이 `/fast-api-ai/ask/...`). 화면은 임장 노트 지도 오른쪽 **"주변시설" 바로 아래 "AI 단지 묻기"**(`sj-lab-estate-web` `ComplexAsk.js`)이고, 지금 고른 탭의 단지 **전체**에서 찾는다(사용자 지정: "아파트 탭이면 아파트탭 전체"). 로그인 불필요, IP 하나가 1분에 40번(`PER_MINUTE`). 단독 · 다가구(`sh`)는 `NOT_SUPPORTED`.
- **처음에는 "내 기록에 묻기"(로그인한 사람의 메모 · 임장 기록에서 문장 찾기)로 만들었다가 같은 날 사용자 요청으로 바꿨다.** 옛 코드(`service/record_search.py` · `routes/records/` · `core/auth.py`)는 `sj-lab/trash/2026-12-24/fast-api-ai/` 에 있다. 남의 회원 기록은 탭 전체로 넓힐 수 없어 재료를 공공 자료(비슷한 단지 색인)로 바꿨다.
- **재료는 비슷한 단지 색인이다**(`similar_index._data[kind]` 의 `items` · `x` · `sgg` · `sido`). 새로 DB 를 읽지 않으므로 색인이 없으면 이 기능도 `ready:false` 다. 비슷한 단지의 특징(`FEATURES`)이나 `items` 의 키를 바꾸면 `service/complex_ask.py` 의 `INTENTS` · `_item` 도 함께 본다.
- **자주 쓰는 말은 낱말 규칙(`KEYWORDS`)이 먼저 잡는다**(같은 날 사용자 지적: "너무 인식되지않는 말들이 많아"). 임베딩만으로는 처음 보는 질문 40개 중 20개만 맞았다 — "학세권" · "교통 편한" · "고급" · "원룸" · "인기 많은" 같은 짧은 말이 문턱을 넘지 못했다. 규칙을 더한 뒤 35/40, 남은 것을 일반 규칙으로 고쳐 지금은 세 묶음 204개가 모두 맞는다(`scripts/check_complex_ask.py`).
  - 규칙은 조각 안에서 **가장 긴 것부터 겹치지 않게** 고른다. 그래서 "갭 작은" 이 "작은" 을, "작은 단지" 가 "작은" 을, "비싼" 이 "싼" 을, "대형마트" 가 "대형" 을 먼저 가져간다. 새 규칙이 짧으면 긴 말 안에서 엉뚱하게 걸리지 않는지 볼 것(`\S*뷰` 가 "리뷰", `\S*마트` 가 "스마트" 를 잡아 고쳤다).
  - 부정어(`NEGATION_RE`: 아니고 · 말고 · 빼고 · 싫 · ~지 않)가 규칙에 걸린 말 **뒤**에 오면 같은 특징의 반대 조건으로 뒤집는다("비싸지 않은" → 평당가 낮음, "오래되지 않은" → 신축). 부정어가 말 안에 들어 있는 규칙("지은 지 얼마 안 된")은 뒤집지 않는다.
  - 규칙에 걸린 조각의 나머지는 임베딩으로 한 번 더 보되, 못 알아들어도 "모르는 말" 로 내지 않는다. 조건이 없는 말만 있는 조각("사기 좋은" · "살기 좋은", `VAGUE` · `GENERIC`)과 부탁하는 말("추천해줘" · "있을까", `REQUEST`)도 조용히 버린다.
  - **자료가 없지만 가까운 자료로 대신 찾는 말은 `PROXIES`** 다(같은 날 사용자 지적: "공기 좋은 아파트 추천 해줘 이런식은 인식이 되지않는거야?"). 대기질 자료가 없어 "공기 좋은" · "미세먼지 적은" · "쾌적한" · "주거 환경 좋은" 을 공원 가까움으로 찾고, 응답 `unsupported` 항목에 `instead`(대신 쓴 조건 이름)를 붙인다. 화면은 "공기 질 자료는 없어 공원 가까운 곳으로 대신 찾았습니다" 를 적는다. 대신 찾았다는 사실을 빼지 말 것 — 빼면 공기 자료로 고른 줄 안다.
  - 산(`뒷산` · `등산` · `계곡`)과 하천 · 호수(`강` · `천변` · `수변`)도 `PROXIES` 로 공원 가까움을 대신 쓴다(같은 날 사용자 요청: "산 주변 아파트 추천해줘 이런식으로 다양한 형식의 자연어를 인지해서"). `강` 은 앞뒤가 한글이면 걸지 않는다("강남" 을 잡지 않게).
  - **모르는 장소는 "X 위치" 로 알린다**(`PLACE_NEAR`). "회사 근처" · "시청 가까운" 처럼 조건 낱말에 없는 이름 + 근처 · 가까운 꼴이면 `unsupported` 에 `{"label": "회사 위치"}` 를 넣는다. 원래 조각에 그대로 있는 말일 때만 받는다 — 조건 낱말을 지운 자리를 건너면 "아이 학교 근처" 가 "아 근처" 로 붙었다. "집 · 우리 · 동네" 는 `PLACE_STOP` 으로 뺀다.
  - 부정은 바로 앞의 조건 **하나**에만 건다. "신축인데 너무 비싸지 않은" 에서 신축까지 뒤집혀 오래된 단지가 됐다(실측).
  - 생활 상황 낱말: 반려견 · 강아지 → 공원, "팔기 쉬운" → 거래 많음, "전세 놓기 좋은" → 전세가율 높음, "살기 편한" → 편의점, "예산이 넉넉하지 않은" · "가격 대비" → 평당가 낮음. "대학교" 는 초등학교가 아니다(`(?<![중등고대])학교`, 대학교는 자료 없음).
  - 시군구 이름은 "구 · 시 · 군" 을 뗀 꼴("강남" · "분당" · "수원")도 받는다. 시도 별칭과 같은 꼴("광주")은 시도로 둔다.
  - 연대("90년대 지은")는 숫자 조건으로 읽는다(`DECADE` → 준공 1990 ~ 1999).
  - **규칙을 고치면 `python scripts/check_complex_ask.py` 를 돌린다**(모델만 있으면 되고 색인은 필요 없다). 새 표현을 넣기 전에 새 질문 몇 개를 `HELDOUT` 에 먼저 적고 돌려 볼 것 — 맞춘 질문만으로 재면 늘 100% 로 보인다.
- **규칙이 못 잡은 말은 임베딩이 맡는다.** 질문을 쉼표 · 그리고 · "~고 " · "~면서 " 로 조각내고, 한 낱말 · 이웃한 두 낱말 조각까지 만들어 문장 임베딩(`service/text_embedder.py`, multilingual-e5-small 8비트 ONNX)으로 `INTENTS`(17개) · `UNSUPPORTED`(6개)의 예시 말과 견준다. 조각마다 가장 가까운 것을 고르되 **0.915 이상 · 다른 조건보다 0.02 이상** 가까워야 받는다(`ACCEPT` · `MARGIN`, e5 는 점수가 0.8 ~ 1.0 에 몰려 있다).
  - 예시 말을 고칠 때 알아 둘 것(모두 실측): ① 반대말을 거의 같게 본다 — "큰 평수" 가 "작은 평수" 에 더 가까웠다. **양쪽에 같은 꼴의 말을 둔다.** ② "~가까운 곳" 끼리 0.9 넘게 닮아 시설 이름만 적은 말("공원")도 둔다. ③ 숫자는 못 읽는다 — "34평" 은 정규식(`PYEONG` · `PRICE` · `BUILT_AFTER` · `AGE_WITHIN`)으로 읽는다. ④ 부정을 못 읽는다 — `NEGATION` 앞 조각은 같은 특징의 반대 조건으로 뒤집는다. ⑤ "가까운 넓은" 처럼 꾸미는 말 둘을 묶은 조각은 만들지 않는다(`MODIFIER_END`). ⑥ 두 낱말 조각이 다른 조건으로 0.03 넘게 더 또렷하면 그 안의 한 낱말은 버린다("갭 작은" 안의 "작은").
  - `UNSUPPORTED`(지하철역 · 소음 · 학원가 · 전망 · 관리 상태 · 주차 · 대형마트 · 브랜드 · 층 · 향 · 어린이집 · 고등학교 · 치안 · 관리비 · 개발 호재, 14가지)를 지우지 말 것. 없으면 "역세권" 이 편의점 가까움으로, "조용한" 이 넓은 평형으로 엮인다. 자료가 생기면 `INTENTS` 로 옮긴다.
  - 질문 조각을 시험할 때는 색인 없이 `complex_ask._numbers` · `_understand` 만 부르면 된다(모델만 있으면 된다).
- **지역 이름은 글자로 읽는다**(시도 별칭 "서울" · "충북", 시군구 "강남구" · "수원시", 읍면동 "대치동"). 질문에 지역이 있으면 화면이 보낸 `sido` · `sgg` 보다 앞선다. 같은 이름 시군구("중구")는 시도가 함께 있으면 좁힌다.
- **순위는 백분위다.** 조건마다 그 종류 단지 전체에서의 백분위(0 ~ 1, 같은 값은 같은 백분위)를 내고 `평균 + 0.5 × 가장 약한 조건 + 0.02 × 거래량` 으로 줄 세운다. 처음에 표준화 값(z)을 더했더니 초등학교까지 0m 인 1984년 단지가 "신축 대단지" 1위였다. 조건이 없고 숫자 · 지역만 있으면 거래 많은 순이다. **가격을 예측하지 않는다**(가격 조건은 대표 평형의 최근 2년 가운데값 = 평당가 × 대표 평형).
- 응답은 알아들은 조건(`understood`, 어느 조각에서 왔는지 `from`)을 먼저 담는다. 화면은 그것을 칩으로 보여 준다 — 뜻으로 고르는 기능이라 엇나갈 수 있어 숨기면 결과를 믿을 수 없다. 질문 내용은 로그에 찍지 않는다.
- 모델 파일은 `scripts/fetch_model.py` 가 판(revision) · SHA-256 을 고정해 받는다(모델 112.8MB + sentencepiece 4.8MB, `models/e5`, git 제외). **Dockerfile 이 빌드 때 받는다** — Jenkins 가 huggingface.co 에 닿아야 한다. 로컬은 한 번 `python scripts/fetch_model.py` 를 돌린다. 폴더는 `EMBED_MODEL_DIR` 로 바꿀 수 있다.
- 토크나이저는 `tokenizer.json`(메모리 263MB) 대신 sentencepiece(39MB)를 읽고 XLM-R 번호(sp id + 1, sp 0 → 3, 앞뒤 0 · 2)로 바꾼다 — HF 토크나이저와 번호가 같은 것을 확인했다. `tokenizers` 1.0 은 API 가 바뀌어 쓰지 않는다. onnxruntime 은 스레드 1개 · arena 끔으로 띄운다(켜면 늘어난 메모리를 돌려주지 않는다).
- 모델은 첫 질문 때 올린다(약 2초). 그 뒤 한 번에 15 ~ 110ms, 서버 전용 메모리는 세 종류 색인 + 모델로 약 440MB 다(로컬 실측). 언어 모델을 붙이며 차트 한도는 3Gi 가 됐다(아래).
- **규칙 · 임베딩이 못 읽은 말은 작은 언어 모델에게 맡긴다**(`service/llm_reader.py`, 같은 날 사용자 요청 "작은 언어 모델 방식을 시험해보고싶어" → 시험 → 사용자가 NCP 서버 메모리를 늘린 뒤 붙였다).
  - 모델은 **Qwen3 1.7B 8비트 GGUF**(Apache-2.0, 1.8GB)이고 llama.cpp 의 **llama-server 를 이 컨테이너 안 자식 프로세스**로 띄워 `127.0.0.1:8191`(`LLM_PORT`)로만 부른다. 유료 API 없음.
  - **pip 의 llama-cpp-python 을 쓰지 않는다.** 미리 빌드된 CPU 휠이 AVX-512 를 요구해 그 명령이 없는 CPU(로컬 i5-1240P)에서 0xc000001d 로 죽었다. 공식 릴리스의 Linux x64 CPU 판은 CPU 종류별 코드(`libggml-cpu-*.so`)를 실행할 때 고른다.
  - 파일은 `scripts/fetch_llm.py` 가 릴리스(`b13673`) · 모델 판 · SHA-256 을 고정해 받는다(`models/llm`, git 제외). **Dockerfile 이 빌드 때 받는다**(github.com · huggingface.co, 약 1.8GB 층 — 코드보다 앞에 두어 코드만 바뀌면 다시 받지 않는다). Linux 실행 파일은 glibc 2.34 · libgomp1 · libssl3 이 필요하다(python:3.12.7-slim 에 있음, libgomp1 은 Dockerfile 에 적었다).
  - 로컬(Windows)은 `python scripts/fetch_llm.py` 로 모델만 받고, 같은 릴리스의 `win-cpu-x64` 판 `llama-server.exe` 경로를 `LLM_SERVER_BIN` 에 넣어 띄운다. 없으면 `BINARY_MISSING` 으로 규칙만 쓴다.
  - **규칙이 먼저다.** 모델은 `_understand` 가 "알아듣지 못한 말" 로 남긴 조각만 본다(`ComplexAsk._read`). 규칙이 정한 특징은 덮지 않고, 모델이 같은 특징의 두 방향을 함께 고르면 둘 다 버린다. 모델이 고른 조건 · 자료 없음에는 `by: "llm"`, 응답에 `llm_used` 가 붙는다. 화면은 칩 이름 뒤에 "· AI" 를 단다.
  - 답은 JSON 스키마로 묶어 조건 17가지 · 자료 없음 14가지 + 대신 찾기 3가지 이름 안에서만 고른다. 이름은 아파트 탭 말로 고정해 주고 돌려줄 때 종류별 이름으로 바꾼다. 조건 5개 · 자료 없음 4개 · 장소 3개 넘게 고른 답은 버린다(목록을 통째로 늘어놓는 일이 시험에서 실제로 있었다).
  - 늦으면 규칙만: 앞 질문을 처리 중이면 2초(`LLM_WAIT_S`)만 기다리고, 답은 8초(`LLM_TIMEOUT_S`)까지. 같은 말은 2천 개까지 메모리에 기억한다. 서버를 띄울 때 안내문(약 1천 토큰)을 한 번 읽혀 둔다 — 처음 읽기가 CPU 2개에서 24초였다(실측).
  - `--cache-ram 0` 을 지우지 말 것. 기본값은 프롬프트를 8GB 까지 쌓아 두어 파드 한도(3Gi)를 넘길 수 있다. `-np 1`(한 번에 하나)이다.
  - 실측(2026-12-24): 처음 보는 질문 50개(`HELDOUT_4`)에서 규칙만 42 · 모델만 35 · **규칙 + 모델 44**. 기존 253개는 그대로 다 맞는다(`python scripts/check_complex_ask.py --llm`). 모델이 읽는 질문만 CPU 4개에서 1.5 ~ 4초, CPU 2개 · 메모리 3GB 로 묶은 Linux 컨테이너에서 2.4 ~ 4.7초. 메모리는 llama-server 작업 메모리 약 360MB + 모델 파일 1.8GB(파일 캐시)라 차트 한도를 768Mi → 3Gi 로 올렸다.
  - **규칙이 "자료 없음" 만 찾은 질문을 통째로 넘기지 말 것.** 시험해 보니 모델이 조건을 지어냈다("바다 보이는 아파트" → 공원 · "치안 좋고 조용한 동네" → 큰 평형 · 병원). 규칙 낱말이 너무 넓게 먹어 모델까지 닿지 않는 말은 규칙을 고친다 — "한강" 이 전망으로만 잡혀 "한강 주변 아파트" 가 자료 없음으로만 끝났고(사용자 지적), "한강 + 뷰 · 보이는" 만 전망, 나머지 "한강" 은 하천(→ 공원 가까움)으로 나눴다.
  - **HELDOUT_4 를 맞추려고 규칙을 고치지 말 것** — 규칙과 모델을 견주는 기준이다. 종료 코드에도 넣지 않는다.
  - `/ask/status` 의 `llm`(enabled · ready · reason · calls_today · used_today · skipped_today · failed_today · avg_ms_today)으로 상태를 본다. reason 은 `READY` · `STARTING` · `DISABLED` · `BINARY_MISSING` · `MODEL_MISSING` · `PORT_IN_USE` · `EXITED` · `START_FAILED`. 멈추면 10초부터 늘려 가며 다시 띄운다.
  - 끄려면 `LLM_ENABLED=0`(규칙만, 메모리 한도도 768Mi 로 되돌릴 수 있다).
- 관리자 수집 현황(`sj-lab-admin` `AiIndexStatusService`)이 `/ask/status` 의 `ready` · `reason` · `questions_today` · `avg_ms_today` · `last_question_at` · `model_loaded` 를 읽는다. 공개 API 에는 아직 열지 않았다(`check-feature-sync.py` 의 `PUBLIC_API_EXCLUDED` 에 까닭).

## README 유지 규칙

- **이 저장소에 기능·API·화면·실행 방법·설정(환경변수/시크릿)·배포 방식이 추가되거나 바뀌면, 같은 작업에서 `README.md`도 함께 갱신할 것.** 코드만 고치고 README를 그대로 두지 말 것.
- 갱신 대상 예: 새 엔드포인트·화면·모듈, 빌드/실행 명령 변경, 포트·의존 서비스 변경, 환경변수·Secret 추가, 배포 절차 변경, 해결한 이슈·새로 생긴 한계.
- **README는 면접관·처음 보는 사람이 읽는 문서**다(이 프로젝트는 포트폴리오). 사용자·리뷰어 관점의 설명(무엇을·왜·어떻게 확인하는지)은 README에, 에이전트/내부 작업 규칙은 이 문서(CLAUDE.md)에 둔다.
- 문구가 실제 코드와 어긋나지 않는지 확인하고, 구현되지 않은 기능을 적지 말 것. 한계·미구현 항목은 숨기지 말고 "현재 한계"에 적는다.

## 통합 허브

저장소를 넘나드는 작업(DB → 백엔드 → 디스커버리 → 게이트웨이 → 프론트엔드)의 총괄 기준 저장소는 `C:\developer\workspace\sj-lab`입니다. 시스템 전체 구조·API 계약은 그 저장소의 `docs/system-architecture.md`, 로컬 포트·기동 순서·CORS는 `docs/dev-environment.md`에 있고, MCP(GitHub/DB)와 로컬 비밀값도 그 저장소에서만 관리합니다.