# 임장 노트 배포 확인 식 수정 (따옴표 없는 표식도 받음)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

Jenkins로 임장 노트 화면을 배포했는데 마지막 확인 단계에서 실패로 끝났습니다. 파일 복사는 끝나 운영 페이지는 이미 새 화면(제목 "SJ 임장 노트")으로 바뀌어 있었고, 확인만 실패했습니다.

원인은 두 가지였습니다. 첫째, Jenkins 잡이 아직 옛 스크립트로 돌아 옛 제목 "SJ-LAB 부동산 실거래"만 찾았습니다. 둘째, 새 스크립트가 찾는 표식도 운영에서는 모양이 달랐습니다. 운영 빌드는 HTML을 줄이면서 속성의 따옴표를 떼어 `<meta name=sj-lab-site content=estate>`로 냅니다. 새 스크립트는 따옴표가 있는 꼴만 찾아서 붙여 넣었더라도 실패했을 것입니다. 로컬 개발 서버는 HTML을 줄이지 않아 미리 드러나지 않았습니다.

이제 확인 식이 따옴표가 있든 없든 표식을 찾습니다. 같은 표식을 쓰는 관리자 페이지와 허브의 확인 식, 운영 확인 스크립트도 함께 고쳤습니다.

```
JENKINS 배포중에 (Jenkins 로그 붙여 넣음: Verify 단계 grep -q SJ-LAB 부동산 실거래 실패) 에러가 뜨고 배포가 안돼
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab` `docs/jenkins/sj-lab-estate-web-pipeline.groovy` · `docs/jenkins/sj-lab-estate-web-job-config.xml` · `docs/jenkins/sj-lab-admin-web-pipeline.groovy` · `docs/jenkins/sj-lab-admin-web-job-config.xml` · `docs/jenkins/sj-lab-hub-pipeline.groovy` · `docs/jenkins/README.md` · `scripts/check-prod-sites.ps1` · `docs/system-architecture.md` · `history/history_v4.137.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 임장 노트 잡의 확인 식을 따옴표가 있든 없든 맞는 식으로 바꿨습니다. 옛 제목도 계속 받습니다.
- [x] 관리자 페이지 잡과 허브 잡의 확인 식도 같은 방식으로 바꿨습니다.
- [x] 운영 확인 스크립트가 따옴표 없는 꼴도 표식으로 받게 했습니다.
- [x] 두 잡의 설정 XML을 원본에서 다시 만들었습니다.
- [x] Jenkins 안내 문서에 "운영 빌드는 따옴표를 뗀다"는 사실과 표식을 정할 때 확인할 곳을 적었습니다.

## 4. 건드리지 않은 것

- 화면 코드와 `public/index.html`은 바꾸지 않았습니다. 이미 배포된 화면은 정상입니다.
- Jenkins 잡 자체는 사용자가 고쳐야 합니다. 저장소의 원본만 고쳤습니다.
- 운영 확인 스크립트는 자동 모드에서 막혀 있어 돌리지 않았습니다. 같은 비교 방식을 따로 흉내 내 확인했습니다.

## 5. 예외 처리

- 허브 화면이 대신 나오는 경우(하위 폴더가 지워졌을 때)는 계속 실패로 잡힙니다.
- 새 화면이 올라가기 전의 옛 화면도 옛 제목으로 통과합니다.

## 6. 확인한 것

- [x] 운영 `/estate/`가 200이고 제목이 "SJ 임장 노트", 표식이 `<meta name=sj-lab-site content=estate>`인 것을 확인했습니다.
- [x] 새 확인 식이 운영 `/estate/`에서 통과하고, 허브 화면에서는 실패했습니다. 따옴표가 있는 꼴에서도 통과했습니다.
- [x] 운영 확인 스크립트와 같은 비교 방식으로 운영 `/estate/`는 일치, 허브 화면은 불일치였습니다.
- [x] 다시 만든 설정 XML에는 이번에 고친 줄만 바뀌었습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트 (운영) | https://sj-lab.co.kr/estate/ |
