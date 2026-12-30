# 임장 노트 · 시설물관리 새 기능을 공개 API · 관리자 페이지에 함께 넣는 규칙

**임장 노트(`sj-lab-estate` · `sj-lab-estate-web`)나 시설물관리(`mapservice-rest` 의 `/map/qfield/**`)에
레이어나 기능을 더하면, 같은 작업에서 공개 API(`sj-lab-openapi`)와 관리자 페이지(`sj-lab-admin` ·
`sj-lab-admin-web`)에 들어갈 수 있는지 판단하고, 들어갈 수 있으면 함께 넣는다.** 넣지 않기로 했으면
그 까닭을 `scripts/check-feature-sync.py` 의 제외 목록에 적는다. 까닭 없이 빠진 것은 검사가 실패로 잡는다.

> **왜 생겼나 (2026-12-24 사용자 지정)**: 사용자가 이렇게 요청했다. "임장, 시설물관리에서 레이어나 기능이
> 추가 될떄 해당 기능이 api, 어드민에 들어갈수있는 기능이라면 추가 할 수 있도록 규칙 만들어줘".
> 그날 실제로 확인해 보니 빠진 것이 여럿이었다. 오피스텔 · 빌라를 연 지 오래인데 카탈로그는 아직
> "아파트만 열려 있고 나머지는 503" 이라고 적고 있었다. 단지 영역 · 비슷한 단지는 공개 API 에 없었다.
> 관리자 수집 현황에는 연립다세대 · 단독다가구 실거래 4표와 단지 표 3개, 내업 기록, AI 색인이 없었다.
> 회원 현황에는 임장 사진 · 본 매물이 없었다.

새 `map.*` 레이어는 이 문서보다 세부 단계가 많다. 그쪽은 `docs/layer-add-checklist.md` 와
`scripts/check-layer-sync.py` 를 따르고, 이 문서의 검사도 함께 통과해야 한다.

---

## 1. 무엇이 대상인가

| 생긴 것 | 예 | 공개 API 판단 | 관리자 판단 |
|---|---|---|---|
| 새 조회 주소(GET) | 단지 영역 `/boundary`, 비슷한 단지 `/similar/{type}/{seq}` | 2장 | 보통 해당 없음 |
| 새 표(수집 · 적재) | `estate.rh_trade`, `map.mart` | 그 표를 읽는 조회 주소가 대상 | 3장의 수집 현황 + 데이터 관리 |
| 새 회원 표(개인 기록) | `member.estate_review_listing` | 열지 않는다(개인 기록) | 3장의 회원 현황(건수만) |
| 서버 메모리의 색인 · AI 모델 | 비슷한 단지 색인 | 상태 주소는 열지 않는다(운영 정보) | 3장의 수집 현황 "AI 분석" 줄 |
| 외부 API 호출 | TMAP · 카카오 · 공공데이터포털 | 열지 않는다(우리 키로 남의 한도를 쓴다) | 외부 연동 탭(`IntegrationMeter`) |
| 현장 기록(내업 · 보수) | `map.facility_office_work` | 담당자 이름 · 전화가 있으면 열지 않는다 | 데이터 관리(사람 칸 빼고) · 시설물 보수 탭 |
| 새 매물 종류 | 오피스텔 · 빌라 | 기존 카탈로그 항목의 `propertyType` 설명을 고친다 | 실거래 · 단지 표를 수집 현황 · 데이터 관리 · 수집 달력에 |

---

## 2. 공개 API 판단

기준은 `docs/openapi-expose-checklist.md` 의 다섯 가지다. 조회만 열고, 로그인이 필요 없어야 하고,
응답이 너무 크지 않아야 하고(크면 범위를 필수로 받는다), 개인정보나 운영정보가 아니어야 하고,
이미 연 묶음과 겹치지 않아야 한다. **애매하면 열지 말고 사용자에게 먼저 묻는다.**

원천은 셋이다. 항목의 `upstreamService` 이름과 `upstream` 접두어가 같아야 한다(테스트가 본다).

| 원천 | `upstreamService` | `upstream` 접두어 | 주소 설정 |
|---|---|---|---|
| 지도 · 시설물 `mapservice-rest` | `map`(생략 가능) | `/map/` | `openapi.upstream.base-url` |
| 부동산 `sj-lab-estate` | `estate` | `/estate/` | `openapi.upstream.services.estate` |
| AI `fast-api-ai` | `fast-api-ai` | `/fast-api-ai/` | `openapi.upstream.services.fast-api-ai` |

