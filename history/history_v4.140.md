# 관리자 서버 배포 파이프라인 수정 (부동산 서버 원본 기준)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

관리자 서버(sj-lab-admin)의 Jenkins 파이프라인 원본을 사용자가 붙여 넣은 부동산 서버(sj-lab-estate) 파이프라인과 같은 구조와 설명으로 다시 썼습니다. 이미지 이름, 차트 폴더, 저장소 주소, 확인 주소(`/admin/status`)만 바꾸고 나머지는 같게 두었습니다.

관리자 권한 기준이 QFieldCloud 조직 admin 역할로 바뀐 것(v4.139)에 맞춰 두 가지를 더했습니다. 로그인 서버를 먼저 배포해야 한다는 안내와, 확인 단계가 옛 판 서버의 응답을 성공으로 잡지 않도록 `admin_source` 값이 보일 때까지 기다리는 부분입니다.

```
(sj-lab-estate 서버 파이프라인 원본 붙여 넣음) 이걸 참고해서 만들어줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab` `docs/jenkins/sj-lab-admin-pipeline.groovy` · `docs/jenkins/sj-lab-admin-job-config.xml` · `history/history_v4.140.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`
- `sj-lab-admin` `Dockerfile` (주석만)

## 3. 구현한 내용

- [x] 부동산 서버 파이프라인의 설명 주석(흐름 · 자격 증명 · 주의할 점 · 처음 배포할 때)을 관리자 서버에 맞게 옮겼습니다.
- [x] 확인 단계가 `/admin/status` 응답에 `admin_source`가 있을 때까지 최대 5분 기다립니다.
- [x] DB 접속이 준비되지 않았을 때 어떤 Secret을 볼지 안내 문구를 적었습니다.
- [x] 잡 설정 XML을 원본에서 다시 만들었습니다.
- [x] Dockerfile 주석에서 더 쓰지 않는 `ADMIN_USERNAMES`를 뺐습니다.

## 4. 건드리지 않은 것

- 빌드 · 이미지 · 매니페스트 갱신 단계의 명령은 바꾸지 않았습니다.
- Jenkins 잡은 고치지 않았습니다. 사용자가 `PROD-SJ-LAB-ADMIN` 잡에 원본을 붙여 넣어야 합니다.
- 로그인 서버 파이프라인은 바꾸지 않았습니다.

## 5. 예외 처리

- 롤아웃 중 옛 판 서버가 먼저 답하면 `admin_source`가 없어 계속 기다립니다.
- 5분 안에 새 판이 답하지 않으면 실패로 끝내고 ArgoCD 등록 여부를 확인하라고 알립니다.
- DB 접속이 준비되지 않았으면 실패가 아니라 경고로 알립니다.

## 6. 확인한 것

- [x] 다시 만든 설정 XML 안의 스크립트가 원본과 글자까지 같았습니다.
- [x] 확인 단계의 셸 명령을 `bash -n`으로 검사해 구문 오류가 없었습니다.
- [x] jar 이름(`sj-lab-admin.jar`), 차트 폴더, ArgoCD 정의 파일이 실제와 맞는 것을 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 서버 상태 | https://api.sj-lab.co.kr/admin/status |
