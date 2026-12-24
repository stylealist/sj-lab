# 단지 묻기 작은 언어 모델 추가 (Qwen3 1.7B · 메모리 3Gi)

- 날짜: 2026-12-24

## 1. 뭐 했는지

AI 단지 묻기에 작은 언어 모델을 붙였습니다. 먼저 모델 네 가지를 로컬에서 시험했고, 사용자가 NCP 서버 메모리를 늘린 뒤 Qwen3 1.7B 를 AI 서버 안에서 직접 돌리게 했습니다. 규칙이 먼저 읽고, 규칙이 알아듣지 못한 말만 언어 모델이 읽습니다. AI 서버 한 대의 메모리 한도도 768Mi 에서 3Gi 로 올렸습니다.

```
작은 언어 모델 방식을 시험해보고싶어
적용하려면 지금보다 메모리를 몇정도 더 올려야해?
메모리 상향했어
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `fast-api-ai` `service/complex_ask.py` · `Dockerfile` · `sj-lab-k8s-manifests` `fast-api-ai/values.yaml`
- `fast-api-ai` `service/llm_reader.py`(새 파일) · `scripts/fetch_llm.py`(새 파일) · `service/complex_ask.py` · `scripts/check_complex_ask.py` · `core/config.py` · `main.py` · `Dockerfile` · `README.md` · `CLAUDE.md`
- `sj-lab-estate-web` `src/components/ComplexAsk.js` · `CLAUDE.md`
- `sj-lab-admin` `AiIndexStatusService.java` · `AiIndexStatusServiceTest.java`
- `sj-lab-k8s-manifests` `fast-api-ai/values.yaml`
- `sj-lab` `docs/system-architecture.md` · `docs/dev-environment.md` · `docs/k8s-runbook.md` · `README.md` · `history/history_v4.202.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 사용자 추가 지적(같은 날): `이전하고 동일하게 나오는데 소규모 llm기능이 되는거아니야?` ("한강 주변 아파트" 화면)
- 연관 API: `GET /fast-api-ai/ask/{propertyType}` 응답에 `llm_used`, 조건마다 `by`(`llm`) · `GET /fast-api-ai/ask/status` 응답에 `llm`

## 3. 구현한 내용

- ✓ 처음 보는 질문 50개로 네 가지 모델을 견줬습니다. 규칙만 42개, Qwen2.5 1.5B 단독 25개, Qwen3 1.7B 단독 35개, Qwen3 4B 단독 35개, 규칙과 Qwen3 1.7B 를 섞으면 44개였습니다.
- ✓ Qwen3 1.7B(Apache-2.0, 약 1.8GB)를 llama.cpp 서버로 AI 서버 안에서 직접 돌립니다. 유료 API 는 쓰지 않습니다.
- ✓ 규칙이 알아듣지 못한 말만 언어 모델에게 넘기고, 언어 모델은 정해 둔 조건 이름 안에서만 고릅니다.
- ✓ 언어 모델이 읽은 조건은 화면에 "거래 많음 · AI" 처럼 표시합니다.
- ✓ 모델이 없거나 8초 안에 답하지 않으면 규칙 결과만 씁니다.
- ✓ 이미지를 만들 때 모델과 실행 파일을 판 · SHA-256 을 고정해 받습니다.
- ✓ AI 서버 메모리를 보장 2560Mi · 한도 3Gi 로 올렸습니다.
- ✓ 관리자 페이지 "AI 분석" 줄에 언어 모델 상태를 함께 적습니다.
- ✓ 배포 뒤 확인 명령을 런북 5-6-1 에 적었습니다.
- ✓ "한강 주변 아파트" 가 "전망 자료 없음" 으로만 끝나던 것을 고쳤습니다. "한강" 을 전망 낱말로만 잡아 남은 말이 없었고, 그래서 언어 모델에게도 넘어가지 않았습니다. 이제 "한강 주변 · 가까운" 은 하천으로 보고 공원 가까운 곳으로 찾고, "한강뷰 · 한강 보이는" 만 전망 자료 없음으로 둡니다.
- ✓ 화면 아래 안내 글에 낱말 규칙과 작은 언어 모델도 적었습니다.

## 4. 건드리지 않은 것

- 규칙이 이번 50개에서 틀린 6개는 고치지 않았습니다. 규칙과 모델을 견주는 기준으로 남겨 둡니다.
- 규칙이 조건을 하나도 못 찾은 질문을 통째로 언어 모델에게 넘기는 방법도 시험했지만 넣지 않았습니다. "바다 보이는 아파트" 를 공원 가까움으로, "치안 좋고 조용한 동네" 를 큰 평형 · 병원 가까움으로 지어냈습니다.
- CPU 보장량은 넣지 않았습니다. 언어 모델이 답하는 동안 CPU 를 많이 씁니다.
- 공개 API 에는 아직 열지 않았습니다.
- 아직 저장 · 올리기는 하지 않았습니다.

## 5. 예외 처리

- 앞 질문을 처리 중이면 2초만 기다리고, 넘으면 규칙 결과만 씁니다.
- 언어 모델이 조건을 지나치게 많이 고르면(5개 넘게) 그 답은 버립니다.
- 규칙이 이미 정한 조건은 언어 모델이 바꾸지 못합니다.
- 언어 모델 서버가 멈추면 10초 뒤부터 다시 띄웁니다.
- 서버를 띄울 때 안내문을 미리 한 번 읽혀 두어, 첫 질문이 20초 넘게 걸리지 않게 했습니다.

## 6. 확인한 것

- ✓ 기존 시험 질문 253개는 언어 모델을 켜도 모두 맞았습니다. 처음 보는 50개는 42개에서 44개가 됐습니다.
- ✓ CPU 2개 · 메모리 3GB 로 묶은 Linux 컨테이너에서 언어 모델이 13초 만에 떴고, 한 번 읽는 데 2.4 ~ 4.7초 걸렸습니다. 작업 메모리는 약 360MB, 모델 파일은 1.8GB 였습니다.
- ✓ 화면에서 "사람들이 많이 사고파는 아파트" 를 물어 "거래 많음 · AI" 와 결과가 보였고, 다섯 가지 폭에서 넘침 0 · 오류 0 이었습니다.
- ✓ 차트 검사(helm lint)와 관리자 페이지 시험 4개가 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(운영) | https://sj-lab.co.kr/estate/ |
| 임장 노트(로컬) | http://localhost:4200 |
