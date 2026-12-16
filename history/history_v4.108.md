# 임장 동선 걷기 · 차 길찾기 추가

- 날짜: 2026-12-16
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

임장 동선의 단지 사이 거리를 직선거리가 아니라 실제 길로 보여 주도록 했습니다.

TMAP(SK open API) 길찾기를 서버가 대신 불러 구간마다 걷거나 차로 가는 실제 거리와 걸리는 시간을 받아 옵니다.
동선 카드에 걷기 · 차 · 직선 버튼이 생기고, 지도에는 실제 길이 실선으로 그려집니다.
차로 가면 택시 예상 요금도 함께 적습니다.
로컬과 운영 모두 TMAP 키를 넣어 실제 길을 확인했습니다. 키가 없으면 지금처럼 직선거리로 보여 줍니다.

```
직선거리가 아니라 외부 길찾기 서비스를 넣어서 진행해줄수있어?
```

(질문으로 고른 것: 길찾기 서비스는 TMAP, 이동 방법은 걷기와 차 둘 다)

## 2. 본 파일 / 바뀐 파일

- `sj-lab-estate` `src/main/java/com/sjlab/estate/route/TmapClient.java` (새 파일) ·
  `route/RouteService.java` (새 파일) · `controller/RouteController.java` (새 파일) ·
  `src/main/resources/application.yml` · `src/test/java/com/sjlab/estate/route/TmapParseTest.java` (새 파일) ·
  저장소 규칙 문서
- `sj-lab-estate-web` `src/useRoadRoute.js` (새 파일) · `src/api.js` · `src/visitRoute.js` ·
  `src/components/RouteCard.js` · `src/components/EstateMap.js` · `src/App.js` · 저장소 규칙 문서
