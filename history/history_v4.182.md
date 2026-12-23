# 자바 서비스 8개 메모리 상한 추가

- 날짜: 2026-12-23

## 1. 뭐 했는지

운영 마스터 노드의 메모리가 7.8Gi 중 140Mi 만 남고 스왑이 없어 서버 전체가 멈췄습니다. 배포 차트를 보니 자바 서비스 8개에 최대 힙도 메모리 한도도 없었습니다. 그래서 서비스마다 최대 힙과 메모리 요청 · 한도를 넣었습니다. 넘치면 그 서비스 하나만 다시 뜨고 서버 전체는 버티게 됩니다.

```
[root@sj-lab-master: ~]#free -h
               total        used        free      shared  buff/cache   available
Mem:           7.8Gi       7.6Gi       160Mi       212Mi       455Mi       140Mi
Swap:             0B          0B          0B

 메모리 문제인거같아
```

```
진행해줄수있어?
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-k8s-manifests` 차트 17개의 `values.yaml` · `templates/deployment.yaml`(메모리 한도 · JVM 옵션 유무), `geoserver/values.yaml`
- `sj-lab-k8s-manifests` `apigateway` · `discoveryserver` · `mapservice-rest` · `sj-lab-admin` · `sj-lab-authserver` · `sj-lab-estate` · `sj-lab-openapi` · `sj-lab-scheduler` 의 `values.yaml` · `templates/deployment.yaml`, `CLAUDE.md` · `README.md`
- `sj-lab` `docs/k8s-runbook.md`(5-6 절에 확인 명령 추가) · `history/history_v4.182.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: 없음

## 3. 구현한 내용

- ✓ 서비스마다 최대 힙과 메모리 요청 · 한도를 넣었습니다.

| 서비스 | 최대 힙 | 요청 | 한도 |
|---|---|---|---|
| 게이트웨이 | 256m | 384Mi | 640Mi |
| 디스커버리 | 192m | 320Mi | 512Mi |
| 지도 서버(mapservice-rest) | 512m | 512Mi | 896Mi |
| 관리자 | 256m | 320Mi | 576Mi |
| 로그인 | 192m | 320Mi | 512Mi |
| 부동산 | 768m | 768Mi | 1152Mi |
| 공개 API | 256m | 320Mi | 576Mi |
| 수집 배치(scheduler) | 512m | 512Mi | 896Mi |

- ✓ 한도는 힙에 메타스페이스 · 코드 캐시 · 스레드 몫을 더한 값입니다. 요청 합계는 약 3.4Gi 라 노드 하나에도 들어갑니다.
- ✓ 공통 JVM 옵션으로 메타스페이스 · 코드 캐시 상한과 작은 힙에 맞는 GC(Serial)를 넣었습니다. 게이트웨이는 직접 메모리도 128m 로 묶었습니다.
- ✓ 값은 차트의 `values.yaml` 한 곳에서 고치게 했고, 힙을 늘릴 때 한도도 함께 늘려야 한다는 것을 문서에 적었습니다.

## 4. 건드리지 않은 것

- DB 두 개(`postgres` · `postgres-qfield`)와 Jenkins 에는 한도를 걸지 않았습니다. DB 가 죽거나 빌드가 실패할 수 있어 실제 사용량을 본 뒤에 정합니다.
- GeoServer 는 이미지 기본값으로 최대 힙이 1g 로 이미 묶여 있어 그대로 두었습니다.
- `image.tag` 는 건드리지 않았습니다.
- 쿠버네티스 명령은 실행하지 않았고, 저장 · 올리기도 하지 않았습니다.

## 5. 예외 처리

- 숫자가 작아 한 서비스가 OOMKilled 를 되풀이하면, 그 차트의 최대 힙과 한도를 함께 올리면 됩니다. 확인 명령을 실행 명령 모음 5-6 절에 적었습니다.
- 노드에 요청만큼 자리가 없으면 파드가 Pending 으로 남습니다. 그때 볼 명령도 함께 적었습니다.

## 6. 확인한 것

- ✓ 차트 8개 모두 `helm lint` 가 통과했습니다.
- ✓ `helm template` 결과에서 `resources` 가 컨테이너 안 올바른 자리에 들어가고, `JAVA_TOOL_OPTIONS` 에 기존 시간대 · 보안 완화 옵션과 `-Xmx` 가 함께 들어간 것을 확인했습니다.
- ☐ 숫자는 실측 전 어림값입니다. 배포 뒤 `kubectl top pods` 로 실제 사용량을 보고 조정해야 합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 실행 명령 모음 | docs/k8s-runbook.md 5-6 절 |
