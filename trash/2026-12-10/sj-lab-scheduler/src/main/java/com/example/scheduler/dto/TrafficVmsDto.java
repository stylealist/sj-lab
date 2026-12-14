package com.example.scheduler.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 도로전광표지(VMS) 문구 DTO (ITS 국가교통정보센터 `vmsInfo`).
 *
 * <p>부동산 지도의 <b>교통</b> 묶음이 읽는다(`map.traffic_vms`). ITS 의 진짜 소통정보
 * (`trafficInfo`)는 <b>링크별 속도만 주고 좌표가 없어</b> 지도에 그릴 수 없는데, 전광판 문구는
 * <b>좌표와 함께</b> 오고 내용이 바로 소통 상황이다("북대구 부근 정체 1,2차로 사고").
 *
 * <p><b>한 전광판이 문구를 여러 개 띄운다</b> — 전국 3,132줄 중 925개 전광판이 그렇다.
 * 그래서 열쇠가 `vmsId + messageNo` 두 칸이고, 지도에 찍을 때는 전광판 하나로 묶는다.
 *
 * <p>돌발상황과 마찬가지로 <b>"지금 이 순간"</b> 이라 10분마다 전국을 다시 받고 이번에 안 온
 * 행은 지운다.
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class TrafficVmsDto {

    private String vmsId;        // 전광판 번호
    private String messageNo;    // 그 전광판의 몇 번째 문구인지

    private String message;

    private String roadGrad;     // 도로 등급 코드
    private String roadName;
    private String routeNo;
    private String roadDrcType;

    /** 원천 꼴은 `yyyyMMddHHmmss` 글자(문구가 만들어진 시각). */
    private String createdDate;

    private Double lat;          // 위도(4326). 적재할 때 3857 로 바꾼다
    private Double lon;          // 경도(4326)

    private String rawJson;
}
