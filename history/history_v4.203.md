# 단지 묻기 삭제 (올리기 전)

- 날짜: 2026-12-24

## 1. 뭐 했는지

지도 "주변시설" 아래에 만들어 둔 "AI 단지 묻기" 기능을 뺐습니다. v4.198 부터 v4.202 까지 만든 것이고, 아직 저장 · 올리기 전이라 운영에는 한 번도 올라가지 않았습니다. 만든 코드는 버리지 않고 trash 에 보관했습니다. AI 서버 메모리 한도도 768Mi 로 되돌렸습니다.

```
단지묻기 기능이 필요하지않을거같아 삭제해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: 저장소 다섯 곳의 저장하지 않은 변경(`git status`) · `sj-lab` 문서의 단지 묻기 부분
- `fast-api-ai` 마지막 저장 상태로 되돌림(`.gitignore` · `CLAUDE.md` · `Dockerfile` · `README.md` · `core/config.py` · `main.py` · `requirements.txt`), 새 파일 `routes/ask/` · `scripts/` · `service/complex_ask.py` · `service/llm_reader.py` · `service/text_embedder.py` · `.dockerignore` 를 trash 로 옮김
- `sj-lab-estate-web` 마지막 저장 상태로 되돌림(`CLAUDE.md` · `src/App.js` · `src/api.js`), `src/components/ComplexAsk.js` 를 trash 로 옮김
- `sj-lab-admin` 마지막 저장 상태로 되돌림(`AiIndexStatusService.java` · `AiIndexStatusServiceTest.java`)
- `sj-lab-admin-web` 마지막 저장 상태로 되돌림(`src/components/BatchesPanel.js`)
- `sj-lab-k8s-manifests` 마지막 저장 상태로 되돌림(`fast-api-ai/values.yaml`, 메모리 요청 384Mi · 한도 768Mi)
- `sj-lab` `README.md` · `docs/system-architecture.md` · `docs/dev-environment.md` · `docs/feature-sync-checklist.md` · `docs/k8s-runbook.md` · `scripts/check-feature-sync.py` · `history/history_v4.203.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- trash 로 옮긴 파일: `trash/2026-12-24/` 아래 `fast-api-ai/` · `sj-lab-estate-web/` · `sj-lab-admin/` · `sj-lab-admin-web/` · `sj-lab-k8s-manifests/` · `docs/` · `scripts/` · `README.md`(고치기 전 판을 원래 경로 구조대로 보관)
- 연관 API: `GET /fast-api-ai/ask/status` · `GET /fast-api-ai/ask/{propertyType}` 삭제(운영에 올라간 적 없음)

## 3. 구현한 내용

- ✓ 지도 오른쪽 "AI 단지 묻기" 버튼과 창을 뺐습니다.
- ✓ AI 서버에서 단지 묻기 주소 두 개와 문장 임베딩 모델 · 작은 언어 모델을 뺐습니다.
- ✓ 이미지를 만들 때 모델을 받는 단계를 뺐습니다. 이미지가 약 1.9GB 가벼워집니다.
- ✓ AI 서버 메모리를 요청 384Mi · 한도 768Mi 로 되돌렸습니다.
- ✓ 관리자 페이지 "AI 분석" 의 단지 묻기 줄을 뺐습니다.
- ✓ 문서에서 단지 묻기 설명을 빼고, 만들었다가 뺐다는 사실과 코드 보관 위치를 한 줄로 남겼습니다.

## 4. 건드리지 않은 것

- 비슷한 단지 찾기는 그대로 둡니다.
- README 의 "오피스텔 · 빌라는 준비 중" 문구 정정은 단지 묻기와 상관없어 그대로 둡니다.
- v4.198 ~ v4.202 작업 로그는 지우지 않고 남겨 둡니다.
- 로컬에서 받은 모델 파일(약 2GB)은 git 에 들어가지 않도록 trash 가 아닌 작업용 임시 폴더로 옮겼습니다.

## 5. 예외 처리

- 없음

## 6. 확인한 것

- ✓ 저장소 다섯 곳의 저장하지 않은 변경이 모두 단지 묻기 것인지 하나씩 확인했고, 되돌린 뒤 변경이 0건입니다.
- ✓ 임장 노트 빌드와 관리자 페이지 시험 2개가 통과했습니다.
- ✓ 공개 API · 관리자 반영 검사와 레이어 동기화 검사가 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(로컬) | http://localhost:4200 |
