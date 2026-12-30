# DB 스크립트 (DDL)

sj-lab 서비스들이 쓰는 표를 만드는 스크립트를 모아 둔 곳입니다. **폴더 이름 = 스키마 이름**입니다.

| 폴더 | 스키마 | 쓰는 서비스 |
|---|---|---|
| `map/` | `map` | `mapservice-rest` — 시설물 아이콘, 내업 기록·사진 |
| `api/` | `api` | `sj-lab-openapi` — 공개 API 키, 사용량 |
| `stats/` | `stats` | `sj-lab-admin` — 사이트 접속 기록(2026-12-18) |
| `admin/` | `admin` | `sj-lab-admin` — 다섯 사이트에 띄우는 공지(2026-12-22), DB 상태판 권한(2026-12-23) |

## 실행 주체 — 에이전트가 아니라 사람

프로젝트 규칙상 **에이전트는 DB를 조회(SELECT)만** 합니다. 여기 있는 스크립트는 DB 권한이 있는 담당자가
직접 실행합니다. 모두 `IF NOT EXISTS`라 여러 번 실행해도 안전합니다.

```bash
psql -h <호스트> -p 5432 -U <계정> -d sjlab -f map/map_facility_office_work.sql
```

## 실행 순서와 주의

| 스크립트 | 먼저 필요한 것 | 실행 전에는 |
|---|---|---|
| `map/map_facility_icon.sql` | - | 아이콘 API가 빈 배열 → 프론트는 기본 아이콘으로 동작(정상) |
| `map/map_facility_office_work.sql` | - | 시설물 목록은 폴백으로 동작, 내업 API만 500 |
| `map/map_facility_office_work_photo.sql` | 위 내업 기록 표(FK) | 내업 사진 API만 500 |
| `map/map_school.sql` | - | **부동산 지도의 학교(학군) 레이어만 안 켜짐** — `GET /estate/status` 의 `facilityKinds` 에서 `school` 이 빠지고 화면이 그 단추를 그리지 않음. 나머지 주변시설 6종·지도·시세는 전혀 영향 없음. 서비스가 60초마다 다시 보므로 실행하면 **재기동 없이** 켜짐. 표를 만든 뒤 **수집을 한 번 불러야** 점이 생긴다(`GET /scheduler/apis/school/list`) — 그 전에 공공데이터포털에서 "전국초중등학교위치표준데이터" **활용신청**이 필요 (2026-12-09 추가, **실행 완료** — 12,004곳 적재) |
| `map/map_park.sql` | - | **부동산 지도의 공원(숲세권) 레이어만 안 켜짐** — `GET /estate/status` 의 `facilityKinds` 에서 `park` 이 빠지고 화면이 그 단추를 그리지 않음. 단지 상세 "주변 환경" 에서도 공원 줄만 빠짐. 나머지 종류·지도·시세는 영향 없음. 60초마다 다시 보므로 실행하면 **재기동 없이** 켜짐. 표를 만든 뒤 **수집을 한 번 불러야** 점이 생긴다(`GET /scheduler/apis/park/list`) — 그 전에 공공데이터포털에서 "전국도시공원정보표준데이터" **활용신청**이 필요 (2026-12-10 추가, **실행 완료 — 17,696곳 적재**) |
| `map/map_park_rekey.sql` | `map/map_park.sql` | 첫 수집분(옛 열쇠) 비우기 — **한 번만** 쓰는 DML. 안 돌리면 같은 공원이 두 번 남음 (2026-12-10, **실행 완료**) |
| `map/map_daycare.sql` | - | **부동산 지도의 어린이집 레이어만 안 켜짐** — `GET /estate/status` 의 `facilityKinds` 에서 `daycare` 가 빠지고 화면이 그 단추를 그리지 않음. 단지 상세 "주변 환경" 에서도 그 줄만 빠짐. 나머지 종류·지도·시세는 영향 없음. 60초마다 다시 보므로 실행하면 **재기동 없이** 켜짐. 표를 만든 뒤 **수집을 한 번 불러야** 점이 생긴다(`GET /scheduler/apis/daycare/list`) — 그런데 **공공데이터포털로는 어린이집을 받을 수 없다**(2026-12-14 확인) — 표준데이터도, 대안으로 본 "한국사회보장정보원_어린이집별 기본정보 조회"(15101154)도 **API 유형이 LINK** 라 포털이 API 를 주지 않고 제공처로 넘긴다. 받으려면 **어린이집정보공개포털(`api.childcare.go.kr`)의 인증키**가 필요하고 수집기도 그 API 에 맞춰 고쳐야 한다(2026-12-10 추가, 표는 **2026-12-14 실행 완료** — 아직 0건) |
| `map/map_library.sql` | - | **부동산 지도의 도서관 레이어만 안 켜짐**(위와 같은 방식). 수집은 `GET /scheduler/apis/library/list`, 포털에서 "전국도서관표준데이터" **활용신청** 필요 (2026-12-10 추가, **2026-12-14 실행 완료 — 3,458곳 적재**) |
| `map/map_market.sql` | - | **부동산 지도의 전통시장 레이어만 안 켜짐**(위와 같은 방식). 수집은 `GET /scheduler/apis/market/list`, 포털에서 "전국전통시장표준데이터" **활용신청** 필요 (2026-12-10 추가, **2026-12-14 실행 완료 — 1,382곳 적재**) |
| `api/openapi_api_key.sql` | - | 키 API만 503, 공개 API 조회는 정상 |
| `api/openapi_api_usage.sql` | 위 키 표(FK) | 〃 |
| `api/openapi_account_policy.sql` | - | **OpenAPI 계정 관리만 막힘** — 관리자 페이지 "API 사용량" 의 "관리"(계정 하루 한도 · 호출 정지)가 숨고 `PUT /admin/openapi/policy` 가 503. 공개 API 는 정책이 없는 것으로 보고 그대로 돈다(기본 한도). 표의 주인은 `api.openapi_api_key` 와 따로다(키가 아니라 계정에 둔다). `openapi_svc` 에 SELECT · INSERT · UPDATE · DELETE 를 이 스크립트가 준다. 두 서버가 60초마다 다시 보므로 **재기동 없이** 켜진다 (2026-12-22 추가, **2026-12-22 실행 완료** — 재기동 없이 `policy_ready:true` 확인) |
| `admin/admin_site_notice.sql` | - | **공지만 막힘** — 관리자 페이지 "공지" 탭이 "표 없음" 안내만 보이고 쓰기는 503, 다섯 사이트의 공지 띠는 뜨지 않는다(빈 목록). 다른 기능은 영향 없음. `admin` 스키마를 만들고 `openapi_svc` 에 스키마 사용 · SELECT · INSERT · UPDATE · 시퀀스 권한을 준다(DELETE 는 주지 않는다 — 공지는 내리기만 한다). 60초마다 다시 보므로 **재기동 없이** 켜진다 (2026-12-22 추가, **2026-12-22 실행 완료** — 재기동 없이 공지 목록 `ready:true` 확인) |
| `admin/admin_grant_read_all_stats.sql` | - | **DB 상태판의 일부만 좁게 보임** — 표가 아니라 권한(`pg_read_all_stats`)을 `openapi_svc` 에 주는 스크립트다. 실행 전에도 관리자 페이지 "DB 상태" 탭은 크기 · 연결 수(계정별) · 캐시 적중률을 다 보여 준다. 다른 계정 연결의 상태와 "지금 도는 쿼리" · 잠금 대기만 관리자 서버 계정 자신의 것으로 좁혀진다. 표 데이터를 읽는 권한은 늘지 않는다. 같은 계정을 쓰는 공개 API · 임장 노트 서버도 다른 계정의 쿼리 글을 읽을 수 있게 되니 실행 여부는 담당자가 정한다. 재기동 없이 30초 안에 반영된다 (2026-12-23 추가, **미실행**) |
| `admin/admin_grant_facility_read.sql` | - | **관리자 페이지 "시설물 보수" 탭이 "권한 없음" 안내만 보임** — 표가 아니라 `openapi_svc` 에 현장조사 시설물 뷰(`qfield.facility_total_view`)와 내업 기록(`map.facility_office_work`) 조회 권한을 주는 스크립트다. 통합 뷰는 sj-qfieldsync 가 표가 바뀔 때마다 지우고 다시 만들어 뷰에 준 권한이 사라지므로 **qfield 스키마 기본 권한**을 함께 건다 — 그래서 **뷰 주인 계정(sj-qfieldsync 계정)으로 접속해** 실행해야 한다. 같은 계정을 쓰는 공개 API · 임장 노트 서버도 시설물을 읽을 수 있게 된다(두 서버 코드는 읽지 않는다). 재기동 없이 10분 안에 켜진다 (2026-12-23 추가, **2026-12-23 실행 완료** — 뷰 주인 계정으로 기본 권한까지 걸린 것을 확인) |
| `stats/stats_site_visit.sql` | - | **접속 기록만 쌓이지 않음** — 다섯 사이트와 로그인 화면이 보내는 기록을 관리자 서버가 조용히 버리고, 관리자 페이지 "접속 현황" 탭과 종합 카드가 "기록 표 없음" 으로 보인다. 다른 기능은 영향 없음. `openapi_svc` 에 INSERT · SELECT 와 시퀀스 권한도 이 스크립트가 준다. 60초마다 다시 보므로 실행하면 **재기동 없이** 켜진다 (2026-12-18 추가, **실행 완료** — 같은 날 기록이 쌓이는 것 확인) |
| `stats/stats_site_visit_identity.sql` | 위 `stats_site_visit.sql` | **누가 들어왔는지만 안 보임** — 아이디 · IP 칸이 없어 예전처럼 익명 값만 쌓이고, 관리자 페이지 "접속 현황" 의 "누가 들어왔나" · "최근 접속" 표가 숨는다. 새 권한은 없다(지우기는 화면에 없고, 필요하면 담당자가 SQL 로 지운다 — 예시는 스크립트 맨 아래). 60초마다 다시 보므로 **재기동 없이** 켜진다 (2026-12-18 추가, **미실행**) |
| `estate/estate_apt.sql` | - | **아파트 매매·전월세 수집이 실패**하고 부동산 화면이 빈 상태. 다른 기능은 영향 없음 |
| `estate/estate_offi.sql` | - | **오피스텔 매매·전월세 수집(`offiTrades`·`offiRents`)이 실패**함. 표 2개(`estate.offi_trade`·`offi_rent`) · 유니크/조회 인덱스 · 월별 뷰 2개 · `openapi_svc`/`mcp_readonly` 조회 권한 포함 (2026-12-18 추가, **2026-12-18 실행 완료** — 매매 663,792건 · 전월세 1,999,934건 적재) |
| `estate/estate_offi_complex.sql` | 위 `estate_offi.sql` | **오피스텔 지도 핀·테두리 기능이 막힘** — 오피스텔 단지 마스터(`estate.offi_complex`) 표·좌표/테두리 인덱스·`openapi_svc`/`mcp_readonly` 조회 권한 포함. 적재는 `scripts/estate-offi-geocode.ps1` (2026-12-18 추가, **2026-12-18 실행 완료** — 20,054건 동기화 · 좌표 19,997건(99.72%) · PNU/필지 경계 19,947건(99.47%) 적재) |
| `estate/estate_rh.sql` | - | **연립·다세대(빌라) 매매·전월세 수집(`rhTrades`·`rhRents`)이 실패**함. 표 2개(`estate.rh_trade`·`estate.rh_rent`) · 유니크/조회 인덱스 · 월별 뷰 2개 · `openapi_svc`/`mcp_readonly` 조회 권한 포함 (2026-12-18 추가, **2026-12-18 실행 완료** — 매매 2,614,109건(2006-01~2026-12) · 전월세 3,075,030건(2011-01~2026-12) 적재) |
| `estate/estate_rh_complex.sql` | 위 `estate_rh.sql` | **연립·다세대(빌라) 지도 핀·테두리 기능이 막힘** — 연립·다세대 단지 마스터(`estate.rh_complex`) 표·좌표/테두리/지번/PNU 인덱스·`openapi_svc`/`mcp_readonly` 조회 권한 포함. 적재는 `scripts/estate-rh-geocode.ps1` (2026-12-22 추가, **2026-12-22 실행 완료** — 266,852건 동기화 · 좌표 256,628건(96.17%) · PNU 256,624건(96.17%) · 필지 경계 256,259건(96.03%) 적재) |
| `estate/estate_sh.sql` | - | **단독·다가구 매매·전월세 수집(`shTrades`·`shRents`)이 실패**함. 표 2개(`estate.sh_trade`·`estate.sh_rent`) · 유니크/조회 인덱스 · 월별 뷰 2개 · `openapi_svc`/`mcp_readonly` 조회 권한 포함 (2026-12-18 추가, **2026-12-18 실행 완료** — 매매 1,525,945건(2006-01~2026-12) · 전월세 6,559,744건(2011-01~2026-12) 적재) |
| `estate/estate_drop_legacy_apt.sql` | 위 `estate_apt.sql` | 옛 `ai.apt_*` 표가 그대로 남아 있음(기능 영향 없음) |
| `estate/estate_apt_monthly_matview.sql` | 위 `estate_apt.sql` | 화면은 그대로 되지만 **전국 조회가 느림**(매매 8.6초·전월세 28.7초 실측). 지역을 고르면 0.04초 — 급하지 않으면 미뤄도 됨 |
| `estate/estate_read_role.sql` | 위 `estate_apt.sql` | **부동산 조회 서비스가 DB에 붙지 못함** — `GET /estate/status` 가 `ready:false`, 조회는 503. 서비스·화면은 뜨고 "준비되지 않았다"고 안내함(2026-10-12 추가) |
| `estate/estate_grant_openapi_svc.sql` | 위 `estate_apt.sql` | **운영 부동산 조회가 막힘** — `GET /estate/status` 가 `reason: CONNECT_FAILED`. 운영이 `openapi-db-credentials`(계정 `openapi_svc`)를 공유하는데 그 계정에 estate 읽기 권한이 없기 때문(2026-10-13 추가, **지금 필요한 스크립트**) |
| `estate/estate_apt_kapt_drop.sql` | 없음(표 주인 계정으로) | **지울 표 `estate.apt_kapt` 가 남아 있음** — 단지 기본 정보(K-apt)는 2026-12-28 에 표를 만들고 받기 시작했다가 2026-12-29 사용자 결정으로 뺐다. 코드는 되돌렸고 만들던 스크립트는 `trash/2026-12-29/sj-lab/db/estate/estate_apt_kapt.sql`. 지금 어느 서비스도 이 표를 읽지 않아, 실행 전에도 막히는 기능은 없다(2026-12-29 추가, **미실행**) |
| `estate/estate_apt_complex.sql` | 위 `estate_apt.sql` | **지도 기능이 막힘** — 단지 좌표를 담을 표가 없어 지오코딩 배치가 500. 지금 화면(지역·단지·평형)은 그대로 동작(2026-10-14 추가) |
| `estate/estate_apt_rent_deposit_cleanup.sql` | 위 `estate_apt.sql` | **DML(DELETE)** — 표 생성이 아니라 자료 정리. 안 돌리면 **전월세 거래 건수가 실제보다 많게 보임**(같은 계약이 "보증금 빈 행 + 받은 행" 두 줄로 남음). **전월세를 재수집한 뒤에** 돌릴 것(순서를 바꾸면 안 됨). 재수집 드라이버는 `scripts/estate-rent-deposit-refill.ps1` (2026-11-12 추가) |
| `estate/estate_member.sql` | 위 `estate_apt.sql` | **회원 기능만 막힘** — 관심 단지·최근 본 단지·메모를 담을 표(`member` 스키마 3개)가 없어 `GET /estate/member/status` 가 `ready:false`·`NO_TABLE` 로 답하고 화면이 관심 단추를 숨김. **지도·시세 조회는 전혀 영향 없음.** 서비스가 60초마다 다시 확인하므로 실행하면 **재기동 없이** 켜진다. 권한도 이 스크립트가 준다(`openapi_svc` 에 `member` 스키마만 쓰기 — `estate` 는 조회만 그대로) (2026-11-24 추가, **미실행**) |
| `estate/estate_member_target.sql` | 위 `estate_member.sql` | **목표가 알림만 막힘** — 관심 단지에 "얼마가 되면 알려 줘"를 적는 컬럼 6개(`target_*`)가 없어 `GET /estate/member/status` 가 `target_ready:false` 로 답하고 화면이 🎯 단추만 숨김. **관심 담기·메모·지도는 전혀 영향 없음.** 서비스가 60초마다 다시 확인하므로 실행하면 **재기동 없이** 켜진다 (2026-11-25 추가, **2026-11-26 실행 완료** — 재기동 없이 `target_ready:true` 로 바뀐 것 확인) |
| `estate/estate_member_kakao.sql` | 위 `estate_member_target.sql` | **카카오톡 알림만 막힘** — 연결 정보 표(`member.estate_kakao`)와 보낸 기록 컬럼(`target_notified_ymd`)이 없어 `GET /estate/member/kakao/status` 가 `ready:false` 로 답하고 화면이 연결 단추를 숨김. **목표가 화면 배지·관심 담기·지도는 전혀 영향 없음.** 카카오 앱 키(`KAKAO_REST_API_KEY`)도 함께 있어야 켜진다 (2026-11-26 추가, **2026-11-26 실행 완료**) |
| `estate/estate_member_new_deal.sql` | 위 `estate_member_kakao.sql` | **새 거래 카카오톡 알림만 막힘** — 어디까지 알렸나(`estate_favorite.deal_notified_ymd`)와 받을지 스위치(`estate_kakao.notify_new_deal`)가 없어 `GET /estate/member/kakao/status` 가 `new_deal_ready:false` 로 답하고 화면이 "새 거래도 받기" 만 숨김. **목표가 카카오 알림·화면 배지는 전혀 영향 없음.** 컬럼 2개가 **둘 다** 있어야 켜진다(하나만 있으면 질의가 오류) (2026-12-08 추가, **미실행**) |
| `estate/estate_member_review.sql` | 위 `estate_member.sql` | **임장 체크리스트만 막힘** — 점수 표(`member.estate_review`)가 없어 `GET /estate/member/status` 가 `review_ready:false` 로 답하고 화면이 임장 기록 줄과 비교 창의 점수 항목만 숨김. **관심 담기·메모·목표가·지도는 전혀 영향 없음.** 서비스가 60초마다 다시 확인하므로 실행하면 **재기동 없이** 켜진다 (2026-12-01 추가, **2026-12-01 실행 완료** — 재기동 없이 `review_ready:true` 로 바뀐 것 확인) |
| `estate/estate_member_review_file.sql` | 위 `estate_member_review.sql` | **임장 사진·동영상만 막힘** — 첨부 표(`member.estate_review_file`)가 없어 `GET /estate/member/status` 가 `review_file_ready:false` 로 답하고 화면이 임장 모달의 사진·동영상 영역만 숨김. **점수·한 줄평·관심·메모·지도는 전혀 영향 없음.** 사진 10MB · 동영상 30MB, 단지당 사진 10장 · 동영상 2개 (2026-12-01 추가, **2026-12-01 실행 완료**) |
| `estate/estate_member_review_extra.sql` | 위 `estate_member_review.sql` · `estate_member_review_file.sql` | **주차 점수·사진 설명만 막힘** — `estate_review.score_parking` 과 `estate_review_file.caption` 이 없어 `GET /estate/member/status` 가 `review_extra_ready:false` 로 답하고 화면이 주차 줄과 사진 설명 칸만 숨김. **나머지 점수·한 줄평·사진·동영상은 전혀 영향 없음.** 기존 CHECK 제약 두 개를 다시 거는 것이 핵심(안 그러면 주차에 7점이 들어가고, 주차만 매긴 기록이 거부된다) (2026-12-02 추가, **2026-12-08 실행 확인** — `score_parking`·`caption` 둘 다 있음) |
| `estate/estate_member_visit_plan.sql` | 위 `estate_member.sql` | **임장 계획만 막힘** — 계획 표(`member.estate_visit_plan`)가 없어 `GET /estate/member/status` 가 `plan_ready:false` 로 답하고 화면이 임장 계획 탭과 단지 상세의 📅 단추만 숨김. **관심 담기·메모·목표가·임장 기록·지도는 전혀 영향 없음.** `bigserial` 이라 **시퀀스 권한까지** 줘야 INSERT 가 된다. 서비스가 60초마다 다시 확인하므로 실행하면 **재기동 없이** 켜진다 (2026-12-15 추가, **2026-12-15 실행 완료** — 재기동 없이 `plan_ready:true` 로 바뀐 것 확인) |
| `estate/estate_member_visit_plan_kakao.sql` | 위 `estate_member_visit_plan.sql` | **임장 날 카카오톡 알림만 막힘** — `notify_kakao`·`kakao_notified_at` 칸이 없어 `GET /estate/member/kakao/status` 가 `visit_notify_ready:false` 로 답하고 임장 계획 창이 카카오 줄만 숨김. **계획 저장·목록·목표가 알림은 전혀 영향 없음.** 칸 2개가 **둘 다** 있어야 켜진다. 기본값은 꺼짐이라 예전에 저장한 계획은 쪽지를 보내지 않는다. 60초마다 다시 확인하므로 칸만 보면 **재기동 없이** 켜진다. 이 칸을 읽는 서버 코드가 먼저 떠 있어야 한다 (2026-12-15 추가, **2026-12-15 실행 완료** — 부동산 서버를 새 코드로 다시 띄운 뒤 `visit_notify_ready:true`) |
| `estate/estate_member_review_asking.sql` | 위 `estate_member_review.sql` | **호가·중개사 칸만 막힘** — `asking_price`·`asking_pyeong`·`agent_nm`·`agent_tel`·`agent_memo` 가 없어 `GET /estate/member/status` 가 `review_asking_ready:false` 로 답하고 화면이 임장 기록 창의 호가 영역과 비교 창·보고서의 호가 줄만 숨김. **점수·한 줄평·사진·비교는 전혀 영향 없음.** 다섯 칸이 **모두** 있어야 켜진다. 빈 행 금지 CHECK 를 다시 거는 것이 핵심(안 그러면 점수 없이 호가만 적은 기록이 거부된다). 60초마다 다시 확인하므로 칸만 더하면 **재기동 없이** 켜진다 (2026-12-16 추가, **2026-12-16 실행 확인** — `review_asking_ready:true`) |
| `estate/estate_member_review_listing.sql` | 위 `estate_member_review_asking.sql` | **매물이 한 개로 묶일 뿐** — 표 `member.estate_review_listing` 과 기록 표의 `listing_count` 가 없어 `review_listing_ready:false` 이고 임장 기록 창이 호가를 예전처럼 한 건만 받음. **점수·사진·비교·보고서는 영향 없음.** 예전 호가 칸 값을 매물 한 개로 옮겨 적고(두 번 실행해도 한 벌), 빈 행 금지 CHECK 에 `listing_count > 0` 을 더한다. **시퀀스 권한(`GRANT USAGE, SELECT ON SEQUENCE ...listing_id_seq`)이 빠지면 조회는 되는데 저장이 거부된다** (2026-12-17 추가, **2026-12-17 실행 확인** — 표·옮겨 적기·CHECK 는 됐고 시퀀스 권한만 빠져 있었음) |
| `estate/estate_member_report_share.sql` | 위 `estate_member.sql` | **보고서 링크 공유만 막힘** — 표 `member.estate_report_share` 가 없어 `GET /estate/member/status` 가 `share_ready:false` 로 답하고 화면이 "링크로 공유" 버튼과 내 임장 노트 "공유" 탭을 숨김. 점수·사진·보고서 뽑기는 영향 없음 (2026-12-30 추가, **2026-12-30 실행 확인** — 표·`openapi_svc` 권한·시퀀스 권한 모두 있음) |
| `estate/estate_apt_complex_index.sql` | 위 `estate_apt.sql` | **2026-11-17 실행 완료** — 새 지역에서 단지를 처음 누를 때 약 2초였던 것이 **160~190ms**(DB 쿼리 1,870ms → 33ms, 두 번째 0.4ms). 인덱스 2개 **377MB** 추가. 실행은 `CONCURRENTLY` 없이 DB 툴에서 했다(툴이 트랜잭션으로 감싸 25001 오류가 나기 때문 — 스크립트 6절) |
| `estate/estate_complex_search_trgm.sql` | `estate.apt_complex` · `estate.offi_complex`, `pg_trgm` | **관리자 데이터 관리에서 단지 주소 검색만 막힘** — 인덱스가 없으면 이름 · 단지 키로만 찾고 화면에 안내가 뜬다. 이름 검색 · 좌표 없는 단지 보기 · 부동산 지도는 영향 없음 (2026-12-21 추가, **미실행**) |
| `estate/estate_vacuum_trade.sql` | 실거래 표 여덟 개 | **표 생성이 아니라 정리(VACUUM)** — 데이터는 바뀌지 않는다. 안 돌리면 **관리자 "수집 달력" 의 전 기간 세기가 40분** 걸린다(인덱스만 읽어도 "모두 보임" 표시가 빠진 페이지는 표 본문을 다시 읽는다, 오피스텔 매매 표시 10%). 읽기 · 쓰기를 막지 않지만 약 7.6GB 를 읽으니 새벽이 좋다. **트랜잭션으로 감싸면 오류**(psql `-f` 또는 한 줄씩). 4절은 넣기만 하는 표가 저절로 정리되는 기준을 20% → 1% 로 낮추는 선택 항목 (2026-12-23 추가, **미실행**) |

