# 공개 API · 관리자 반영 규칙 추가 · 빠진 기능 채움 (공개 API 29개 → 31개)

- 날짜: 2026-12-24

## 1. 뭐 했는지

임장 노트나 시설물관리에 레이어나 기능을 더할 때 공개 API 와 관리자 페이지에도 넣을 수 있는지 꼭 따져 보게 하는 규칙을 만들었습니다. 넣지 않기로 한 것은 그 까닭을 적게 하고, 까닭 없이 빠진 것을 찾아내는 검사 스크립트도 만들었습니다. 그 검사로 지금 빠져 있던 것을 찾아 공개 API 에 2개, 관리자 페이지 수집 현황에 10줄, 데이터 관리에 표 6개, 회원 현황에 숫자 2개를 넣었습니다.

```
1. 임장, 시설물관리에서 레이어나 기능이 추가 될떄 해당 기능이 api, 어드민에 들어갈수있는 기능이라면 추가 할 수 있도록 규칙 만들어줘 2. 그리고 현 상황에서 api, 어드민에서 추가되지않은것들을 확인해서 추가해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-estate` · `mapservice-rest` 컨트롤러 전체 · `fast-api-ai` `routes/` · `mapservice-rest` `QfieldReportServiceImpl.java` · DB `estate` · `map` · `member` 표 칸 목록(조회만)
- `sj-lab-openapi` `src/main/resources/catalog/api-catalog.json` · `src/main/resources/application.yml` · `src/test/java/com/example/openapi/catalog/ApiCatalogServiceTests.java` · `CLAUDE.md`
- `sj-lab-admin` `AdminService.java` · `AiIndexStatusService.java`(새 파일) · `DataBrowseCatalog.java` · `TourMasker.java` · `AdminMapper.java` · `AdminMapper.xml` · `DataBrowseCatalogTest.java` · `AiIndexStatusServiceTest.java`(새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/BatchesPanel.js` · `src/components/MembersPanel.js` · `CLAUDE.md`
- `fast-api-ai` `CLAUDE.md`
- `sj-lab` `docs/feature-sync-checklist.md`(새 파일) · `scripts/check-feature-sync.py`(새 파일) · `CLAUDE.md` · `docs/openapi-expose-checklist.md` · `docs/layer-add-checklist.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.196.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: 공개 API `GET /open-api/v1/estate/{propertyType}/complexes/{aptSeq}/boundary` 와 `GET /open-api/v1/similar/{propertyType}/{seq}` 가 새로 생겼습니다. 관리자 `GET /admin/batches` · `GET /admin/data/tables` · `GET /admin/members` 응답에 줄과 칸이 늘었고, 기존 칸은 그대로입니다.

## 3. 구현한 내용

- ✓ 규칙 문서는 무엇이 생기면(조회 주소 · 표 · 회원 기록 · AI 색인 · 외부 호출 · 현장 기록 · 매물 종류) 공개 API 와 관리자의 어디에 넣는지 표로 정리했습니다. 열지 않기로 한 것과 그 까닭도 함께 적었습니다.
- ✓ 검사 스크립트는 세 서비스의 조회 주소 74개가 공개 API 에 열려 있거나 까닭이 적혀 있는지 봅니다. 표 생성 스크립트의 표 28개를 관리자가 읽는지, AI 상태 주소를 관리자가 읽는지도 봅니다.
- ✓ 공개 API 에 단지 영역과 비슷한 단지를 열었습니다. 비슷한 단지는 AI 분석이라는 새 묶음에 들어갑니다.
- ✓ 공개 API 의 부동산 12개 항목이 "아파트만 열려 있고 오피스텔 · 빌라는 503" 이라고 적고 있었습니다. 셋 다 열린 지 오래라 설명을 고쳤습니다.
- ✓ 관리자 수집 현황에 연립다세대 · 단독다가구 실거래 4표, 오피스텔 · 연립다세대 단지 표, 시설물 내업 기록, 비슷한 단지 색인 3줄을 넣었습니다.
- ✓ 수집 현황의 묶음 버튼을 서버가 보낸 묶음 이름으로 만들게 바꿨습니다. 그래서 AI 분석 버튼이 저절로 생겼습니다.
- ✓ 관리자 데이터 관리에 연립다세대 단지 · 연립다세대 매매 · 전월세 · 단독다가구 매매 · 전월세 · 시설물 내업 기록을 넣었습니다.
- ✓ 관리자 회원 현황에 임장 사진 · 영상 수와 본 매물 수를 넣었습니다.

| 공개 API 에 연 것 | 원천 |
|---|---|
| 단지 영역 `/v1/estate/{propertyType}/complexes/{aptSeq}/boundary` | 임장 노트 서버 |
| 비슷한 단지 `/v1/similar/{propertyType}/{seq}` | AI 서버(원천이 셋이 됐습니다) |

| 열지 않은 것 | 까닭 |
|---|---|
| 시설물 보고서 PDF · 내업 기록 조회 | 담당자 이름 · 전화가 들어 있습니다 |
| 지도용 핀 · 경계 | 전국 집계가 캐시에 없으면 28초입니다 |
| 지도 주변시설 | 공공데이터 11종과 같은 자료입니다 |
| 회원 기능 · 길찾기 | 로그인이 필요한 개인 기록이고 외부 키 한도를 씁니다 |
| AI 색인 상태 | 운영 정보라 관리자 수집 현황에만 둡니다 |

## 4. 건드리지 않은 것

- DB 는 조회만 했고 표나 칸, 권한을 새로 만들지 않았습니다.
- 임장 노트 · 지도 · AI 서버의 코드와 API 는 바꾸지 않았습니다. 공개 API 는 이미 있는 주소를 중계만 합니다.
- 관리자 서버는 여전히 읽기만 합니다. 내업 기록의 담당자 · 부서 · 업체 · 계약번호 · 작업 내용 · 비고 칸과 본 매물의 중개사 칸은 읽지 않습니다.
- 어린이집은 자료가 0건이라 공개 API 에 열지 않았습니다(기존 판단 그대로).
- 발행 페이지에 v4.193 · v4.195(다른 작업)는 아직 없습니다. 그쪽 작업에서 넣을 몫이라 손대지 않았습니다.
- 아직 저장 · 올리기는 하지 않았습니다.

## 5. 예외 처리

- AI 서버가 Eureka 에 없거나 답이 없으면 수집 현황에 "확인 안 됨" 한 줄만 보이고 나머지 줄은 그대로입니다.
- 연립다세대 단지 표는 26만 줄이라 다 세면 5초, 좌표 상태별로 나누면 18초가 걸렸습니다. 그래서 추정 건수만 보입니다.
- 연립다세대 단지는 주소 검색용 인덱스가 없어 주소 검색을 하지 않고 이름 · 키 · 읍면동으로만 찾습니다.
- 임장 사진 · 본 매물 표가 없는 DB 에서는 그 숫자만 0 이고 나머지 회원 현황은 그대로입니다.
- 공개 API 의 비슷한 단지는 색인을 만드는 동안 200 과 "준비 중" 을 돌려줍니다. 단독다가구 키는 견줄 수 없다는 답이 갑니다.
- 공개 API 에 새 원천을 넣고 주소 설정을 빠뜨리면 테스트가 실패하게 했습니다.

## 6. 확인한 것

- ✓ 새 검사와 기존 레이어 검사가 둘 다 통과했습니다. 제외 목록에서 한 줄을 빼면 실패로 잡히는 것도 봤습니다.
- ✓ 공개 API 시험 서버에서 비슷한 단지(아파트 · 오피스텔 · 빌라)와 단지 영역(아파트 · 빌라)이 200 이었습니다. 단독다가구는 "견줄 수 없음", 모르는 종류는 400, 모르는 파라미터는 400 이었습니다.
- ✓ 임장 노트 서버에서 부동산 12개 주소와 단지 영역이 아파트 · 오피스텔 · 빌라 모두 200 이었습니다.
- ✓ 관리자 시험 서버의 수집 현황이 18줄에서 28줄(정상 27 · 자료 0건 1)이 됐습니다. 연립다세대 · 단독다가구 최신 거래월은 2026-12 였고 AI 색인은 아파트 27,827 · 오피스텔 5,421 · 연립다세대 25,363곳이었습니다.
- ✓ 데이터 관리에서 새 표 6개가 모두 열렸습니다. 연립다세대 단지 이름 찾기만 DB 가 식어 있을 때 첫 번에 7초가 걸렸고 나머지는 0.1초 안팎이었습니다.
- ✓ 회원 현황에 사진 · 영상 1, 본 매물 1 이 보였습니다(DB 와 같은 수).
- ✓ 관리자 화면의 수집 현황 · 회원 현황을 다섯 가지 폭에서 열어 가로 넘침 0 · 콘솔 오류 0 이었습니다.
- ✓ 공개 API · 관리자 서버 테스트와 관리자 화면 빌드가 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| API 활용 페이지(운영) | https://sj-lab.co.kr/openapi/ |
| 공개 API 목록(운영) | https://api.sj-lab.co.kr/open-api/catalog |
| 관리자 페이지(로컬) | http://localhost:4300 |
