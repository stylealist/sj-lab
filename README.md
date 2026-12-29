# 🧪 SJ-LAB: Kubernetes & MSA 기반 멀티 서비스 클라우드 웹 플랫폼 (Cloud Native Multi-Service Lab)

> **SJ-LAB**은 Naver Cloud VPC 위에 직접 구축한 Kubernetes 클러스터와 MSA(Spring Cloud Gateway, Netflix Eureka) 아키텍처를 기반으로, **공간정보(GIS), 3D 가시화, AI/빅데이터 예측 모델, OpenAPI 등 다양한 도메인의 웹 서비스와 실험적 기술 프로젝트를 유연하게 탑재하고 확장하는 종합 클라우드 웹 플랫폼**입니다.
>
> 현재 플랫폼의 첫 번째 플래그십 프로젝트로 **[시설물 관리 2D GIS 서비스]**(모바일 현장조사 → 30초 증분 동기화 → PostGIS → 공간 API → 내업 관리 지도 SPA)가 완벽히 구축되어 실서비스 운영 중이며, 중앙 랜딩 허브([`sj-lab-hub`](https://sj-lab.co.kr))를 중심으로 3D 시뮬레이션, AI 실험실(LAB) 등의 다양한 서비스 모듈이 지속적으로 확장·통합되는 구조를 갖추고 있습니다.

---

## 🌐 1. 서비스 접속 및 실서비스 체험 안내 (Live Demo)

플랫폼의 모든 웹 서비스, API 게이트웨이 및 클라우드 DevOps 도구는 서브도메인 기반 HTTPS 환경으로 구성되어 실서비스 운영 중입니다.

| 구분 | 서비스 명칭 | 접속 URL | 주요 역할 및 확인 포인트 |
|---|---|---|---|
| **플랫폼 대문** | **통합 랜딩 허브 (sj-lab-hub)** | [https://sj-lab.co.kr](https://sj-lab.co.kr) | 플랫폼 전체 런치패드, 기능별 서비스 카드 및 첫 진입 SSO 게이트웨이 |
| **GIS 서비스** | **시설물 관리 지도 (sj-lab-mapservice)** | [https://sj-lab.co.kr/map/](https://sj-lab.co.kr/map/) | [플래그십] 2,500건 시설물 공간 시각화, 내업(사무실 조치) 관리, 실시간 CCTV 재생 |
| **부동산 분석** | **임장 노트 (sj-lab-estate-web)** | [https://sj-lab.co.kr/estate/](https://sj-lab.co.kr/estate/) | [플래그십] 가 본 집을 기록하고 비교하는 곳 — 임장 체크리스트(점수·사진·동영상)·나란히 비교·보고서 한 장·임장 계획과 같은 날 동선·길찾기(내 위치·역·주소·지도 오른쪽 클릭으로 출발·도착, 걷기·차는 TMAP · 자전거는 OpenStreetMap 자전거 길, 걸리는 길을 단계별로 보는 자세히 보기 창, 대중교통은 전국을 카카오 대중교통 경로로 받아 실제 길·요금과 함께 그리고(안 되면 수도권은 서울시 환승경로로), 먼 거리는 국토교통부 시각표로 KTX·SRT·고속버스를 이어 카카오맵·네이버지도로도 넘겨 줌), 판단 재료로 국토교통부 실거래 2,100만 건과 주변 환경(학교·공원 등 11종), 비슷한 단지, 나란히 비교 위의 한눈에 보기 문장(이 서버 안의 작은 언어 모델이 다듬고, 숫자 · 단지가 표와 어긋나면 표에서 뽑은 문장을 냄), 목표가·임장 날 카카오톡 알림 |
| **OpenAPI** | **API 활용 페이지 (sj-lab-openapi-web)** | [https://sj-lab.co.kr/openapi/](https://sj-lab.co.kr/openapi/) | 공개 API 목록(카탈로그) 조회, 내 API 키 확인, 브라우저에서 바로 실행해 보기 및 샘플 코드 복사 |
| **관리** | **관리자 페이지 (sj-lab-admin-web)** | [https://sj-lab.co.kr/admin/](https://sj-lab.co.kr/admin/) | 운영자 전용 조회 콘솔 — 외부 연동(TMAP · 카카오 · 공공데이터포털 · QFieldCloud 호출 · 실패 · 하루 한도), 서비스 상태(Eureka 응답 시간과 쿠버네티스 판 · 가동 시간 · 재시작 · 메모리를 서비스마다 한 카드로, 아래에 운영 사이트 다섯 곳의 화면 · 배포 시각 · 인증서), 회원 현황, OpenAPI 키·일별 호출량 추세, 공공데이터 수집 현황(표별 적재 + 실거래 수집 달력), 시설물 보수 처리 현황(현장조사 보수 요청의 내업 상태 · 지역 · 월별), DB 상태판(크기 · 연결 수 · 지금 도는 쿼리 · 캐시 적중률), 수집 표의 줄 조회(데이터 관리, 실거래는 최근 거래월부터 바로 보이고 쪽 번호로 이동, 고치거나 지우지 않음), 사이트 접속 현황(접속 · 하루 방문자 · 사이트별 · 누가 들어왔나, 아이디 · IP 는 관리자만 봄), 다섯 사이트에 띄우는 공지 올리기 · 내리기, OpenAPI 계정별 하루 한도 · 호출 정지 (QFieldCloud 조직 admin 은 전체 값, 그 밖의 로그인 계정은 개인정보를 가린 둘러보기 모드 — 체험용 계정으로 볼 수 있음) |
| **인증** | **중앙 인증 서버 (sj-lab-authserver)** | [https://api.sj-lab.co.kr/auth/login.html](https://api.sj-lab.co.kr/auth/login.html) | 플랫폼 통합 SSO, QFieldCloud 위임 로그인, 로그인 화면에서 QFieldCloud 회원가입, 데모 계정 지원 |
| **API** | **API 게이트웨이 (연결 테스트)** | [https://api.sj-lab.co.kr/map/check](https://api.sj-lab.co.kr/map/check) | **클릭 시 API 연결 성공 메시지 반환 (`HTTP 200`)**<br>※ 기본 루트(`/`)는 라우트가 없어 404가 발생하므로 테스트 URL로 연결 검증 |
| **DevOps** | **Jenkins (CI 파이프라인)** | [https://jenkins.sj-lab.co.kr](https://jenkins.sj-lab.co.kr) | 소스코드 감지, 컨테이너 빌드 및 NCP Registry 푸시 자동화 파이프라인 |
| **DevOps** | **Kubernetes Dashboard** | [https://dashboard.sj-lab.co.kr](https://dashboard.sj-lab.co.kr) | 클러스터 노드, 파드(Pod), 서비스 등 K8s 워크로드 리소스 시각화 모니터링 |
| **DevOps** | **ArgoCD (GitOps 배포)** | [https://argo.sj-lab.co.kr](https://argo.sj-lab.co.kr) | Helm 차트 Git 저장소 기반 클러스터 선언적 자동 배포 및 동기화 UI |
| **인프라** | **Eureka 서비스 레지스트리** | [https://eureka.sj-lab.co.kr](https://eureka.sj-lab.co.kr) | Spring Cloud 마이크로서비스 인스턴스 등록 및 헬스 상태 실시간 조회 |
| **모바일** | **QFieldCloud 관리** | [https://qfield.sj-lab.co.kr](https://qfield.sj-lab.co.kr) | 현장조사 모바일 앱 프로젝트 관리, 델타 변경 이력 및 원격 동기화 서버 |
| **기록** | **개발 변경 로그 (v1.0 ~ 현재)** | [https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9](https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9) | 하네스(Harness) 엔지니어링으로 개발하며 버전마다 남긴 작업 기록 — 무엇을 왜 바꿨는지, 어떻게 검증했는지 |

> ### 💡 [체험 방법] 1초 만에 바로 확인하기
> 1. [https://sj-lab.co.kr](https://sj-lab.co.kr) 또는 [https://sj-lab.co.kr/map/](https://sj-lab.co.kr/map/)에 접속합니다.
> 2. 로그인 화면이 나타나면 폼 하단의 **`[체험용 계정으로 로그인]` 버튼**을 클릭합니다.
> 3. 별도의 회원가입이나 계정 입력 없이 **자동으로 데모 토큰이 발급되어 즉시 대시보드 및 지도 화면으로 입장**합니다.
> 4. 백엔드 API 게이트웨이 연결 상태는 **[https://api.sj-lab.co.kr/map/check](https://api.sj-lab.co.kr/map/check)** 링크를 클릭하여 `HTTP 200` 정상 응답(`"[SJ-LAB] API 게이트웨이 및 지도/시설물 백엔드 서비스(mapservice-rest)가 정상적으로 연결되어 원활히 운영 중입니다."`)을 즉시 확인하실 수 있습니다.

---

## 🧭 2. 플랫폼 서비스 맵 & 확장 아키텍처

SJ-LAB은 단일 목적의 서비스가 아닌, **중앙 허브([`sj-lab-hub`](https://sj-lab.co.kr))를 중심으로 여러 도메인의 마이크로서비스가 독립적으로 탑재되는 확장형 웹 플랫폼**입니다.

```
                    ┌─────────────────────────────────┐
                    │      SJ-LAB 통합 랜딩 허브      │
                    │      (https://sj-lab.co.kr)     │
                    └────────────────┬────────────────┘
                                     │
         ┌───────────────────────────┼───────────────────────────┐
         │                           │                           │
         ▼                           ▼                           ▼
┌──────────────────┐       ┌──────────────────┐       ┌──────────────────┐
│  시설물 관리 2D   │       │  3D 공간 시뮬레이션 │       │  AI / 데이터 실험실 │
│  (GIS 플랫폼)    │       │  (Digital Twin)  │       │  (Predictive Lab)│
├──────────────────┤       ├──────────────────┤       ├──────────────────┤
│ • [운영 중]       │       │ • [확장 예정]     │       │ • [확장 예정]     │
│ • 현장조사 모바일 │       │ • Three.js 렌더링 │       │ • 시계열 예측    │
│ • OpenLayers SPA │       │ • Cesium 지형분석 │       │ • 음성 STT 요약  │
│ • 내업 조치 관리 │       │ • 3D BIM/건물모델│       │ • RAG 기반 지식검색│
└──────────────────┘       └──────────────────┘       └──────────────────┘
```

### 2-1. `sj-lab-hub` — 플랫폼 통합 랜딩 허브
> **URL**: [https://sj-lab.co.kr](https://sj-lab.co.kr) (React 18 · Webpack 5)

플랫폼의 단일 대문(Landing Page)이자 모든 분산 서비스로 이어지는 중앙 게이트웨이입니다.
- **성격별 4그룹 런치패드**: 카드를 **포트폴리오**(임장 노트 · 시설물 관리) / **API**(OpenAPI) / **관리**(관리자 페이지 · 개발 변경 로그) / **시스템**(GitHub · Jenkins · ArgoCD · Kubernetes Dashboard · QFieldCloud · GeoServer · Eureka · API 게이트웨이)으로 나눠 제공합니다. 종전에는 한 격자에 섞여 있어 "눌러 보는 서비스"와 "운영하다 들어가는 도구"가 같은 무게로 보였습니다. 시스템 그룹은 작은 카드 + 새 탭으로 엽니다.
- **선제적 SSO 인증 게이트 (Zero-FOUC)**: React 컴포넌트가 파싱되기 전 `<head>` 단계에서 인라인 스크립트로 토큰 유효성을 판별하여, 미인증 사용자에게 미완성 화면이 일절 노출되지 않고 즉각 로그인으로 전환됩니다.
- **동적 환경 분기 라우팅**: 클라이언트의 접속 주소를 감지하여 로컬(포트 3000 -> 지도 4000 · 부동산 4200 · OpenAPI 4100 · 관리자 4300)과 운영(서브패스 `/` -> `/map/`, `/openapi/`, `/estate/`, `/admin/`) 간의 이동 경로를 자동 보정합니다.

### 2-2. `sj-lab-mapservice` — [플래그십] 시설물 관리 2D 지도 웹 서비스
> **URL**: [https://sj-lab.co.kr/map/](https://sj-lab.co.kr/map/) (Vanilla JS ES Modules · OpenLayers 7 SPA)

모바일 현장조사 데이터와 전국 공공 지리정보를 결합하여 웹 지도에서 통합 모니터링하고, 사무실 조치(내업)를 등록·관리하는 SJ-LAB의 첫 번째 핵심 구현 시스템입니다.
- **공간정보 다차원 연쇄 필터링**:
  - 시·도 → 시·군·구 → 읍·면·동 3단계 행정구역 연쇄 필터 및 경계 영역(BBOX) 자동 카메라 이동.
  - 시설물 상태(전체 / 보수 필요 / 보수 불필요) 및 내업 상태(처리 대기, 미완료, 접수, 처리중, 완료, 보류) 다중 조건 필터링.
- **클러스터링 & 스파이더링(Spidering)**:
  - 축척에 따른 지점 집약 및 수량 배지 표출.
  - 고배율(Zoom 18 이상) 확대 시 동일/초근접 건물에 묶여 있는 핀들을 원형으로 자동 펼쳐(Spidering) 개별 핀 선택성을 완벽히 보장.
  - 필터 통과 피처만 클러스터 계산에 참여시켜 **화면 배지 숫자와 좌측 목록 건수가 100% 일치**.
- **시설물 상세 팝업 & 현장 멀티미디어 재생**:
  - 현장 조사자가 녹음한 **음성 메모 오디오 플레이어**, **현장 점검 사진**, **점검 동영상**을 백엔드 중계를 통해 브라우저에서 즉시 스트리밍.
- **사무실 내업(Office Work) 처리 & 보고서 출력**:
  - 보수 대상 시설물에 대한 접수·처리중·완료 상태 변경, 일정 및 비용 입력.
  - 조치 전/후 증빙 사진 업로드 (브라우저 Canvas 기반 자동 리사이징 및 압축 전송).
  - 조치 이력을 공공 서식 규격의 **PDF 조치 보고서**로 원클릭 생성 및 다운로드.
- **전국 공공 지리정보 레이어 오버레이**:
  - 전국 고속도로/국도 **실시간 CCTV 영상 스트리밍(Hls.js)**.
  - 버스정류장, 병원, 약국, 편의점, 관공서 공간 레이어 On/Off.
  - BBOX 격자 표본화(Grid Sampling)를 통해 대용량 데이터 로딩 시 렉 없는 쾌적한 렌더링 유지.

---

## 🔄 3. [플래그십 서비스 파이프라인] 엔드투엔드 데이터 흐름 프로세스

SJ-LAB 플랫폼에 구축된 **시설물 점검 및 관리 서비스**의 현장(모바일) → 동기화(ETL) → 백엔드(MSA) → 웹 화면(SPA)으로 이어지는 데이터 라이프사이클입니다.

### 3-1. 전체 아키텍처 흐름도 (End-to-End Pipeline)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 1. 현장 모바일 수집 및 실시간 증분 ETL                                      │
│                                                                             │
│ [현장 점검자]                                                               │
│       │                                                                     │
│       ▼ infra-manage-app (C++/QML 모바일 현장조사 앱)                       │
│  점검 속성 입력 (시설상태, 보수필요여부, 사진 5장, 음성메모, 동영상)        │
│       │                                                                     │
│       ▼ OGC GeoPackage 패키징 업로드                                        │
│ [QFieldCloud] (qfield.sj-lab.co.kr)                                         │
│       │                                                                     │
│       ▼ 30초 주기 변경 감지 (delta_apply 타임스탬프 대조)                   │
│ [sj-qfieldsync] (Python 동기화 워커)                                        │
│  - ALTER TABLE 스키마 진화 자동 반영                                        │
│  - 영구 불변 식별자(FACIL_T{idx}_{id}) 및 삭제 아카이브 관리                │
│  - 부분 유니크 인덱스(use_yn='y') 기반 멱등 UPSERT                          │
│  - 음성 메모 STT(Speech-to-Text) 텍스트 전사                                │
│       │                                                                     │
│       ▼ 동적 통합 뷰 생성 (CREATE OR REPLACE VIEW)                          │
│ [PostgreSQL 17 / PostGIS 3.4] (qfield.facility_total_view)                  │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
┌──────────────────────────────────────┴──────────────────────────────────────┐
│ 2. 공공 지리정보 배치 파이프라인                                            │
│                                                                             │
│ [공공데이터포털 / ITS / 생활안전지도 API]                                   │
│       │ 정기 크론 수집 (CCTV, 버스정류장, 병원, 약국, 편의점, 관공서)       │
│       ▼                                                                     │
│ [sj-lab-scheduler] (Spring Boot 데이터 배치)                                │
│  - EPSG:3857 웹 메르카토르 좌표 투영                                        │
│  - 대용량 청크(500~5000건) 분할 및 DataTypeUtil 정규화                      │
│       │                                                                     │
│       ▼ CREATE OR REPLACE VIEW map.v_*_geojson                              │
│ [PostgreSQL 17 / PostGIS 3.4] (지도 서빙용 공간 뷰)                         │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
┌──────────────────────────────────────┴──────────────────────────────────────┐
│ 3. 분산 마이크로서비스 백엔드 및 통합 인증                                  │
│                                                                             │
│ [sj-lab-discoveryServer] (:8761) ── 서비스 레지스트리 (Netflix Eureka)      │
│       ▲                    ▲                     ▲                          │
│       │ 인스턴스 동적 등록 │ 인스턴스 동적 등록  │ 인스턴스 동적 등록       │
│ [mapservice-rest]    [sj-lab-authserver]   [fast-api-ai]                    │
│ (지도/시설물 API)    (통합 인증/SSO)       (AI/RAG 서비스)                  │
│  - PostGIS GeoJSON    - QFieldCloud 위임    - Eureka 연동 Python            │
│    Zero-Serialization   인증 (회원DB 無)    - 음성 STT 분석 및              │
│  - BBOX 격자 표본화   - sj-lab 전용 JWT 발급  유사 사례 추천                │
│  - 내업/사진 트랜잭션 - 세션쿠키+해시 SSO                                   │
│  - 원격 미디어 중계   - 서버 격리 데모인증                                  │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
┌──────────────────────────────────────┴──────────────────────────────────────┐
│ 4. 단일 진입점 API 게이트웨이 및 프론트엔드 포털                            │
│                                                                             │
│ [sj-lab-apigateway] (:8100 / api.sj-lab.co.kr)                             │
│  ├── /map/**         ──> lb://MAPSERVICE-REST                               │
│  ├── /auth/**        ──> lb://SJ-LAB-AUTHSERVER                             │
│  ├── /scheduler/**   ──> lb://SJ-LAB-SCHEDULER                              │
│  └── /fast-api-ai/** ──> lb://FAST-API-AI                                   │
│       ▲                                                                     │
│       │ HTTPS REST 통신 (중앙 집중식 CORS 및 DedupeResponseHeader)          │
│       │                                                                     │
│ [사용자 브라우저]                                                           │
│  ├── sj-lab.co.kr       ──> [sj-lab-hub] (React 런치패드, SSO 게이트)       │
│  └── sj-lab.co.kr/map/  ──> [sj-lab-mapservice] (OpenLayers GIS SPA)        │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
┌──────────────────────────────────────┴──────────────────────────────────────┐
│ 5. CI/CD 및 GitOps 클라우드 배포 인프라                                     │
│                                                                             │
│ 개발자 Push ──> [Jenkins CI] ──> NCP Container Registry (Docker Image Push) │
│                      │                                                      │
│                      ▼ values.yaml 의 image.tag 자동 수정 및 커밋           │
│                 [sj-lab-k8s-manifests] (GitOps Helm 저장소)                 │
│                      │                                                      │
│                      ▼ Auto-Sync 감지 (Self-Heal, Prune)                    │
│                 [ArgoCD] ──> [Kubernetes Cluster] (무중단 롤링 업데이트)    │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 3-2. 5단계 상세 업무 시나리오

1. **1단계: 현장 모바일 점검 (`infra-manage-app`)**
   - 조사자가 현장에서 모바일 앱을 실행하여 GNSS 좌표 기반으로 시설물을 터치합니다.
   - 시설명, 관리상태, 보수필요여부('Y'/'N')를 입력하고 현장 사진 최대 5장, 음성 메모, 동영상을 첨부하여 로컬 GeoPackage에 저장합니다.
   - 통신 연결 시 QFieldCloud로 자동 업로드됩니다.
2. **2단계: 30초 주기 실시간 동기화 (`sj-qfieldsync`)**
   - 백그라운드 워커가 QFieldCloud 메타 DB의 `delta_apply` 이력을 30초마다 확인하여 변경된 프로젝트만 선별 다운로드합니다.
   - 신규 속성이 발견되면 `ALTER TABLE ADD COLUMN`으로 물리 테이블을 즉시 확장하고, `use_yn='y'` 부분 유니크 인덱스를 통해 멱등하게 적재합니다.
   - 음성 메모는 STT 엔진을 거쳐 텍스트로 자동 전사되며, 전체 테이블의 컬럼 합집합으로 `qfield.facility_total_view`가 자동 갱신됩니다.
3. **3단계: 공간 데이터 가공 및 공공데이터 결합 (`mapservice-rest`, `sj-lab-scheduler`)**
   - 스케줄러가 수집한 CCTV, 버스정류장, 병원 등의 공공데이터와 현장 시설물 데이터를 PostGIS 공간 데이터베이스로 통합합니다.
   - 백엔드는 클라이언트의 DTO 변환 병목을 없애기 위해 PostGIS SQL 내부에서 `json_build_object`와 `ST_AsGeoJSON`을 통해 완성된 GeoJSON 텍스트를 직접 스트리밍합니다.
4. **4단계: 단일 게이트웨이 경유 및 웹 지도 표출 (`sj-lab-mapservice`, `sj-lab-apigateway`)**
   - 사용자가 웹 브라우저로 접속하면 게이트웨이를 경유하여 뷰포트 영역(BBOX) 기반 시설물 데이터를 호출합니다.
   - 수십만 건의 대용량 레이어는 가상 격자 표본화(Grid Sampling)로 화면에 균등 분산 반환되고, 프론트엔드는 OpenLayers 클러스터링과 Zoom 18 Spidering을 통해 겹치는 핀들을 쾌적하게 렌더링합니다.
5. **5단계: 사무실 조치(내업) 등록 및 증빙 피드백**
   - 보수가 필요한 시설물을 클릭하여 현장 사진 및 음성/동영상을 재생 검토합니다.
   - 내업 관리 탭에서 처리 상태(접수 → 처리중 → 완료)와 조치 내용을 입력하고, 브라우저에서 자동 압축된 조치 전/후 증빙 사진을 업로드합니다.
   - 최종 조치 내역은 규격화된 PDF 조치 보고서로 출력되어 인쇄 및 전자 문서로 보관됩니다.

---

## 📦 4. 플랫폼 서브 프로젝트 구성 및 역할 총괄 표

플랫폼 공통 인프라 모듈과 현재 서비스 중인 도메인 모듈들의 매핑입니다:

| 분류 | 저장소 | 주요 기술 | 핵심 역할 및 책임 | 서비스 경로 / 노출 포트 |
|---|---|---|---|---|
| **플랫폼 대문** | [sj-lab-hub](https://github.com/stylealist/sj-lab-hub) | React 18, Webpack 5, Babel | 플랫폼 단일 대문(Landing), 서비스 런치패드, React 구동 전 SSO 인증 게이트웨이 | `sj-lab.co.kr`<br>(로컬 3000) |
| **GIS 프론트** | [sj-lab-mapservice](https://github.com/stylealist/sj-lab-mapservice) | Vanilla JS (ES Modules), OpenLayers 7, Hls.js | [시설물] 무빌드 정적 SPA, 2,500건 시설물 공간 시각화, 클러스터링/스파이더링, 내업 관리 UI | `sj-lab.co.kr/map/`<br>(로컬 4000) |
| **GIS 백엔드** | [mapservice-rest](https://github.com/stylealist/mapservice-rest) | Java 17, Spring Boot 3.3.2, PostGIS, MyBatis | [시설물] 공간정보 GeoJSON API, BBOX 격자 표본화, 내업 기록/사진 관리 | `api.sj-lab.co.kr/map/**`<br>(로컬 랜덤) |
| **게이트웨이** | [sj-lab-apigateway](https://github.com/stylealist/sj-lab-apigateway) | Spring Cloud Gateway, WebFlux, Netty | 마이크로서비스 단일 진입점, Eureka 기반 클라이언트 로드밸런싱, 중앙 집중식 CORS 제어 | `api.sj-lab.co.kr`<br>(로컬 8100) |
| **디스커버리** | [sj-lab-discoveryServer](https://github.com/stylealist/sj-lab-discoveryServer) | Spring Cloud Netflix Eureka Server | 서비스 동적 등록/위치 추적, 헬스체크 및 라이프사이클 관리 | `eureka.sj-lab.co.kr`<br>(로컬 8761) |
| **인증 서버** | [sj-lab-authserver](https://github.com/stylealist/sj-lab-authserver) | Spring Security 6, JJWT (HS256) | 플랫폼 통합 SSO, QFieldCloud 위임 인증, sj-lab 전용 JWT 발급, 무DB 세션-토큰 | `api.sj-lab.co.kr/auth/**`<br>(로컬 랜덤) |
| **데이터 배치** | [sj-lab-scheduler](https://github.com/stylealist/sj-lab-scheduler) | Spring Boot, PostGIS, `@Scheduled` | [시설물] 공공 API 정기 수집, 공간 투영(3857) 및 GeoJSON 뷰 생성. [부동산] 실거래 · 단지 좌표, 공동주택 단지 기본 정보(K-apt, 2026-12-28 표 생성 · 첫 수집 대기) 수집과 실거래 단지 맞추기 | `api.sj-lab.co.kr/scheduler/**`<br>(로컬 랜덤) |
| **공개 API** | [sj-lab-openapi](https://github.com/stylealist/sj-lab-openapi) | Spring Boot 3.3.2, RestTemplate | 카탈로그(JSON) 기반 공개 API 게이트, API 키 발급·일일 사용량 제한, mapservice-rest·sj-lab-estate 중계 | `api.sj-lab.co.kr/open-api/**`<br>(로컬 8110) |
| **활용 페이지** | [sj-lab-openapi-web](https://github.com/stylealist/sj-lab-openapi-web) | React 18, Webpack 5 | 카탈로그 응답으로 화면을 그리는 API 활용 페이지(실행해 보기 · 샘플 코드) | `sj-lab.co.kr/openapi/`<br>(로컬 4100) |
| **부동산 백엔드** | [sj-lab-estate](https://github.com/stylealist/sj-lab-estate) | Java 17, Spring Boot 3.3.2, MyBatis | [부동산] 실거래 2,100만 건 조회 API — 지도 경계·단지 핀 GeoJSON, 평형별 추세, 단지 정보(세대수·주차·난방, K-apt 수집 뒤), 회원(관심 단지·목표가·메모·임장) 기록, 카카오톡 알림 배치, 임장 동선 TMAP 길찾기 · 카카오 대중교통(전국) · 서울 환승경로 · 기차·고속버스 시각표(TAGO) 중계 | `api.sj-lab.co.kr/estate/**`<br>(로컬 8120) |
| **임장 노트 프론트** | [sj-lab-estate-web](https://github.com/stylealist/sj-lab-estate-web) | React 18, Webpack 5, OpenLayers | [부동산] 임장 기록 화면 — 임장 체크리스트·나란히 비교·보고서·임장 계획, 지도에 아파트 핀·단지 상세, 내 단지(관심·메모·목표가), 주변시설·CCTV 레이어, 아파트·오피스텔·빌라 탭 | `sj-lab.co.kr/estate/`<br>(로컬 4200) |
| **관리자 백엔드** | [sj-lab-admin](https://github.com/stylealist/sj-lab-admin) | Java 17, Spring Boot 3.3.2, MyBatis | [관리] 운영자 전용 조회 API — Eureka 서비스 상태판, 회원 현황(`member`), OpenAPI 사용량(`api`), 배치 적재 현황(`estate`·`map`·`qfield`), 배포 · 가동 현황(쿠버네티스 읽기 전용: 서비스별 판 · 가동 시간 · 재시작 · 메모리), 운영 사이트 점검, 시설물 보수 처리 현황, 실거래 수집 달력, DB 상태판(통계 뷰 읽기), 수집 표 줄 조회, 공지 · OpenAPI 계정 정책(관리자만 쓰는 새 표 두 개), QFieldCloud 조직 admin 역할로 권한 판정(관리자가 아니면 서버에서 개인정보를 가린 둘러보기 응답) 및 `readOnly` 조회 연결 | `api.sj-lab.co.kr/admin/**`<br>(로컬 8130) |
| **관리자 페이지** | [sj-lab-admin-web](https://github.com/stylealist/sj-lab-admin-web) | React 18, Webpack 5 | [관리] 운영자 콘솔 화면(왼쪽 메뉴 · 위쪽 막대) — 운영 대시보드(상태 띠 · 핵심 숫자 · 세부 카드)·서비스 상태(응답 시간과 판 · 가동 시간 · 재시작 · 메모리를 서비스마다 한 카드로, 아래에 운영 사이트 점검)·회원 현황·API 관리(인라인 SVG 차트, 계정 한도 · 정지)·시설물 보수·DB 상태·수집 현황(표별 적재 + 실거래 수집 달력)·데이터 관리·공지, 관리자가 아닌 계정은 둘러보기 모드 안내 띠, 모바일·데스크톱 반응형 | `sj-lab.co.kr/admin/`<br>(로컬 4300) |
| **AI 마이크로서비스**| [fast-api-ai](https://github.com/stylealist/fast-api-ai) | Python 3.12, FastAPI, Uvicorn | Spring Cloud 연동 Python 마이크로서비스. **임장 노트 "비슷한 단지" 찾기**(2026-12-24, 아파트 · 오피스텔 · 연립다세대를 종류마다 따로, 실거래 · 주변 시설 특징 12개로 20km 안 닮은 단지 한 목록 · k-평균 유형, 유료 AI API 없음, 공개 API `/open-api/v1/similar/...` 로도 열림). **비교 요약 문장**(2026-12-28, 사실은 코드가 정하고 Qwen3 1.7B 를 llama.cpp 로 이 서버에서 돌려 다시 쓰기만 함, 숫자 · 이름 · 견주는 말의 주인을 검사해 어긋나면 버림, 가격 예측 없음). 음성 STT 요약은 예정 | `api.sj-lab.co.kr/fast-api-ai/**`<br>(로컬 8000) |
| **모바일 앱** | [infra-manage-app](https://github.com/stylealist/infra-manage-app) | C++17, Qt/QML, QGIS Core SDK, CMake | [시설물] QField 기반 커스텀 포크 현장조사 앱, 3단계 점검 폼 및 사진/음성/영상 미디어 수집 | 모바일 (Android/Windows) |
| **동기화 워커** | [sj-qfieldsync](https://github.com/stylealist/sj-qfieldsync) | Python, GeoPandas, GDAL, psycopg2 | [시설물] QFieldCloud ↔ PostGIS 30초 주기 증분 ETL, 스키마 진화 수용, 영구 불변 ID 보장 | 단독 백그라운드 워커 |
| **GitOps 배포** | [sj-lab-k8s-manifests](https://github.com/stylealist/sj-lab-k8s-manifests) | Kubernetes, Helm 3, ArgoCD | 전 서비스 Helm 차트 모음, GitOps 배포 SSOT, ConfigMap 체크섬 롤링 업데이트 | 클러스터 인프라 |

---

## ⚙️ 5. 핵심 엔지니어링 구현 및 아키텍처 원칙

### 5.1 공간정보(GIS) 성능 최적화 파이프라인
- **Zero-Serialization GeoJSON 조립**: 애플리케이션의 DTO 매핑 및 JSON 직렬화 오버헤드를 제거하기 위해 PostGIS SQL 레벨에서 `json_build_object`와 `ST_AsGeoJSON`을 사용하여 완성된 GeoJSON 문자열을 직접 반환합니다.
- **BBOX 격자 표본화(Spatial Grid Sampling)**: 수십만 건의 대용량 공간 레이어를 무분별하게 전송하지 않고, 뷰포트 영역을 가상 격자로 분할하여 `row_number() OVER (PARTITION BY grid_x, grid_y)`를 통해 화면에 균등 분산된 표본을 고속 서빙합니다.
- **프론트엔드 스파이더링(Spidering) & Declutter**: OpenLayers 렌더러의 Declutter 메커니즘을 분석하여 시설물 핀을 `declutterMode: "obstacle"`로 최우선 렌더링하고, 고배율(Zoom 18 이상)에서 겹치는 동일 좌표 객체를 원형으로 펼쳐 개별 선택성을 보장합니다.

### 5.2 무(無)데이터베이스 위임 SSO 아키텍처
- 별도의 회원 DB를 구축하여 계정 파편화를 일으키지 않고, 현장조사 플랫폼인 QFieldCloud의 인증 API를 위임 검증하여 내부 서비스 전용 JWT를 발급합니다.
- **분리형 세션-토큰 모델**: 인증 서버 오리진의 `HttpOnly; SameSite=Lax` 세션 쿠키와 각 정적 SPA의 `localStorage` 액세스 토큰을 URL Fragment(`#auth_token=...`)로 연계하여, 서드파티 쿠키 차단 문제 없이 단일 로그인 경험을 제공합니다.

### 5.3 복원력과 스키마 진화(Schema Evolution)
- **ETL 스키마 자동 보강**: 현장 점검 양식이 수시로 변경되는 환경에 대응하여, 새 필드 유입 시 `ALTER TABLE ADD COLUMN`을 통해 PostGIS 물리 테이블을 무중단으로 확장하고 전체 테이블 컬럼 합집합 기반의 `facility_total_view`를 동적으로 재생성합니다.
- **영구 불변 식별자(Immutable ID)**: QFieldCloud 프로젝트 삭제 시 물리 행을 아카이브 테이블(`facility_deleted_archive`)로 이동하여 원본 고유 ID를 보존함으로써, 상위 웹 서비스의 내업 조치 기록이 영구히 단절되지 않도록 무결성을 유지합니다.
- **Graceful Degradation**: 신규 기능 테이블(내업 테이블 등)이 DB에 즉시 반영되지 않은 과도기 배포 환경에서도 `to_regclass` 시스템 카탈로그 조회를 통해 기본 지도 표출이 중단되지 않도록 단계적 폴백(Fallback)을 적용했습니다.

### 5.4 2,100만 건 위의 지도 — 응답 시간을 설계로 줄이기
- **식(式) 비교를 피한 기간 조건**: `deal_year * 100 + deal_month` 형태로 기간을 비교하면 인덱스를 타지 못해 지역 순위가 23.5초였습니다. 연도를 `BETWEEN`으로 좁힌 뒤 경계 연도에서만 월을 비교하도록 바꿔 **1.5초**로 줄였습니다.
- **집계와 경계의 캐시 분리**: 행정구역 경계(전국 시군구 원본 37MB)는 기간과 무관하므로 한 번만 단순화해 보관하고, 기간이 걸린 집계만 그때그때 읽습니다. 조립까지 끝낸 응답을 6시간 캐시해 **경기 1.1초 → 205ms · 서울 0.5초 → 25ms**가 됐습니다.
- **무거운 집계는 기다리게 하지 않습니다**: 전국(시도) 평균은 990만 행을 모두 읽어 28초가 걸리므로 ① 기동 시 화면 기본 기간으로 미리 계산하고 ② 캐시에 없으면 **경계만 먼저 보내고(`stats_pending`)** 뒤에서 계산하며 ③ "지금 어느 지역인가"만 알면 될 때는 집계를 아예 깨우지 않습니다.
- **DB가 조립하는 핀 GeoJSON**: 단지 381개를 애플리케이션에서 `Map`으로 옮기는 것만으로 400ms가 들었습니다(쿼리 자체는 62ms). `json_agg`로 한 행·한 컬럼으로 받아 **지도 이동 1회 1.4~1.9초 → 200~570ms**로 줄였습니다.

### 5.5 "표가 없으면 오류가 아니라 그 기능만 꺼진다"
- 신규 기능 테이블(회원·목표가·임장·첨부 등)은 **`to_regclass`로 존재를 확인하고 60초마다 재확인**합니다. 테이블이 없으면 그 기능의 상태 응답이 `ready: false`가 되고 **화면이 해당 버튼을 숨길 뿐**, 나머지 서비스는 그대로 동작합니다.
- 덕분에 DDL 실행 권한을 가진 담당자가 스크립트를 돌리면 **재기동 없이** 기능이 켜지고, 아직 돌리지 않은 환경에서도 배포가 안전합니다.
- 같은 원칙을 DB 접속 정보에도 적용했습니다 — 접속 정보가 없어도 서비스는 기동되고 조회만 `503 NOT_CONFIGURED`로 답합니다. 기동 자체를 막으면 **화면이 그 사실조차 알릴 수 없기** 때문입니다.

### 5.6 전 화면 모바일 대응 — 한 기준, 네 저장소
- 프론트 네 곳(허브 · 지도 · API 센터 · 부동산)이 **좁은 화면의 경계로 760px 하나**를 공유합니다. React 저장소는 `useIsPhone`(`matchMedia`), 무빌드 정적 저장소인 지도는 `css/layouts/mobile.css`에서 같은 값을 씁니다.
- 받아들일 수 있는 상태를 **측정 가능한 네 가지**로 정의했습니다: ① `scrollWidth > clientWidth`가 아닐 것 ② 어떤 요소도 화면 밖에 숨지 않을 것(`getBoundingClientRect().right`) ③ 옆칸(패널·목록)은 폰에서 **화면을 덮는 창**이거나 위아래로 세울 것 ④ 데스크톱이 그대로일 것.
- 검증은 헤드리스 브라우저로 **360 · 390 · 430 · 768 · 1500** 다섯 폭에서 자동 측정하고 화면을 캡처해 확인합니다.
### 5.7 GitOps 기반 배포 자동화
- 개발자가 서비스 저장소에 코드를 푸시하면 Jenkins가 Docker 이미지를 빌드하여 NCP Container Registry에 푸시하고, 매니페스트 저장소(`sj-lab-k8s-manifests`)의 `values.yaml` 내 `image.tag`를 자동 갱신합니다.
- ArgoCD가 매니페스트 저장소의 변경을 감지하여 실시간 Auto-Sync 및 Self-Heal을 수행하며 클러스터 무중단 롤아웃을 완성합니다.

---

## 💻 6. 로컬 통합 개발 환경 구동

총괄 저장소(이 저장소 `sj-lab`)의 파워셸 스크립트를 통해 전체 마이크로서비스 스택을 원클릭으로 기동하고 관리할 수 있습니다:

```powershell
# Eureka → mapservice-rest → sj-lab-authserver → apigateway → 프론트 순차 기동
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start

# 무빌드 빠른 재기동
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start -NoBuild

# 프로세스 상태 확인
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 status

# 로컬 스택 정상 종료
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 stop
```
