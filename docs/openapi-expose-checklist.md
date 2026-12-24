# 새 백엔드 기능을 공개 API에 함께 여는 규칙

**백엔드에 새 조회 기능을 만들면, 같은 작업에서 공개 API(`sj-lab-openapi`)에도 함께 추가한다.**
나중에 몰아서 하지 않는다 — 미루면 "백엔드에는 있는데 공개 API에는 없는" 상태가 쌓이고,
어느 것이 공개 범위인지 아무도 모르게 된다.

관련 문서: 전체 구조·API 계약 표는 `docs/system-architecture.md`, 공개 API 코드 규칙은
`sj-lab-openapi/CLAUDE.md`, 새 `map.*` 레이어 추가 시 공개 API·관리자 페이지 동시 반영 체크리스트는
`docs/layer-add-checklist.md`(자동 검증: `python scripts/check-layer-sync.py`).
임장 노트 · 시설물관리에 생긴 기능 전체를 공개 API · 관리자 페이지와 맞추는 규칙과 "열지 않기로 한 것" 목록은
`docs/feature-sync-checklist.md`(자동 검증: `python scripts/check-feature-sync.py`, 2026-12-24).

## 1. 먼저 판단: 이 기능은 열어도 되는가

아래 **네 가지를 모두** 만족하면 "열 수 있는 기능"이다.

| 조건 | 왜 |
|---|---|
| `GET`(조회)이다 | 공개 API는 조회만 연다. 테스트가 `method: GET`을 검사한다 |
| 로그인·외부 계정이 필요 없다 | 공개 API 키 하나로 부를 수 있어야 한다 |
| 응답이 과하게 크지 않다(또는 범위 파라미터로 줄일 수 있다) | 전국 전체를 조립하면 수십 MB가 되고 원천 호출이 타임아웃된다 |
| 개인정보·내부 운영정보가 아니다 | 아무나 부를 수 있는 경로가 된다 |
| **이미 열려 있는 다른 묶음과 겹치지 않는다** | 같은 것이 두 군데 있으면 어느 쪽이 맞는지 고르는 일이 쓰는 사람 몫이 된다(2026-12-08) |

**열지 않는 것** (확정된 제외 목록)
- 쓰기·수정·삭제 전부 — 내업 기록 등록/수정/삭제, 사진 업로드/삭제
- 첨부 파일 중계(`/map/qfield/.../media`) — QFieldCloud 계정이 필요하다
- 내업 기록 조회 · 시설물 보고서 PDF — 담당자 이름 · 전화가 들어 있다(2026-12-24 확인)
- 키 관리(`/open-api/keys/**`) — 공개 API가 아니라 본인 전용 관리 API다

**겹치는 것의 보기**(2026-12-08 실제로 내린 것): 부동산의 시군구·읍면동 목록은 행정구역 묶음과
**같은 값**이었다(강남구 읍면동 14개가 이름까지 전부 일치). 거래 건수 하나가 더 붙을 뿐이라
내리고, 지역 코드·이름은 `/v1/admin-area/**` 한 곳에서만 받게 했다. 적재 현황(건수·기간·
마지막 수집 시각)도 **그 자료가 아니라 운영 정보**라 내렸다.

**판단이 애매하면 열지 말고 사용자에게 먼저 물어본다.** 한 번 열면 외부에서 쓰기 시작하므로
닫는 것이 어렵다.

## 2. 열 수 있으면: 추가 절차

### 2-1. 카탈로그에 항목 한 개 추가 (이게 전부다)

`sj-lab-openapi/src/main/resources/catalog/api-catalog.json` **한 파일만** 고친다.
컨트롤러·서비스를 새로 만들지 않는다 — 이 파일이 공개 범위이고, 활용 페이지 화면도 이 파일로 그려진다.

**원천은 셋이다**(2026-12-08 둘, 2026-12-24 셋). 지도·시설물은 `mapservice-rest`, 부동산 실거래는 `sj-lab-estate`,
비슷한 단지(AI)는 `fast-api-ai` 다. 항목의 `upstreamService` 가 어느 쪽인지 정하고 **적지 않으면 `map`** 이다. 새 원천을 더할 때는
`sj-lab-openapi` 의 `application.yml` 에 `openapi.upstream.services.<이름>` 도 함께 넣는다.

```json
{
  "id": "convenience-store",
  "title": "편의점",
  "method": "GET",
  "path": "/v1/convenience-store",
  "upstream": "/map/convenience-store",
  "summary": "편의점 위치를 GeoJSON FeatureCollection 으로 내려줍니다.",
  "responseType": "application/json",
  "params": [
    {
      "name": "bbox",
      "type": "string",
      "required": true,
      "description": "화면 범위(EPSG:3857) minX,minY,maxX,maxY. 필수입니다 — 없으면 …",
      "example": "14120000,4500000,14160000,4530000"
    }
  ]
}
```

