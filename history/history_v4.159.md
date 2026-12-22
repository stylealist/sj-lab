# 데이터 관리 탭 추가

- 날짜: 2026-12-21

## 1. 뭐 했는지

관리자 페이지에 수집 표의 줄을 읽기만 하는 데이터 관리 탭을 추가했습니다. 표 목록, 한 쪽 50줄, 이름 검색, 좌표 없는 단지 보기를 넣었고, 고치거나 지우는 기능은 넣지 않았습니다.

```
이제 어드민 기능 더 추가하려고하는데 추가할 기능 있을까?
데이터 관리 기능을 만들 수 있어?
진행해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` `src/main/java/com/sjlab/admin/service/DataBrowseCatalog.java` (새 파일) · `src/main/java/com/sjlab/admin/service/DataBrowseService.java` (새 파일) · `src/main/java/com/sjlab/admin/controller/AdminController.java` · `src/main/java/com/sjlab/admin/controller/AdminExceptionHandler.java` · `src/main/java/com/sjlab/admin/service/TourMasker.java` · `src/test/java/com/sjlab/admin/service/DataBrowseCatalogTest.java` (새 파일) · `src/test/java/com/sjlab/admin/service/TourMaskerTest.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/DataPanel.js` (새 파일) · `src/api.js` · `src/App.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `db/estate/estate_complex_search_trgm.sql` (새 파일) · `db/README.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.159.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /admin/data/tables` · `GET /admin/data/rows`
- 연관 표: `estate.apt_complex` · `estate.offi_complex` · `estate.apt_trade` · `estate.apt_rent` · `estate.offi_trade` · `estate.offi_rent` · `map` 시설 표 · `qfield.facility_total_view`

## 3. 구현한 내용

- ✓ 관리자 서버에 허용 목록의 표만 여는 조회 API를 추가했습니다. 회원 표와 API 키 표는 목록에 없습니다.
- ✓ 한 쪽에 50줄씩 읽고, 실거래 표는 연도 · 월 · 시군구 코드 5자리가 있어야 줄을 읽습니다.
- ✓ 단지 표는 이름과 단지 키로 찾고, 좌표 없는 단지만 볼 수 있습니다. 아파트 단지 이름 검색은 748ms, 좌표 없는 단지 첫 쪽은 404ms에 50줄이 나왔습니다.
- ✓ 둘러보기 계정에서는 단지 · 시설명, 주소, 좌표, 전화를 `(가림)` 으로 바꿉니다.
- ✓ 관리자 화면에 데이터 관리 탭을 추가했습니다. 폰에서는 줄을 카드로 세워 보여 줍니다.
- ☐ 단지 주소 검색 인덱스(`db/estate/estate_complex_search_trgm.sql`)는 스크립트만 두었습니다. 에이전트는 DB를 바꾸지 않으므로 담당자가 실행하기 전에는 주소로 찾지 않고, 화면에 안내 문구가 뜹니다.
- ☐ 관리자 계정으로 가리지 않은 원본 이름은 확인하지 못했습니다. 관리자 비밀번호를 쓰지 않았습니다.

## 4. 건드리지 않은 것

- 표의 줄을 고치거나 지우는 기능은 넣지 않았습니다.
- 공개 API 목록(`sj-lab-openapi`)에는 이번 조회 API를 열지 않았습니다.
- 운영 배포와 발행 페이지 다시 올리기는 하지 않았습니다.
- 저장과 올리기는 요청이 없어 하지 않았습니다.

## 5. 예외 처리

- 목록에 없는 표를 열면 400과 `UNKNOWN_TABLE` 로 답합니다.
- 로그인하지 않으면 401입니다.
- 실거래 표를 연도 · 월 · 시군구 없이 열면 줄을 읽지 않고 조건을 고르라는 안내를 보여 줍니다.
- 현장 시설물 표는 조회 권한이 없어 목록에 권한 없음으로 나옵니다.
- 단지 주소 검색 인덱스가 없으면 이름과 단지 키로만 찾고, 화면에 그 안내를 보여 줍니다.
- 줄을 읽지 못하면 화면이 줄을 읽지 못했다고 보여 줍니다.

## 6. 확인한 것

- `sj-lab-admin` 단위 테스트(`mvnw.cmd test`)가 통과했고, 이어서 만든 jar로 로컬 관리자 서버를 다시 띄웠습니다.
- `sj-lab-admin-web` 프로덕션 빌드(`npm run build`)가 통과했습니다. 기존 번들 크기 경고만 있었습니다.
- 로컬 관리자 화면(`http://localhost:4300`)에서 표 18개, 아파트 단지 첫 쪽 50줄, 이름 `래미안` 검색 50줄, 좌표 없는 단지 1쪽과 2쪽 각 50줄, 실거래 조건 안내, 강남구 2026년 1월 실거래 50줄을 확인했습니다. 둘러보기 계정에서는 단지 이름과 주소가 `(가림)` 이었습니다.
- 화면 폭 360 · 390 · 430 · 768 · 1500에서 가로 넘침은 없었습니다. 360 · 390 · 430에서는 표 대신 카드가 나왔고, 768 · 1500에서는 표가 나왔습니다. 콘솔 오류는 0건이었습니다.
- 접속 URL

| 대상 | URL |
|---|---|
| 공유 웹사이트(발행) | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 화면 | http://localhost:4300 |
| 관리자 API | http://localhost:8100/admin/status |
| 로그인 | http://localhost:8100/auth/login.html |