- `sj-lab-k8s-manifests` `sj-lab-estate/values.yaml` · `sj-lab-estate/templates/deployment.yaml`
- `sj-lab` `docs/system-architecture.md` · `docs/dev-environment.md` · `docs/k8s-secrets.md` ·
  `docs/k8s-runbook.md` · `scripts/local-stack.ps1` · `README.md` ·
  `history/history_v4.108.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

DB는 바꾸지 않았습니다.

## 3. 구현한 내용

- [x] 서버에 길찾기 API 두 개를 만들었습니다. `GET /estate/member/route/status`는 키가 있는지 알려 주고, `POST /estate/member/route`는 돌 순서대로 받은 좌표로 구간마다 길을 찾습니다.
- [x] 구간마다 거리, 걸리는 시간, 길 좌표를 돌려주고 차는 택시 예상 요금도 돌려줍니다.
- [x] TMAP 키는 서버 환경변수(`TMAP_APP_KEY`)로만 받습니다. 화면 코드에 두면 공개 저장소라 누구나 가져다 쓸 수 있습니다.
- [x] 로그인한 사람만 길찾기를 부를 수 있습니다. 공개 API에는 열지 않았습니다.
- [x] 같은 두 점은 10분 동안 다시 묻지 않고, 한 사람이 하루 200구간을 넘기면 막습니다. 무료 한도를 지키려는 것입니다.
- [x] 동선 카드에 걷기 · 차 · 직선 버튼이 생겼고 기본은 걷기입니다.
- [x] 카드 위에는 "걸어서 1.8km · 약 24분"처럼 합계를, 구간마다 "걸어서 11분 · 800m"를 적습니다.
- [x] 지도에는 실제 길을 실선으로, 직선은 점선으로 그려 선 모양만 봐도 구분됩니다.
- [x] 걷기와 차를 오가도 한 번 받은 길은 다시 묻지 않습니다.
- [x] 운영 서버가 키를 읽도록 쿠버네티스 차트에 `tmap-credentials` 를 선택 항목으로 넣었고, 로컬 기동 스크립트도 같은 키를 읽습니다.
- [x] 키를 만들고 넣는 명령을 운영 명령 모음(4-2)에 적었습니다.

## 4. 건드리지 않은 것

- DB와 표는 그대로입니다. 받은 길은 저장하지 않습니다. TMAP 약관이 24시간 넘게 저장하지 못하게 합니다.
- 동선 순서를 정하는 방법은 그대로입니다. 시각 순서, 그다음 가까운 곳 순서입니다.
- 대중교통 길찾기는 넣지 않았습니다.
- TMAP 키 발급과 운영 Secret 만들기는 사용자가 직접 합니다.

## 5. 예외 처리

- 키가 없으면 버튼이 생기지 않고 지금처럼 직선거리로 보여 줍니다.
- 길찾기 전체가 실패하면 "길찾기를 하지 못해 직선거리로 보여 드립니다"와 까닭을 적습니다.
- 한 구간만 실패하면 그 구간만 점선 직선으로 잇고 "길을 찾지 못했습니다"를 적습니다. 그때 위 합계는 직선 합계로 적습니다.
- 택시비는 모든 구간에 값이 있을 때만 합쳐 적습니다. 일부만 더하면 적게 보입니다.
- 열 곳이 넘으면 길을 묻지 않고 직선으로 보여 주며 그 까닭을 적습니다.
- 로그인이 풀렸으면 다시 로그인해 달라고 적습니다.
- 걷기와 차를 바꿀 때는 지도를 다시 맞추지 않습니다. 실제 길이 화면 밖으로 나갈 때만 한 번 더 넓힙니다.

## 6. 확인한 것

- [x] 서버 시험(TMAP 응답 읽기, 길 좌표 줄이기) 4건과 기존 카카오 문구 시험이 모두 지나갔습니다.
- [x] 따로 띄운 서버(8121)에서 키가 없을 때 상태가 `ready:false`로 나오고, 로그인 없이 길찾기를 부르면 401이 나왔습니다.
- [x] 화면 빌드가 지나갔습니다. 오류 0건입니다.
- [x] 시험용 길찾기 응답으로 걷기 1.8km · 약 24분, 차 2.0km · 약 6분 · 택시 약 11,800원이 카드에 나왔습니다.
- [x] 걷기 → 차 → 직선 → 걷기를 눌렀을 때 길찾기 요청은 두 번(걷기, 차)만 갔습니다.
- [x] 한 구간 실패, 전체 실패, 키 없음 세 경우 모두 직선으로 돌아가고 까닭이 적혔습니다.
- [x] 화면 폭 1500 · 768 · 430 · 390 · 360에서 가로 넘침 0, 콘솔 오류 0건이고 번호 핀과 실제 길이 모두 보였습니다.
- [x] 쿠버네티스 차트 검사(`helm lint`)가 지나갔고, 그려 본 결과에 `TMAP_APP_KEY`가 선택 항목으로 들어갔습니다.
- [x] 로컬에 실제 TMAP 키를 넣고 확인했습니다. 도곡렉슬 → 래미안대치팰리스 → 은마를 걸어서 2.1km · 약 30분, 차로 2.9km · 약 14분 · 택시 약 10,600원으로 받았고 지도에 실제 길이 그려졌습니다.
- [x] 같은 걷기 길을 다시 부르면 0.01초 만에 미리 담아 둔 값으로 돌아왔습니다.
- [x] 운영에 키를 넣고 서버를 다시 띄운 뒤 준비 상태가 ready:true로 바뀌었습니다. 운영에서도 세 곳을 걸어서 2.1km · 약 30분, 차로 2.9km · 약 13분으로 받았습니다.
- [x] 운영 명령 모음의 확인 명령을 마스터 서버(리눅스)용 grep으로도 적었습니다. findstr이 없어 실제로 막혔습니다. 키 값이 찍히던 printenv 확인은 뺐습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트 (로컬) | http://localhost:4200/ |
| 임장 노트 (운영) | https://sj-lab.co.kr/estate/ |
| 길찾기 준비 상태 (운영) | https://api.sj-lab.co.kr/estate/member/route/status |
| TMAP 키 받는 곳 | https://openapi.sk.com/ |
