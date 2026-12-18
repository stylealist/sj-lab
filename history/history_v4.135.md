# 오피스텔 매매 · 전월세 스케줄러 수집 · 표 스크립트 · 백필 드라이버 추가

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

부동산 실거래 수집에 아파트 매매와 전월세만 있던 것을 오피스텔 매매와 전월세까지 받을 수 있게 추가했습니다.

활용신청 후 공공데이터포털 API를 직접 호출해 보니 예비 키(APIS_SERVICE_KEY_2)로 오피스텔 매매와 전월세 모두 HTTP 200 정상 응답이 왔습니다. 강남구 2025년 11월 기준으로 매매 102건, 전월세 345건이 조회되었고 실제 XML 항목 18개씩을 확인했습니다.

확인한 항목에 맞춰 표와 인덱스, 월별 집계 뷰, 조회 권한을 만드는 스크립트(db/estate/estate_offi.sql)를 작성했습니다. 스케줄러(sj-lab-scheduler)에 아파트와 같은 구조로 오피스텔 매매(매일 06:30)와 전월세(매일 07:30) 자동 수집 및 과거 기간 받기(백필) 주소를 넣었습니다. 과거 기간을 구간별로 내려가며 받는 스크립트(scripts/estate-offi-backfill.ps1)와 관리자 페이지 배치 현황 항목도 함께 추가했습니다.

표 생성(DDL)은 프로젝트 규칙상 담당자가 직접 실행해야 하므로 스크립트만 먼저 준비해 두었습니다. 표가 생성되면 바로 과거 데이터 수집을 시작할 수 있습니다.

```
활용신청했어 동일하게 스케쥴러에도 아파트처럼 추가해주고 데이터 받아줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-scheduler` `src/main/java/com/example/scheduler/dto/OffiTradesInfoDto.java` (새 파일) · `OffiRentsInfoDto.java` (새 파일) · `mapper/ApisDataMapper.java` · `src/main/resources/mapper/ApisDataApi.xml` · `service/ApisDataService.java` · `service/impl/ApisDataServiceImpl.java` · `controller/ApisDataSchedulerController.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin` `src/main/resources/mapper/AdminMapper.xml` · `src/main/java/com/sjlab/admin/service/AdminService.java`
- `sj-lab` `db/estate/estate_offi.sql` (새 파일) · `db/README.md` · `scripts/estate-offi-backfill.ps1` (새 파일) · `history/history_v4.135.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 공공데이터포털 오피스텔 매매(RTMSDataSvcOffiTrade)와 전월세(RTMSDataSvcOffiRent) 응답을 예비 키로 확인하고 실제 항목 18개씩을 검증했습니다.
- [x] db/estate/estate_offi.sql 을 작성했습니다. estate.offi_trade, estate.offi_rent 표와 중복 방지 인덱스, 조회 인덱스, 월별 집계 뷰 2개, openapi_svc 와 mcp_readonly 조회 권한을 담았습니다.
- [x] sj-lab-scheduler 에 오피스텔 매매(매일 06:30, /apis/housing/offiTrades)와 전월세(매일 07:30, /apis/housing/offiRents) 수집과 과거 기간 받기 기능을 추가했습니다.
- [x] 과거 기간을 1개월 단위로 내려가며 받는 scripts/estate-offi-backfill.ps1 을 추가했습니다.
- [x] 관리자 서버(sj-lab-admin) 배치 현황에 오피스텔 매매와 전월세 표를 추가했습니다.
- [ ] 실제 표 생성과 오피스텔 과거 데이터 적재는 담당자의 estate_offi.sql 실행 후 진행합니다.

## 4. 건드리지 않은 것

- 표 생성(DDL)과 스케줄러 적재 실행은 프로젝트 규칙상 담당자 실행 전까지 실행하지 않았습니다.
- 부동산 조회 서버(sj-lab-estate)와 임장 노트 화면(sj-lab-estate-web)의 오피스텔 조회 열기는 데이터 적재 완료 뒤 진행하도록 이번 단계에서는 건드리지 않았습니다.
- 기존 아파트 수집 코드와 스케줄 시각(06:00, 07:00)은 그대로 두었습니다.

## 5. 예외 처리

- 주 키(APIS_SERVICE_KEY)가 오피스텔 API에서 403을 돌려주면 selectServiceKeyFor 가 자동으로 예비 키(APIS_SERVICE_KEY_2)를 골라 수집합니다.
- 거래금액과 보증금에 쉼표(예: 20,794)가 섞여 들어오므로 toLong 으로 쉼표를 제거해 저장합니다.
- 자연키 중복 방지 인덱스(NULLS NOT DISTINCT)와 ON CONFLICT DO NOTHING 으로 같은 달을 다시 받아도 중복이 쌓이지 않습니다.
- 호출 한도(429)로 건너뛴 요청이 생기면 백필 스크립트가 커서를 옮기지 않고 대기한 뒤 같은 구간을 다시 받습니다. 호출 실패가 나도 커서를 전진시키지 않고 중단합니다.

## 6. 확인한 것

- [x] APIS_SERVICE_KEY_2 로 오피스텔 매매(강남구 2025-11: 102건)와 전월세(345건) 모두 HTTP 200 OK 응답을 확인했습니다.
- [x] sj-lab-scheduler JDK 17 clean package 빌드가 오류 없이 통과했습니다(target/sj-lab-scheduler.jar).
- [x] sj-lab-admin 단위 테스트 3건이 모두 통과했습니다.
- [ ] 담당자가 db/estate/estate_offi.sql 을 실행한 뒤 스케줄러를 띄워 오피스텔 데이터를 백필합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 오피스텔 매매 백필 (로컬) | http://localhost:8140/scheduler/apis/housing/offiTrades?from=202511&to=202511 |
| 오피스텔 전월세 백필 (로컬) | http://localhost:8140/scheduler/apis/housing/offiRents?from=202511&to=202511 |