| 필드 | 규칙 |
|---|---|
| `id` | 중복 불가. 영문 소문자·하이픈 |
| `path` | **반드시 `/v1/` 로 시작**. 경로 변수는 `{totalId}` 형태 |
| `upstream` | **원천 이름과 같은 접두어로 시작**(`map` → `/map/`, `estate` → `/estate/`). 그 서비스의 컨트롤러 매핑을 **그대로** 적는다(표기가 제각각이다: `/map/busStop-info`, `/map/governmentOffice-info`) |
| `upstreamService` | 어느 원천이 가진 기능인지 — `map`(지도·시설물, 기본값이라 생략 가능) / `estate`(부동산 실거래) / `fast-api-ai`(AI) |
| `method` | `GET` 만 |
| `summary` | 한 문장. 활용 페이지에 그대로 보인다 |
| `params[].in` | 경로 변수면 `"path"`, 쿼리면 생략 |
| `params[].example` | 넣어 두면 활용 페이지가 자동으로 채워 "실행해 보기"가 바로 된다. 경로 변수는 빈 문자열이어도 된다 |
| `params[].required` | 범위를 좁히는 파라미터는 **`true`**(아래 참고) |

**`apiKey` 는 카탈로그에 넣지 않는다.** 서버가 쿼리에서 먼저 떼어내고, 활용 페이지가 화면에만 더해 보여 준다.
넣으면 "모르는 파라미터" 검사와 충돌한다.

### 2-2. 큰 응답이면 범위 파라미터를 필수로

전국 단위 데이터는 `bbox` 같은 범위 파라미터를 `required: true` 로 둔다(공공데이터 11종이 그렇다).
외부에 열린 API라 호출자 한 명이 서비스를 흔들 수 있다. 검증은 `ApiProxyService` 가 하고
없으면 `400 MISSING_PARAMETER` 다.

### 2-3. 같은 작업에서 함께 고칠 것

1. **카탈로그 버전** — `version` 을 올리고 `updatedAt` 을 그날 날짜로
2. **`docs/system-architecture.md` API 계약 표** — `GET /open-api/v1/...` 줄 추가, 개수(2026-12-24 "31개") 갱신
3. **`sj-lab-openapi/CLAUDE.md`** — 새 제약(필수 파라미터 등)이 생겼으면 그 이유까지
4. **history 문서** — 무엇이 늘었는지, 외부에서 어떻게 부르는지

**활용 페이지(`sj-lab-openapi-web`)는 고치지 않는다.** 카탈로그를 읽어 화면을 그리므로 항목이 자동으로 늘어난다.
소개 화면의 숫자(열어 둔 API 개수 · 묶음 · 공공데이터 종류)도 2026-12-24 부터 카탈로그로 센다. 그 전에는 "12개 · 공공데이터 6종" 을
손으로 적어 두어 API 가 31개로 늘어도 소개 화면만 그대로였다(사용자 지적: "api에 공원, 대형마트등등 추가되지않았어").
`scripts/check-feature-sync.py` 가 화면 코드에 손으로 적은 개수가 있으면 실패로 잡는다.

### 2-4. 확인

```
mvnw.cmd test            # 카탈로그 형식·중복·GET 검사
```

띄워서 실제로 불러 본다(키가 필요하다 — 활용 페이지의 "내 API 키" 값을 쓴다).

```
curl -G "http://localhost:8100/open-api/v1/<새 경로>" \
  --data-urlencode "bbox=14120000,4500000,14160000,4530000" \
  --data-urlencode "apiKey=내_키"
```

| 확인할 것 | 기대 |
|---|---|
| 정상 호출 | 200 + 원천과 같은 본문 |
| 필수 파라미터 빼고 | 400 `MISSING_PARAMETER` |
| 키 빼고 | 401 `API_KEY_REQUIRED` |
| 카탈로그에 없는 파라미터 추가 | 400 `UNKNOWN_PARAMETER` |
| `GET /open-api/catalog` | 새 항목이 보임 |
| 활용 페이지(4100) | 왼쪽 목록에 새 항목이 생기고 "실행해 보기"가 됨 |

## 3. 자주 틀리는 것

- **`upstream` 오타** — mapservice-rest 매핑 표기가 제각각이라(`busStop-info`, `governmentOffice-info`)
  추측하지 말고 컨트롤러를 열어 복사한다. 틀리면 404가 원천에서 그대로 전달된다.
- **DB를 직접 읽으려는 시도** — 공개 API는 DB에 붙지 않는다. 같은 SQL이 두 저장소에 생기면
  뷰가 바뀔 때 한쪽만 고쳐져 답이 달라진다. 항상 그 데이터를 가진 서비스를 불러 중계한다.
- **글자가 박힌 경로와 경로 변수가 겹치는 것** — `/v1/estate/{t}/complexes/search` 는
  `.../complexes/{aptSeq}` 에도 맞는다. `findByPath` 가 **더 구체적인 쪽**을 고르게 돼 있으니
  순서에 기대지 말 것(2026-12-08 이전에는 적어 둔 순서대로 골랐다).
- **원천 경로를 바꿨는데 카탈로그를 안 고침** — mapservice-rest 의 매핑을 바꾸면 카탈로그 `upstream` 도
  같은 작업에서 고친다. 안 고치면 공개 API만 조용히 404가 된다.
- **응답 본문을 가공** — 상태코드·본문·`Content-Type` 을 그대로 전달한다. 가공하면 원천과 공개 API의
  형식이 갈라진다.

## 4. 한 줄 요약

> 백엔드에 조회 API를 추가했는가? → 열 수 있는 기능인지 4가지로 판단 → 맞으면
> `api-catalog.json` 에 항목 1개 추가 + 버전·계약 표·history 갱신 → `mvnw test` 와 실제 호출로 확인.
> 열지 않기로 했으면 `scripts/check-feature-sync.py` 의 제외 목록에 까닭을 적는다.