- **스키마를 바꾸지 말 것**: `qfield` 스키마는 `sj-qfieldsync` 워커가 관리하며, 프로젝트 이름 패턴이 아닌
  표를 "삭제된 프로젝트 표"로 보고 지웁니다(2026-09-16·09-18 실제로 두 번 삭제됨). 앱이 쓰는 표는 `map`,
  공개 API 관련 표는 `api` 스키마에 둡니다.
- **스키마별 용도**(2026-10-06 정리): `map` 지도·시설물 / `api` 공개 API 키·사용량 /
  `estate` 부동산 실거래(아파트 매매·전월세) / `member` **사람이 화면에서 만드는 데이터**(관심 단지·메모,
  2026-11-24 추가) / `ai` **AI·RAG 관련 표만**(아파트 데이터는 `estate` 로 이전) /
  `qfield` 현장조사 동기화(워커 관리).
- **`estate_drop_legacy_apt.sql` 은 되돌릴 수 없습니다** — 옛 `ai.apt_trades`(1,075만 행, 2006~2025)와
  `ai.apt_rents`(1,253만 행, 2011~2025)가 사라집니다. 그래서 DROP 문은 **주석 처리해 두었고**,
  버리지 않고 `estate` 로 옮기는 INSERT 문도 같은 파일에 함께 있습니다. 어느 쪽으로 할지 정한 뒤 주석을 풀 것.
- 표가 없을 때의 동작은 위 표대로 **기능 일부만 막히고 서비스는 뜹니다**. 폴백을 없애지 마세요.
- 실행했으면 그 작업의 `history/` 문서에 대상 DB·계정·결과를 남깁니다.

## 관련 문서

- 전체 구조와 표가 쓰이는 맥락: `docs/system-architecture.md`
- 운영 Secret(접속 정보): `docs/k8s-secrets.md`
- 각 서비스의 코드 규칙: `mapservice-rest/CLAUDE.md`, `sj-lab-openapi/CLAUDE.md`
