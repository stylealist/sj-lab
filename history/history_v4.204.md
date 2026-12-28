# 비교 창 한눈에 보기 문장 추가 (작은 언어 모델 · 메모리 3Gi)

- 날짜: 2026-12-28

## 1. 뭐 했는지

임장 노트의 나란히 비교 창 맨 위에 "한눈에 보기" 두세 문장을 붙였습니다. 추천 목록의 C7 입니다. 누가 가장 싼지, 내 평가는 어디가 높은지, 가격과 평가가 엇갈리는지 같은 사실은 코드가 숫자로 정합니다. 그 사실을 이은 문장이 늘 먼저 뜨고, AI 서버 안에서 돌리는 작은 언어 모델(Qwen3 1.7B)이 같은 사실을 읽기 쉬운 말로 다시 써서 검사를 통과하면 바꿔 끼웁니다. 관리자 페이지 수집 현황에 언어 모델 상태 줄을 더했고, AI 서버 메모리를 요청 2560Mi · 한도 3Gi 로 올렸습니다.

```
C7 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `trash/2026-12-24/fast-api-ai/`(뺐던 단지 묻기의 언어 모델 코드) · `sj-lab-estate-web/src/components/ComplexCompare.js` · `sj-lab-admin/.../AiIndexStatusService.java` · 각 저장소 `CLAUDE.md`
- `fast-api-ai` `core/config.py` · `main.py` · `Dockerfile` · `.gitignore` · `README.md` · `CLAUDE.md`, 새 파일 `core/auth.py` · `routes/compare/__init__.py` · `routes/compare/compare_summary.py` · `service/compare_summary.py` · `service/llm_writer.py` · `scripts/fetch_llm.py` · `scripts/check_compare_summary.py` · `.dockerignore`
- `sj-lab-estate-web` `src/api.js` · `src/components/ComplexCompare.js` · `webpack.config.js` · `CLAUDE.md`
- `sj-lab-admin` `src/main/java/com/sjlab/admin/service/AiIndexStatusService.java` · `src/test/java/com/sjlab/admin/service/AiIndexStatusServiceTest.java` · `CLAUDE.md`
- `sj-lab-admin-web` `src/components/BatchesPanel.js` · `CLAUDE.md`
- `sj-lab-k8s-manifests` `fast-api-ai/values.yaml`
- `sj-lab` `README.md` · `docs/system-architecture.md` · `docs/dev-environment.md` · `docs/feature-sync-checklist.md` · `docs/k8s-runbook.md` · `scripts/check-feature-sync.py` · `history/history_v4.204.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /fast-api-ai/compare/status`(새로) · `POST /fast-api-ai/compare/summary`(새로, 로그인 필요)

## 3. 구현한 내용

- ✓ 비교 창 표 위에 "한눈에 보기" 상자를 두었습니다. 표에서 뽑은 문장이 곧바로(0초) 뜨고, 모델 문장이 오면 "AI가 다듬은 문장" 으로 바꿔 끼웁니다. "근거 N개" 를 누르면 서버가 뽑은 사실이 펼쳐집니다.
- ✓ 사실은 코드가 정합니다. 가격(대표 평형이 다르면 평당 가격) · 내 평가 · 가격과 평가가 엇갈림 · 항목별로 가장 높게 매긴 곳 · 준공 차이 · 호가와 실거래 차이 · 거래 수를 숫자로 견줍니다. 가격을 예측하지 않습니다.
- ✓ 모델 답은 검사를 통과해야만 씁니다. 사실에 없는 숫자, 금지어(오를 · 전망 · 추천 · 투자 등), "평당" 을 빠뜨린 답, 항목이나 숫자를 다른 단지에 옮긴 답, 사실에 없는 "가장 높다" 를 붙인 답은 버리고 표 문장을 냅니다.
- ✓ 단지 이름 뒤 조사를 받침에 맞춥니다. 숫자로 끝나는 이름(신반포16 → 신반포16이)과 괄호로 끝나는 이름도 맞습니다.
- ✓ 화면은 단지 이름 · 평형 · 평균 매매가 · 준공 · 거래 수 · 내 점수 · 호가 차이(%)만 보냅니다. 메모 · 한 줄평 · 중개사 칸은 보내지 않습니다.
- ✓ 요약 주소는 로그인한 사람만 부를 수 있고, 한 사람이 10분에 모델 문장 30번 · 표 문장 120번까지입니다.
- ✓ 언어 모델은 AI 서버가 llama.cpp `llama-server` 를 같은 서버 안(127.0.0.1)에 띄워 돌립니다. 한 번 시험으로 데운 뒤에야 준비 상태가 됩니다. 이미지를 만들 때 모델과 서버 파일을 판과 해시를 맞춰 받습니다.
- ✓ 관리자 페이지 수집 현황 "AI 분석" 에 "비교 요약 · 언어 모델" 줄을 더했습니다. 오늘 만든 요약 수, 모델 상태, 오늘 물은 수 · 쓴 수 · 검사에 걸려 버린 수가 보이고, 모델이 멈추면 오류로 보입니다.
- ✓ AI 서버 메모리를 요청 384Mi · 한도 768Mi 에서 2560Mi · 3Gi 로 올렸습니다. 운영 확인 명령은 `docs/k8s-runbook.md` 5-8 에 적었습니다.
- ✓ 로컬 화면 서버가 AI 서버로 넘기는 요청에서 `Origin` 헤더를 뗍니다. 로컬에서 POST 가 게이트웨이에 403 으로 막히던 문제입니다.

## 4. 건드리지 않은 것

- 비교 창의 표와 "보고서로 뽑기" 는 그대로 둡니다.
- 공개 API 에는 열지 않았습니다. 로그인한 사람의 임장 점수를 받고 한 번에 10초 넘게 CPU 를 씁니다. 까닭은 `docs/feature-sync-checklist.md` 에 적었습니다.
- 단지 묻기는 되살리지 않았습니다. 모델에게 단지를 고르는 일은 맡기지 않고 다시 쓰는 일만 맡깁니다.
- 비슷한 단지 찾기는 그대로 둡니다.
- 로컬에서 받은 모델 파일(1.8GB)과 윈도 판 `llama-server` 는 git 에 넣지 않고 작업용 임시 폴더에 둡니다.

## 5. 예외 처리

- 언어 모델이 없거나 뜨는 중이거나 멈추면 표에서 뽑은 문장만 나갑니다. 화면은 그대로 동작합니다.
- 모델 답이 검사에 걸리면 버리고 표 문장을 냅니다. 응답의 `llm_reason` 에 까닭이 남습니다.
- 모델이 다른 요청을 처리하는 중이면 5초까지 기다리고, 그래도 차례가 안 오면 건너뜁니다.
- 견줄 사실이 하나도 없으면(값이 모두 비면) 상자를 숨깁니다. 요약 요청이 실패해도 상자만 숨깁니다.
- 로그인 서버에 닿지 못하면 503 `AUTH_UNAVAILABLE`, 출입증이 없으면 401 입니다.
- 관리자 서버가 AI 서버에 닿지 못하거나 옛 판이면 그 줄에 까닭을 적습니다.

## 6. 확인한 것

- ✓ 검사 묶음 30개가 모두 맞았습니다(`scripts/check_compare_summary.py`). 실제로 모델이 낸 틀린 답 세 가지를 거절 예로 넣었습니다.
- ✓ 로컬에서 모델을 띄워 네 묶음을 시험했습니다. 준비까지 47초, 한 번에 15 ~ 24초였고, 세 묶음은 검사를 통과했습니다. 평형이 다른 세 단지 묶음은 "평당" 을 빠뜨려 표 문장으로 돌아갔습니다.
- ✓ 게이트웨이를 거쳐 체험 계정으로 불렀을 때 표 문장 200(0초) · 모델 문장 200 · 출입증 없이 401 이었습니다.
- ✓ 처음 시험에서 학군 점수가 높은 단지를 바꿔 적은 답이 통과해, 숫자와 항목의 주인을 보는 검사를 더한 뒤 같은 답이 걸러지는 것을 확인했습니다. 한 곳만 매긴 평가를 "가장 높다" 로 옮긴 답도 같은 방법으로 걸러집니다.
- ✓ 비교 창을 360 · 390 · 430 · 768 · 1500 폭에서 열었습니다. 가로 넘침 0, 콘솔 오류 0 입니다.
- ✓ 관리자 서버 시험이 모두 통과했고(새 시험 1개 포함), 관리자 화면 · 임장 노트 빌드가 됐습니다.
- ✓ `helm lint` · `helm template` 으로 메모리 2560Mi · 3Gi 가 들어간 것을 확인했습니다.
- ✓ 공개 API · 관리자 반영 검사와 레이어 동기화 검사가 통과했습니다.
- 관리자 수집 현황의 새 줄은 시험 코드로만 확인했습니다. 로컬 관리자 서버를 새 코드로 다시 띄워 보지는 않았습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(로컬) | http://localhost:4200 |
| 비교 요약 상태(로컬) | http://localhost:8100/fast-api-ai/compare/status |
