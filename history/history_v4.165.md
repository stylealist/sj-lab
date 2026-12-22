# 연립·다세대 단지 좌표 · 필지 경계 수집 추가

- 날짜: 2026-12-22

## 1. 뭐 했는지

연립·다세대(빌라) 매매 · 전월세 실거래 표(569만 건)에서 고유 단지를 모아 `estate.rh_complex` 마스터 표에 동기화하고, 좌표(EPSG:3857)와 19자리 PNU, VWorld 연속지적도 필지 경계 폴리곤을 대량 수집하는 스케줄러 API와 드라이버 스크립트를 추가했습니다. 전국 고유 단지 266,852건 중 좌표 256,628건(96.17%), PNU 256,624건(96.17%), 필지 경계 256,259건(96.03%) 적재를 완료했습니다.

```
바운더리 받을 수 있어?
1
5분마다 보고해줘
추가했어 진행해줘
1
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-scheduler` `src/main/java/com/example/scheduler/mapper/ApisDataMapper.java` · `src/main/resources/mapper/ApisDataApi.xml` · `src/main/java/com/example/scheduler/service/EstateGeocodeService.java` · `src/main/java/com/example/scheduler/controller/EstateGeocodeController.java`
- `sj-lab` `db/estate/estate_rh_complex.sql` (새 파일) · `db/README.md` · `scripts/estate-rh-geocode.ps1` (새 파일) · `history/history_v4.165.md` (새 파일) · `history/web/index.html` · `history/web/artifact.html`
- 연관 API: `GET /scheduler/estate/rh/complex/sync` · `GET /scheduler/estate/rh/complex/derive-pnu` · `GET /scheduler/estate/rh/complex/geocode` · `GET /scheduler/estate/rh/complex/boundary/bulk` · `GET /scheduler/estate/rh/complex/boundary` · `GET /scheduler/estate/rh/complex/stats`
- 연관 표: `estate.rh_complex` · `estate.rh_trade` · `estate.rh_rent` · `estate.offi_complex` · `public.g_sgg` · `public.g_sido` · `public.g_emd`

## 3. 구현한 내용

- ✓ `estate.rh_complex` 마스터 표 DDL(`db/estate/estate_rh_complex.sql`)을 작성했고 담당자 실행 후 표와 인덱스 10종 생성을 확인했습니다. 키는 `{sgg_cd}-R{md5 앞 13자}` 20자리 결정적 키로 설계했습니다.
- ✓ 거래 표 569만 건에서 고유 연립·다세대 단지 266,852건을 단일 패스 `GROUP BY`로 동기화하는 `/estate/rh/complex/sync` API를 추가했습니다.
- ✓ Kakao 주소 검색 응답의 `b_code` · `mountain_yn` · `main_address_no` · `sub_address_no`에서 19자리 PNU를 함께 조립하고, 병렬 워커와 동일 지번(`sgg_cd, umd_nm, jibun`) 일괄 공유로 20분 만에 101,387건 좌표와 101,138건 PNU를 확보했습니다.
- ✓ 이미 확보한 `(sgg_cd, umd_nm)`별 10자리 법정동코드와 `public.g_emd` 코드를 이용해 미처리 행 164,040건의 19자리 PNU를 일괄 조립하는 `/estate/rh/complex/derive-pnu` API를 추가했습니다.
- ✓ VWorld 연속지적도(`LP_PA_CBND_BUBUN`)를 법정동 10자리 단위(`pnu:like:{bjd10}`, `size=1000`)로 대량 조회해 PostGIS `VALUES` 일괄 `UPDATE`로 필지 경계와 `ST_PointOnSurface` 좌표를 동시에 채우는 `/estate/rh/complex/boundary/bulk`와 소규모 동 마무리용 `/boundary` API를 구현했습니다.
- ✓ `scripts/estate-rh-geocode.ps1` 드라이버를 작성해 전국 266,852건 중 좌표 256,628건(96.17%), 필지 경계 256,259건(96.03%) 적재를 완료하고 `db/README.md`를 갱신했습니다.
- ☐ `sj-lab-estate` 조회 API와 `sj-lab-estate-web` 지도 화면의 연립·다세대 연동은 다음 단계로 남겨 두었습니다.
- ☐ 단독·다가구(`sh_trade` 152만 건 지번 100% 마스킹, `sh_rent` 지번 없음)는 개별 필지 경계를 수집할 수 없어 대상에서 제외했습니다.

## 4. 건드리지 않은 것

- 기존 아파트(`estate.apt_complex`)와 오피스텔(`estate.offi_complex`) 테이블 구조와 수집 엔드포인트 동작은 그대로 유지했습니다.
- `sj-lab-estate`와 `sj-lab-estate-web` 코드는 이번 수집 단계에서 수정하지 않았습니다.
- 임시 폴더(`trash/2026-12-17/`)는 커밋 대상에서 제외했습니다.

## 5. 예외 처리

- 초반 VWorld 병렬 6스레드 호출 시 일시 연결 끊김(`RemoteDisconnected`)이 발생해, 네트워크 · HTTP 오류가 연속 5회 이상 발생하면 행을 실패로 오염시키지 않고 즉시 서킷 브레이커(`quotaExceeded: true`)로 중단하도록 보완했습니다.
- Kakao 일일 한도(10만 건) 도달 시에도 대기 행을 오염시키지 않고 중단하며, 법정동 대량 바운더리 조회에서 남은 페이지 수가 남은 필요 PNU 수보다 많으면(넓은 농촌 동) 단건 조회로 자동 전환해 최소 HTTP 호출을 유지했습니다.
- 조립한 PNU가 현재 연속지적도에 없는 과거 · 재개발 지번(8,554건)은 `boundary_source = 'DERIVED_MISS'`로 표시하고 `pnu`를 비워 무한 재조회를 막았으며 `geocode_status`는 남겨 추후 보강이 가능하도록 했습니다.

## 6. 확인한 것

- `sj-lab-scheduler` JDK 17 빌드(`mvnw.cmd package -DskipTests`)가 오류 없이 통과했습니다.
- `estate.rh_complex` 최종 DB 검증 결과 전체 266,852건 중 좌표 256,628건(96.17%), PNU 256,624건(96.17%), 필지 경계 256,259건(96.03%, PNU 보유분 대비 99.86%)을 확인했습니다.
- 공간 정합성 검증 결과 `ST_IsValid(boundary)` 256,259/256,259(100%), `EPSG:3857` 256,259/256,259(100%), 국내 영역 이탈 좌표 0건(경도 126.13705 ~ 130.90447, 위도 33.21134 ~ 38.44924)을 확인했습니다.
- 필지 면적 중앙값은 258.9㎡, 평균은 415.0㎡이며 `estate.rh_complex` 표와 인덱스 전체 용량은 263 MB(테이블 128 MB, 인덱스 136 MB, 전체 DB 17 GB)입니다.
