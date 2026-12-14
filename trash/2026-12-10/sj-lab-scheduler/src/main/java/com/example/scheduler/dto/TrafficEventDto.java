package com.example.scheduler.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 도로 돌발상황 DTO (ITS 국가교통정보센터 `eventInfo`) — 사고 · 공사 · 통제 · 기상.
 *
 * <p>부동산 지도의 <b>교통</b> 묶음이 읽는다(`map.traffic_event`). <b>CCTV 와 같은 ITS 키</b>를
 * 쓰므로 공공데이터포털 활용신청 같은 사람 손이 필요 없다.
 *
 * <p><b>다른 지도 표와 성격이 다르다 — "지금 이 순간" 이다.</b> 학교·공원은 거기 있다는
 * 사실이지만 이것은 사고가 나면 생기고 끝나면 사라진다. 그래서 10분마다 전국을 통째로 다시
 * 받고 <b>이번에 안 온 행은 지운다</b>(`collectedAt` 기준).
 *
 * <p><b>원천에 식별자가 없다.</b> `eventKey` 는 링크·시작시각·종류·좌표를 이어 붙여 수집기가
 * 만든다 — 공원에서 관리번호가 겹쳐 751곳이 사라진 일을 겪은 뒤의 방식이다.
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class TrafficEventDto {

    private String eventKey;         // 수집기가 만든 열쇠(원천에 식별자가 없다)

    private String roadType;         // type — 고속도로 / 국도 / 지방도 / 시군도 / 기타
    private String eventType;        // 공사 / 기상 / 교통사고 / 재난 / 기타돌발 / 기타
    private String eventDetailType;  // 강우 · 시설물보수작업 · 차량증가/정체 …

    private String roadName;
    private String roadNo;
    private String roadDrcType;      // 기점 / 종점

    private String lanesBlockType;   // 차로 통제 방식
    private String lanesBlocked;     // 통제된 차로

    private String message;          // 안내 문구("빗길"주의 …)

    /** 원천 꼴은 `yyyyMMddHHmmss` 글자다. <b>끝시각은 비어 오는 일이 많다</b>(아직 안 끝난 일). */
    private String startDate;
    private String endDate;

    private String linkId;

    private Double lat;              // 위도(4326). 적재할 때 3857 로 바꾼다
    private Double lon;              // 경도(4326)

    private String rawJson;          // 응답 한 건 통째로 — 항목이 늘어도 다시 받지 않게
}
