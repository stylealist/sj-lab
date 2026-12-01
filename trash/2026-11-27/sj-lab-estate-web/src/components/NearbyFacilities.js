import React, { useEffect, useState } from "react";
import { fetchNearbyFacilities, formatCount } from "../api";
import { colors } from "../theme";

/**
 * 단지 반경 안의 <b>생활 편의시설</b>(2026-11-27 사용자 요청).
 *
 * <p><b>이 플랫폼이라서 되는 기능이다.</b> 편의점·버스정류장·약국·병원·관공서·CCTV 는 지도
 * 서비스(`sj-lab-mapservice` · `sj-lab-scheduler`)가 공공데이터에서 모아 <b>같은 DB</b> 에
 * 쌓아 둔 것이다 — 새로 수집하지도, 외부 API 를 부르지도 않고 읽기만 한다.
 *
 * <p><b>개수와 가장 가까운 거리를 함께 적는다.</b> "500m 안에 병원 90개" 만으로는 그게 가까운
 * 건지 알 수 없다. 가장 가까운 한 곳까지의 거리가 있어야 "바로 앞" 인지 "끝자락" 인지 읽힌다.
 *
 * <p><b>권한이 없으면 아무것도 그리지 않는다.</b> 지도 데이터를 읽는 권한은 DB 담당자가 주므로
 * 아직 없는 상태가 정상이다(스크립트 `sj-lab/db/map/map_grant_openapi_svc.sql`). 그때
 * 서버가 `ready:false` 로 답하고 이 영역은 통째로 사라진다 — 시세·거래 내역은 그대로다.
 */
function NearbyFacilities({ propertyType, aptSeq }) {
  const [data, setData] = useState(null);

  useEffect(() => {
    if (!aptSeq) return undefined;
    let alive = true;
    setData(null);
    fetchNearbyFacilities(propertyType, aptSeq)
      .then((res) => {
        if (alive) setData(res);
      })
      .catch(() => {
        // 주변 정보가 없을 뿐이다 — 상세 화면을 망치지 않는다
        if (alive) setData(null);
      });
    return () => {
      alive = false;
    };
  }, [propertyType, aptSeq]);

  if (!data || !data.ready) return null;

  const rows = (data.items || []).filter((row) => Number(row.cnt) > 0);
  if (rows.length === 0) return null;

  const order = KINDS.map((kind) => kind.id);
  rows.sort((a, b) => order.indexOf(a.kind) - order.indexOf(b.kind));

  return (
    <section style={wrapStyle}>
      <div style={headStyle}>
        <h4 style={titleStyle}>주변 생활시설</h4>
        <span style={radiusStyle}>반경 {data.radius_m}m</span>
      </div>
      <div style={gridStyle}>
        {rows.map((row) => {
          const kind = KINDS.find((one) => one.id === row.kind) || { icon: "•", label: row.kind };
          return (
            <div key={row.kind} style={itemStyle} title={`${kind.label} ${row.cnt}곳`}>
              <span style={iconStyle} aria-hidden="true">
                {kind.icon}
              </span>
              <span style={countStyle}>{formatCount(row.cnt)}</span>
              <span style={labelStyle}>{kind.label}</span>
              {/* 가장 가까운 한 곳까지 — 개수만으로는 가까운지 알 수 없다 */}
              {row.nearest_m != null && <span style={nearStyle}>{row.nearest_m}m</span>}
            </div>
          );
        })}
      </div>
      <p style={noteStyle}>
        공공데이터 기준이고 <b>직선 거리</b>입니다 — 실제로 걷는 길은 더 멉니다.
      </p>
    </section>
  );
}

export default NearbyFacilities;

/*
  보여 주는 순서. **생활에 가까운 것부터** 둔다 — 편의점·버스는 매일 쓰고, CCTV 는 참고다.
  서버가 주는 `kind` 는 DB 표 이름 그대로이고, 사람이 읽을 이름은 화면이 붙인다
  (이 저장소 규칙: 응답 키는 DB 컬럼명, 라벨은 화면).
*/
const KINDS = [
  { id: "convenience_store", icon: "🏪", label: "편의점" },
  { id: "bus_stop_info", icon: "🚌", label: "버스" },
  { id: "pharmacy", icon: "💊", label: "약국" },
  { id: "hospital", icon: "🏥", label: "병원" },
  { id: "government_office", icon: "🏛", label: "관공서" },
  { id: "cctv_info", icon: "📹", label: "CCTV" },
];

const wrapStyle = { marginTop: "1rem" };

const headStyle = {
  display: "flex",
  alignItems: "baseline",
  justifyContent: "space-between",
  gap: "0.5rem",
  marginBottom: "0.45rem",
};

const titleStyle = {
  margin: 0,
  fontSize: "0.86rem",
  fontWeight: 700,
  color: colors.text,
};

const radiusStyle = { fontSize: "0.72rem", color: colors.textFaint };

// 여섯 칸이 들어가야 하는데 패널이 380px 다 — 세 칸씩 두 줄로 접힌다
const gridStyle = {
  display: "grid",
  gridTemplateColumns: "repeat(auto-fit, minmax(88px, 1fr))",
  gap: "0.35rem",
};

const itemStyle = {
  display: "flex",
  alignItems: "baseline",
  gap: "0.25rem",
  padding: "0.4rem 0.45rem",
  borderRadius: "9px",
  border: `1px solid ${colors.line}`,
  background: colors.raised,
  whiteSpace: "nowrap",
  minWidth: 0,
};

const iconStyle = { fontSize: "0.85rem", flexShrink: 0 };

const countStyle = { fontSize: "0.9rem", fontWeight: 700, color: colors.text };

const labelStyle = { fontSize: "0.72rem", color: colors.textSoft };

// 가장 가까운 거리는 **오른쪽 끝에 옅게** — 개수가 먼저 읽혀야 한다
const nearStyle = {
  marginLeft: "auto",
  fontSize: "0.68rem",
  color: colors.textFaint,
  fontVariantNumeric: "tabular-nums",
};

const noteStyle = {
  margin: "0.4rem 0 0",
  fontSize: "0.7rem",
  lineHeight: 1.5,
  color: colors.textFaint,
};
