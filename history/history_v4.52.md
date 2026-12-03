# history v4.52 — 첫 화면 카드 자리 정리

- **날짜**: 2026-12-03
- **영향 저장소**: `sj-lab-hub`, `sj-lab`
- **이전 버전**: [history_v4.51.md](history_v4.51.md)

## 접속 URL

| 대상 | URL | 비고 |
|---|---|---|
| 공유 웹사이트(발행, 링크 공유 가능) | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 | 작업 로그 |
| 허브(운영) | https://sj-lab.co.kr/ | 첫 화면 |

## 실행한 프롬프트

```
1. api 게이트웨이 접속되서 나오도록 하고 시스템으로 내려줘
2. 개발 변경 로그 관리쪽에 어드민 다음으로 나오도록해줘
3. geoserver url은 https://geoserver.sj-lab.co.kr/geoserver 이고 시스템탭의 마지막으로 넣어줘
4. 포트폴리오에서 부동산 실거래가 먼저 나오도록 해줘
```

---

## 바뀐 자리

| 묶음 | 지금 순서 |
|---|---|
| 포트폴리오 | **부동산 실거래** → 시설물 관리 |
| API | OpenAPI |
| 관리 | 어드민(개발 예정) → **개발 변경 로그** |
| 시스템 | **게이트웨이 상태 띠** → GitHub · Jenkins · ArgoCD · 쿠버네티스 · Eureka · QFieldCloud → **GeoServer** |

- **게이트웨이 상태 띠를 시스템 묶음 안으로** 내렸습니다. 제목 바로 아래 있을 때는 서비스보다
  먼저 눈에 들어와 **처음 오는 사람이 가장 먼저 보는 것이 인프라 상태**가 됐습니다.
- **GeoServer 주소를 `/geoserver` 하위로** 고쳤습니다 — 루트가 아니라 그쪽이 관리 화면입니다.

## 접속 확인

게이트웨이 상태 띠가 **"정상 연결 186ms"** 로 뜨는 것까지 확인했습니다(폰에서도 동일,
단추는 아래 줄로 내려가 글이 넓게 읽힙니다).

**다만 평소 쓰시는 8100 은 아직 옛 빌드입니다.** 그 프로세스를 끄는 것은 막혀 있어
(사용자가 띄운 스택이라 당연합니다) **별도 포트에 새 빌드를 띄워 확인한 뒤 껐습니다.**
아래 명령으로 게이트웨이만 다시 띄우면 띠가 바로 "정상 연결" 이 됩니다.

```powershell
# 1) 지금 떠 있는 게이트웨이만 끈다
Stop-Process -Id (Get-NetTCPConnection -LocalPort 8100 -State Listen).OwningProcess -Force

# 2) 같은 자리에 다시 띄운다(빌드는 이미 되어 있다)
Start-Process "C:\Program Files\Java\jdk-17\bin\java.exe" `
  -ArgumentList "-jar","C:\developer\workspace\sj-lab-apigateway\target\sj-lab-apigateway.jar","--spring.profiles.active=local" `
  -WindowStyle Hidden

# 3) 30초쯤 뒤 확인 — 200 과 안내 문구가 나오면 된다
Invoke-WebRequest http://localhost:8100/check -UseBasicParsing | Select-Object -Expand Content
```

---

## 바뀐 파일

| 저장소 | 파일 | 내용 |
|---|---|---|
| `sj-lab-hub` | `src/App.js` | 네 묶음 카드 순서 · 띠를 시스템 안으로 · GeoServer 주소 |
| | `CLAUDE.md` | 자리 규칙과 이유 |
| `sj-lab` | `history/history_v4.52.md` 외 | 이 문서 · 공유 페이지 |

---

## 다음에 할 것

1. **게이트웨이 재기동**(위 명령) — 그래야 띠가 "정상 연결" 이 됩니다
2. **임장 보고서 한 장 내보내기** · **주소로 검색**