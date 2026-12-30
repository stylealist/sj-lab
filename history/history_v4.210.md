# 임장 보고서 링크 공유 추가

- 날짜: 2026-12-30

## 1. 뭐 했는지

임장 보고서를 링크로 나눌 수 있게 했습니다. 지금까지 보고서는 PDF 로 저장해 파일을 건네야만 남에게 보여 줄 수 있었습니다. 같이 집을 보러 다니는 가족 · 친구는 sj-lab 계정이 없는 경우가 많아, 링크 하나만 있으면 로그인 없이 보게 했습니다. 사용자가 정한 대로 링크가 있는 누구나 볼 수 있고, 사진 · 본 매물(중개사 이름 · 연락처 포함) · 메모까지 모두 담기며, 주인이 끌 때까지 열려 있습니다.

```
보고서 같이보기 해줘
```

- 누가 볼 수 있나: 링크 있는 누구나 (추천)
- 무엇을 담나: 사진, 중개사 이름·연락처, 단지 메모, 모두
- 언제까지: 끌 때까지

## 2. 본 파일 / 바뀐 파일

- 본 파일: `MemberService.java`(임장 기록 · 사진 · 메모 읽기) · `visitReport.js` · `ComplexCompare.js` · `VisitReview.js` · `MyPage.js` · `App.js` · `api.js` · `webpack.config.js` · `public/index.html` · Jenkins `sj-lab-estate-web-pipeline.groovy`(배포가 `build/` 를 통째로 옮기는지) · `sj-lab-admin` `AdminService.java` · `MembersPanel.js` · `member` 스키마(MCP 조회)
- `sj-lab-estate` `service/ReportShareService.java`(새 파일) · `controller/ShareController.java`(새 파일) · `controller/MemberController.java` · `service/MemberService.java` · `ReportShareInputTest.java`(새 파일) · `CLAUDE.md`
- `sj-lab-estate-web` `src/share.js`(새 파일) · `public/share.html`(새 파일) · `src/components/ShareLinkButton.js`(새 파일) · `src/components/SharedReports.js`(새 파일) · `src/shareReady.js`(새 파일) · `src/reviewItems.js`(새 파일) · `src/components/visitReport.js` · `src/components/ComplexCompare.js` · `src/components/VisitReview.js` · `src/components/MyPage.js` · `src/App.js` · `src/api.js` · `webpack.config.js` · `CLAUDE.md`
- `sj-lab-admin` `service/AdminService.java` · `mapper/AdminMapper.java` · `mapper/AdminMapper.xml` · `CLAUDE.md`
- `sj-lab-admin-web` `src/components/MembersPanel.js` · `CLAUDE.md`
- `sj-lab` `db/estate/estate_member_report_share.sql`(새 파일) · `db/README.md` · `scripts/check-feature-sync.py` · `docs/feature-sync-checklist.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.210.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `POST`·`GET /estate/member/shares`, `DELETE /estate/member/shares/{shareId}`(로그인), `GET /estate/share/{token}` · `GET /estate/share/{token}/files/{aptSeq}/{fileId}`(로그인 없이) 가 새로 생겼습니다. `GET /estate/member/status` 에 `share_ready`, `GET /admin/members` 에 `report_share_count` · `report_share_view_count` 가 더해졌습니다.

## 3. 구현한 내용

- ✓ 링크를 담을 표 `member.estate_report_share` 를 만드는 스크립트를 썼습니다. 담당자가 같은 날 실행해 표 · 권한이 모두 있는 것을 확인했습니다.
- ✓ 비교 창 머리말에 "링크로 공유", 임장 체크리스트 창 아래에 "링크 공유" 버튼을 붙였습니다. 누르면 링크 · 복사 · 열어 보기 · (폰은) 보내기가 있는 창이 뜨고, 중개사 연락처 · 메모도 함께 보인다는 것과 기록을 고치면 받은 사람도 고친 것을 본다는 것을 적어 둡니다.
- ✓ 내 임장 노트에 "공유" 탭을 만들었습니다. 담은 단지 · 만든 날 · 열어 본 횟수가 보이고 링크 복사 · 열어 보기 · 끄기를 할 수 있습니다. 끄기는 한 번 더 묻습니다.
- ✓ 받는 사람이 여는 페이지(`share.html`)를 따로 만들었습니다. 사이트 첫 화면에는 로그인 확인 코드가 있어 계정 없는 사람이 들어올 수 없기 때문입니다. 생김새는 새 창 보고서와 같은 코드로 그려 같습니다. 번들은 32KB 입니다.
- ✓ 링크를 열 때마다 주인의 지금 기록을 읽습니다. 기록을 따로 복사해 두지 않아 고친 내용이 바로 보입니다.
- ✓ 링크 값은 32자 난수입니다. 끈 링크는 다시 켜지 않고, 열린 링크는 한 사람 50개까지입니다.
- ✓ 보고서 틀을 한 벌로 모았습니다. 한 단지짜리 · 여러 단지짜리 · 공유 페이지가 같은 틀을 씁니다.
- ✓ 관리자 회원 현황에 "공유 링크" · "공유 열람" 숫자와 사람별 "공유" 칸을 더했습니다.

## 4. 건드리지 않은 것

- 공개 API 에는 열지 않았습니다. 한 사람의 개인 기록이고 링크 값이 곧 열쇠라 목록으로 열 수 없습니다. 검사 스크립트의 제외 목록에 까닭을 적었습니다.
- 동영상은 공유 페이지에 싣지 않고 개수만 적습니다. 받는 사람 화면이 통째로 받아야 해서 뺐습니다.
- 누가 링크를 열었는지는 남기지 않습니다. 열어 본 횟수와 마지막 시각만 셉니다.
- 사이트 번들 이름(`bundle.js`)과 배포 잡 · 사이트 점검 표식은 그대로 두었습니다.
- 아직 저장하지도 올리지도 않았습니다.

## 5. 예외 처리

- 표가 없거나 권한이 없으면 공유 버튼과 탭만 숨고 나머지는 그대로입니다. 60초마다 다시 봅니다.
- 없는 링크 · 끈 링크 · 값이 빠진 주소는 받는 사람 화면에 각각 다른 글로 알립니다.
- 받는 사람 응답에 주인 아이디를 싣지 않습니다.
- 사진은 그 링크에 담긴 단지 것만 내줍니다. 다른 단지 사진 번호를 넣으면 404 입니다.
- 주인이 기록을 지우면 그 단지는 "아직 남긴 기록이 없습니다" 로 보입니다.
- 관리자 서버는 링크 값 · 담은 단지 · 제목을 읽지 않습니다.

## 6. 확인한 것

- ✓ `sj-lab-estate` 시험이 모두 통과했습니다(새 시험 4개 포함). `sj-lab-admin` 시험도 통과했습니다.
- ✓ 체험용 계정으로 로컬에서 링크를 만들고, 로그인 없이 열고, 사진을 받고, 공유하지 않은 단지 사진이 404 인 것을 봤습니다. 끈 뒤에는 `SHARE_REVOKED` 가 나왔습니다. 시험 링크 두 개는 모두 꺼 두었습니다.
- ✓ 공유 페이지를 360 · 390 · 430 · 768 · 1500 폭에서 열어 가로 넘침 0 · 사진 표시 · 코드 오류 0 을 확인했습니다. 없는 링크를 열 때 브라우저가 404 응답을 콘솔에 한 줄 적는 것은 그대로입니다.
- ✓ 내 임장 노트 공유 탭도 다섯 폭에서 넘침 0 · 오류 0 이었고, 비교 창 머리말 버튼 셋이 360px 에서도 창 안에 들어갔습니다.
- ✓ 관리자 회원 현황 응답에 공유 숫자가 있고 링크 값은 없는 것을 봤습니다.
- ✓ `check-feature-sync.py` · `check-layer-sync.py` 가 통과했습니다. 임장 노트 · 관리자 화면 운영 빌드도 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(로컬) | http://localhost:4200 |
| 공유 페이지(로컬, 링크 값 필요) | http://localhost:4200/share.html#t=… |
| 관리자 페이지(로컬) | http://localhost:4300 |