새 원천을 더하면 `sj-lab-openapi` 의 `application.yml` 에 주소 한 줄을 함께 넣는다. 빠뜨리면
테스트(`원천_이름마다_주소가_설정돼_있다`)가 실패한다.

### 열지 않기로 한 것 (2026-12-24 기준)

`scripts/check-feature-sync.py` 의 `PUBLIC_API_EXCLUDED` 가 원본이다. 까닭을 바꾸면 거기도 고친다.

| 원천 주소 | 까닭 |
|---|---|
| `/estate/status`, `/estate/{t}/meta` | 운영 정보(준비 여부 · 적재 현황) |
| `/estate/{t}/regions`, `/regions/emd` | 행정구역 묶음(`/v1/admin-area/**`)과 같은 값 |
| `/estate/{t}/map/regions`, `/map/complexes` | 지도용 집계. 전국은 캐시에 없으면 28초 |
| `/estate/{t}/map/facilities` | 공공데이터 11종과 같은 자료 |
| `/estate/member/**` | 로그인이 필요한 개인 기록, 외부 키(TMAP · 카카오) 중계 |
| `/estate/share/{token}`, `/estate/share/{token}/files/**` | 한 사람이 링크로 나눈 임장 기록과 사진(2026-12-30). 로그인 없이 열리지만 링크 값이 곧 열쇠라 목록 · 검색으로 열 수 없다. 관리자 회원 현황에 열린 링크 수 · 열람 수만 있다 |
| `/map/qfield/facilities/{id}/office-works` | 내업 기록에 담당자 이름 · 전화가 있다 |
| `/map/qfield/facilities/{id}/report/pdf`, `/facilities/report/pdf` | 보고서에 부서 · 담당자 이름 · 전화 · 업체 · 계약번호가 찍힌다 |
| `/map/qfield/office-works/{id}/photos/**` | 현장 내부 사진 |
| `/map/qfield/facilities/{id}/media` | QFieldCloud 계정이 필요한 첨부 중계 |
| `/fast-api-ai/similar/status` | 운영 정보(색인 상태). 관리자 수집 현황에 있다 |
| `/fast-api-ai/compare/status` | 운영 정보(언어 모델 상태, 2026-12-28). 관리자 수집 현황 "비교 요약 · 언어 모델" 줄에 있다 |
| `POST /fast-api-ai/compare/summary` | 로그인한 사람의 임장 점수를 받고 CPU 를 한 번에 10초 넘게 쓴다(밖에 열면 호출자 한 명이 서버를 묶는다). 검사 스크립트는 GET 만 보므로 여기에만 적는다 |
| `/*/internal/**` | 관리자 서버 전용. 게이트웨이가 404 로 막는다 |
| `hello-world` · `check` · `test` 류 | 연결 확인용 |

---

## 3. 관리자 페이지에 넣는 자리

관리자 서버는 **읽기만** 한다(쓰기 예외는 접속 기록 · 공지 · 계정 정책 셋뿐이다). 넣을 때마다 둘러보기
모드에서 가릴 칸을 `TourMasker` 에 함께 넣는다.

| 생긴 것 | 넣는 곳 | 파일 |
|---|---|---|
| 수집 · 적재 표 | 수집 현황 한 줄(건수 · 최근 적재 · 상태) | `AdminService.collectBatchStatuses` + `AdminMapper.xml` |
| 같은 표의 줄 보기 | 데이터 관리 | `DataBrowseCatalog.java`(+ 이름 · 주소 칸은 `TourMasker.HIDE_IN_DATA`) |
| 실거래 표 | 위 둘 + 수집 달력 | `EstateCalendarService` |
| 회원 표 | 회원 현황(사람별 건수만) | `AdminService.getMembersSummary` + `AdminMapper.xml` |
| 서버 메모리의 색인 · AI | 수집 현황 "AI 분석" 줄 | 상태 주소를 읽는 서비스(`AiIndexStatusService` 처럼) |
| 외부 API 호출 | 외부 연동 탭 | 그 서비스의 `IntegrationMeter` |
| 현장 기록 | 데이터 관리(사람 칸 빼고) · 시설물 보수 탭 | `DataBrowseCatalog.java` · `FacilityRepairService` |

**지켜야 할 것**

- **사람 칸은 읽지 않는다.** 내업 기록의 `manager_nm` · `manager_tel` · `dept_nm` · `vendor_nm` ·
  `contract_no` · `work_content` · `remark`, 본 매물의 `agent_nm` · `agent_tel` · `agent_memo`,
  토큰 칸, 바이너리 칸(`content`)은 SELECT 에 넣지 않는다. 가리는 것보다 안 읽는 쪽이 안전하다.
- **큰 표는 세지 않는다.** 2분마다 뒤에서 다시 세므로, 수십만 줄 이상은 `reltuples` 추정으로 둔다
  (`estate.rh_complex` 26만 줄은 다 세면 5초, 좌표 상태별로 나누면 18초였다).
- **수집 현황의 묶음 버튼은 서버 응답의 `domain` 으로 생긴다**(`BatchesPanel.js` 의 `domainFilters`).
  새 묶음 이름을 쓰면 버튼이 저절로 생기고, 순서를 정하려면 `DOMAIN_ORDER` 에 넣는다.
- 관리자 화면에서 줄을 고르면 데이터 관리로 넘어간다. 데이터 관리에 없는 표는 넘어가지 않는다.

### 관리자에 두지 않기로 한 것

`scripts/check-feature-sync.py` 의 `ADMIN_TABLE_EXCLUDED` 가 원본이다.

| 표 | 까닭 |
|---|---|
| `map.facility_icon` | 설정 표(아이콘 모양)라 수집 · 기록이 아니다 |
| `map.facility_office_work_photo` | 바이너리 사진이다. 건수는 내업 기록 줄이 대신한다 |

---

## 4. 확인

```powershell
python C:\developer\workspace\sj-lab\scripts\check-feature-sync.py   # 공개 API · 관리자 반영
python C:\developer\workspace\sj-lab\scripts\check-layer-sync.py     # 새 map.* 레이어일 때
```

`check-feature-sync.py` 가 보는 것은 셋이다.

1. 원천 세 곳의 GET 주소마다 카탈로그에 열려 있거나 제외 목록에 까닭이 있다. 카탈로그나 제외 목록에
   적혀 있는데 원천 코드에 없는 주소(경로를 바꾸고 한쪽만 고친 것)도 실패로 잡는다.
2. `db/` 아래 표 생성 스크립트의 `estate` · `map` · `member` 표마다 관리자 서버 코드가 그 표를 읽거나
   제외 목록에 까닭이 있다. **표 생성 스크립트를 `db/` 에 남기는 것이 전제다.**
3. `fast-api-ai` 의 상태 주소(`…/status`)마다 관리자 서버가 그 주소를 읽는다.
4. 활용 페이지(`sj-lab-openapi-web`) 화면 코드에 API 개수 · 종류 수를 손으로 적은 글("12개", "6종", "3묶음")이 없다.
   소개 화면은 카탈로그로 센다. 2026-12-24 에 카탈로그는 31개인데 소개 화면만 "열어 둔 API 12개 · 공공데이터 6종" 으로
   남아 있어 사용자가 "api에 공원, 대형마트등등 추가되지않았어" 라고 지적했다.

그다음 각 저장소 테스트(`mvnw.cmd test`, `npm run build`)를 돌리고, 관리자 화면은 다섯 폭
(360 · 390 · 430 · 768 · 1500)에서 넘침이 없고 콘솔 오류가 0건인지 본다.

## 5. 함께 고칠 문서

- `docs/system-architecture.md` 의 API 계약 표(공개 API 개수, 관리자 줄)
- 바뀐 저장소의 `CLAUDE.md`(`sj-lab-openapi` 원천 목록, `sj-lab-admin` 수집 현황 · 회원 현황)
- `history/history_v*.md`

## 6. 한 줄 요약

> 임장 노트 · 시설물관리에 무엇을 더했다 → 공개 API(2장)와 관리자(3장)에 넣을 수 있는지 본다 →
> 넣거나, 안 넣는 까닭을 `check-feature-sync.py` 에 적는다 → 검사 두 개와 테스트를 통과시킨다.
