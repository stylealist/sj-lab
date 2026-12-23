import React, { useEffect, useMemo, useState } from "react";
import { formatNumber } from "../api";
import { badgeStyle, card, colors, ghostButton, hint, sectionTitle } from "../theme";
import useIsPhone from "../useIsPhone";
import { PageHeader, StatTile } from "./ui";

/**
 * 실거래 수집 달력(2026-12-23, 관리자 후보 5번).
 * GET /admin/estate-calendar 한 번으로 그린다. 실거래 표 여덟 개를 거래 연월마다 센 값으로 빠진 달 · 적게 들어온 달 ·
 * 멈춘 수집을 본다. 서버는 기다리지 않고 마지막으로 센 값을 주므로, 세는 중이면 20초마다 다시 묻는다.
 */
const TYPES = ["아파트", "오피스텔", "연립다세대", "단독다가구"];
const DEALS = ["매매", "전월세"];
const MONTH_LABELS = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"];

const FLAG = {
  OK: { text: "정상" },
  OPEN: { text: "신고 받는 중", note: "실거래 신고 기한(30일) 안이라 아직 늘어납니다" },
  MISSING: { text: "빠진 달", note: "0건" },
  LOW: { text: "적게 들어옴", note: "앞뒤 6달 가운데값의 25% 아래" },
};

const STATUS_TEXT = {
  COUNTING: "세는 중",
  IDLE: "안 셈",
  FAILED: "세기 실패",
  NO_TABLE: "표 없음",
  EMPTY: "자료 없음",
};

function EstateCalendarPanel({ data, loading, error, onRefresh }) {
  const isPhone = useIsPhone();
  const ready = data && data.ready;
  const s = (data && data.summary) || {};
  const alerts = (data && data.alerts) || [];
  // 저절로 세지 않는 서버(로컬)에서 아무도 세지 않는 중이면 "세는 중" 이 아니라 "안 셈" 이다 — 기다려도 바뀌지 않는다.
  const tables = useMemo(() => {
    const list = (data && data.tables) || [];
    if (!data || data.counting || data.auto_count !== false) return list;
    return list.map((t) => (t.status === "COUNTING" ? { ...t, status: "IDLE" } : t));
  }, [data]);
  const [selected, setSelected] = useState("apt_trade");
  const counting = data && data.counting;

  // 세는 중이면 20초마다 다시 묻는다(서버가 기다리지 않으므로). 새로 고침 표시 없이 조용히.
  useEffect(() => {
    if (!counting) return undefined;
    const id = setTimeout(() => onRefresh(false, true), 20000);
    return () => clearTimeout(id);
  }, [counting, data, onRefresh]);

  const current = tables.find((t) => t.key === selected) || tables[0];

  return (
    <div style={wrapStyle}>
      <PageHeader
        title="수집 달력"
        description="국토교통부 실거래 표 여덟 개를 거래 연월마다 세어 빠진 달 · 적게 들어온 달 · 멈춘 수집을 찾습니다. 전 기간은 일주일에 한 번, 최근 두 해는 3시간마다 뒤에서 다시 셉니다."
        meta={data && data.checked_at ? `기준 시각 ${data.checked_at}` : null}
        actions={
          <button type="button" style={ghostButton} onClick={() => onRefresh(true)} disabled={loading}>
            {loading ? "조회 중..." : "↻ 최근 두 해 다시 세기"}
          </button>
        }
      />

      {error && <div style={dangerRowStyle}>{error}</div>}
      {!data && loading && <div style={noteBoxStyle}>수집 달력을 읽는 중입니다...</div>}
      {data && !ready && (
        <div style={warnRowStyle}>
          <span style={badgeStyle("warn")}>준비 안 됨</span>
          <span>{data.message}</span>
        </div>
      )}

      {ready && (
        <>
          {counting && (
            <div style={infoRowStyle}>
              <span style={badgeStyle("brand")}>세는 중</span>
              <span>
                {data.counting_note ? `지금 세는 표: ${data.counting_note}. ` : "뒤에서 세고 있습니다. "}
                표 하나에 몇 분이 걸릴 수 있습니다. 다 세면 화면이 저절로 바뀝니다.
              </span>
            </div>
          )}
          {!counting && data.auto_count === false && !s.ok_tables && (
            <div style={infoRowStyle}>
              <span style={badgeStyle("brand")}>세기 꺼짐</span>
              <span>이 서버는 저절로 세지 않습니다(로컬 설정). 위의 "최근 두 해 다시 세기" 를 누르면 처음에는 전 기간을 셉니다. 40분쯤 걸립니다.</span>
            </div>
          )}
          {(counting || s.ok_tables > 0) && <AlertList alerts={alerts} counting={counting} okTables={s.ok_tables} />}

          <div style={tileGridStyle(isPhone)}>
            <StatTile
              label="실거래 건수"
              value={isPhone && s.total_rows >= 1e6 ? formatNumber(Math.round(s.total_rows / 1e4)) : formatNumber(s.total_rows)}
              unit={isPhone && s.total_rows >= 1e6 ? "만 건" : "건"}
              sub={`센 표 ${formatNumber(s.ok_tables)} / ${formatNumber(s.tables)}개`}
              tone="accent"
            />
            <StatTile
              label="기간"
              value={s.first_month ? s.first_month.slice(0, 4) : "-"}
              unit={s.first_month ? "년부터" : null}
              sub={s.first_month ? `${s.first_month} ~ ${s.current_month}` : "아직 세지 못했습니다"}
              tone="neutral"
            />
            <StatTile
              label="빠진 달"
              value={formatNumber(s.missing_months)}
              unit="달"
              sub={s.stale_tables > 0 ? `수집이 멈춘 종류 ${s.stale_tables}개` : "0건인 달(신고 받는 두 달 제외)"}
              tone={!s.ok_tables ? "neutral" : s.missing_months > 0 || s.stale_tables > 0 ? "danger" : "ok"}
            />
            <StatTile
              label="적게 들어온 달"
              value={formatNumber(s.low_months)}
              unit="달"
              sub="앞뒤 6달보다 유난히 적은 달"
              tone={!s.ok_tables ? "neutral" : s.low_months > 0 ? "warn" : "ok"}
            />
          </div>

          <section style={panelCardStyle}>
            <div style={panelHeadStyle}>
              <span style={sectionTitle}>종류별</span>
              <span style={hint}>줄을 누르면 아래 달력이 바뀝니다</span>
            </div>
            {isPhone ? (
              <div style={cardListStyle}>
                {tables.map((t) => (
                  <TableCard key={t.key} t={t} active={current && t.key === current.key} onPick={() => setSelected(t.key)} />
                ))}
              </div>
            ) : (
              <OverviewTable tables={tables} activeKey={current && current.key} onPick={setSelected} />
            )}
          </section>

          {current && (
            <section style={panelCardStyle}>
              <div style={panelHeadStyle}>
                <span style={sectionTitle}>{current.label} 달력</span>
                <span style={hint}>
                  {current.counted_full_at ? `전 기간 ${current.counted_full_at} · 최근 ${current.counted_recent_at}` : "아직 세지 못했습니다"}
                </span>
              </div>
              <Picker tables={tables} current={current} onPick={setSelected} />
              <Calendar t={current} isPhone={isPhone} />
            </section>
          )}
        </>
      )}
    </div>
  );
}

function AlertList({ alerts, counting, okTables }) {
  if (alerts.length) {
    return (
      <div style={alertListStyle}>
        {alerts.map((a, i) => (
          <div key={i} style={a.level === "danger" ? dangerRowStyle : warnRowStyle}>
            <span style={badgeStyle(a.level === "danger" ? "danger" : "warn")}>{a.level === "danger" ? "위험" : "주의"}</span>
            <span>{a.message}</span>
          </div>
        ))}
      </div>
    );
  }
  if (counting && !okTables) return null;
  return (
    <div style={okBoxStyle}>
      <span style={badgeStyle("ok")}>정상</span>
      <span>센 표에서 빠진 달 · 적게 들어온 달 · 멈춘 수집이 없습니다.</span>
    </div>
  );
}

function statusBadge(t) {
  if (t.status !== "OK") {
    const tone = t.status === "COUNTING" ? "brand" : t.status === "IDLE" ? "neutral" : t.status === "FAILED" ? "danger" : "warn";
    return <span style={badgeStyle(tone)}>{STATUS_TEXT[t.status] || t.status}</span>;
  }
  if (t.stale) return <span style={badgeStyle("danger")}>수집 멈춤</span>;
  if ((t.missing_months || []).length) return <span style={badgeStyle("danger")}>빠진 달</span>;
  if ((t.low_months || []).length) return <span style={badgeStyle("warn")}>적은 달</span>;
  return <span style={badgeStyle("ok")}>정상</span>;
}

function OverviewTable({ tables, activeKey, onPick }) {
  return (
    <div style={tableWrapStyle}>
      <table style={tableStyle}>
        <thead>
          <tr>
            <th style={thStyle}>종류</th>
            <th style={thStyle}>거래</th>
            <th style={thStyle}>기간</th>
            <th style={thRightStyle}>건수</th>
            <th style={thRightStyle}>빠진 달</th>
            <th style={thRightStyle}>적은 달</th>
            <th style={thStyle}>상태</th>
          </tr>
        </thead>
        <tbody>
          {tables.map((t) => (
            <tr
              key={t.key}
              onClick={() => onPick(t.key)}
              style={{ ...trStyle, background: t.key === activeKey ? colors.raisedHover : "transparent" }}
            >
              <td style={tdStrongStyle}>{t.type}</td>
              <td style={tdStyle}>{t.deal}</td>
              <td style={tdStyle}>{t.first_month ? `${t.first_month} ~ ${t.last_month}` : "-"}</td>
              <td style={tdRightStyle}>{t.total == null ? "-" : formatNumber(t.total)}</td>
              <td style={{ ...tdRightStyle, color: (t.missing_months || []).length ? colors.danger : colors.textSoft }}>
                {t.missing_months ? formatNumber(t.missing_months.length) : "-"}
              </td>
              <td style={{ ...tdRightStyle, color: (t.low_months || []).length ? colors.warn : colors.textSoft }}>
                {t.low_months ? formatNumber(t.low_months.length) : "-"}
              </td>
              <td style={tdStyle}>{statusBadge(t)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function TableCard({ t, active, onPick }) {
  return (
    <button type="button" onClick={onPick} style={tableCardStyle(active)}>
      <div style={tableCardHeadStyle}>
        <span style={nameStyle}>{t.label}</span>
        {statusBadge(t)}
      </div>
      <div style={cellSubStyle}>
        {t.first_month ? `${t.first_month} ~ ${t.last_month} · ${formatNumber(t.total)}건` : STATUS_TEXT[t.status] || "-"}
        {t.missing_months && t.missing_months.length > 0 && ` · 빠진 달 ${t.missing_months.length}`}
        {t.low_months && t.low_months.length > 0 && ` · 적은 달 ${t.low_months.length}`}
      </div>
    </button>
  );
}

/** 종류(아파트 …) · 거래(매매 · 전월세) 두 줄 고르기. 달력 바로 위에 둔다. */
function Picker({ tables, current, onPick }) {
  const pick = (type, deal) => {
    const t = tables.find((x) => x.type === type && x.deal === deal);
    if (t) onPick(t.key);
  };
  return (
    <div style={pickerWrapStyle}>
      <div style={segRowStyle} role="tablist" aria-label="종류">
        {TYPES.map((type) => (
          <button key={type} type="button" style={segStyle(current.type === type)} onClick={() => pick(type, current.deal)}>
            {type}
          </button>
        ))}
      </div>
      <div style={segRowStyle} role="tablist" aria-label="거래">
        {DEALS.map((deal) => (
          <button key={deal} type="button" style={segStyle(current.deal === deal)} onClick={() => pick(current.type, deal)}>
            {deal}
          </button>
        ))}
      </div>
    </div>
  );
}

/** 칸 색 진하기: 그 표의 한 달 최댓값 대비 다섯 단계(한 색, 옅음 → 진함). */
function shade(count, max) {
  if (!count || !max) return 0;
  const r = count / max;
  if (r > 0.8) return 5;
  if (r > 0.6) return 4;
  if (r > 0.4) return 3;
  if (r > 0.2) return 2;
  return 1;
}
const SHADES = ["transparent", "rgba(124,176,245,0.14)", "rgba(124,176,245,0.28)", "rgba(124,176,245,0.44)", "rgba(124,176,245,0.62)", "rgba(124,176,245,0.82)"];

/** 칸 안 숫자: 1.2만 · 3,456 */
function compact(n) {
  if (n >= 10000) return `${(n / 10000).toFixed(n >= 100000 ? 0 : 1)}만`;
  return formatNumber(n);
}

function Calendar({ t, isPhone }) {
  const [hover, setHover] = useState(null);
  useEffect(() => setHover(null), [t.key]);
  if (t.status !== "OK") {
    return (
      <div style={emptyStyle}>
        {t.status === "COUNTING" ? "아직 세지 못했습니다. 다 세면 저절로 나타납니다." : t.status === "IDLE" ? "아직 세지 않았습니다. 위의 다시 세기를 누르면 셉니다." : t.message || STATUS_TEXT[t.status] || "자료가 없습니다."}
      </div>
    );
  }
  const byMonth = {};
  (t.months || []).forEach((m) => {
    byMonth[m.month] = m;
  });
  const firstYear = Number(t.first_month.slice(0, 4));
  const lastYear = Number(((t.months || []).slice(-1)[0] || {}).month.slice(0, 4));
  const years = [];
  for (let y = lastYear; y >= firstYear; y -= 1) years.push(y);
  const max = t.max_month_count || 0;
  const cur = hover && byMonth[hover];

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: "0.6rem" }}>
      <div style={detailStyle}>
        {cur ? (
          <span>
            <strong style={{ color: colors.text }}>{cur.month}</strong> · {formatNumber(cur.count)}건
            {cur.flag !== "OK" && ` · ${FLAG[cur.flag].text}`}
            {cur.flag === "LOW" && cur.usual != null && ` (보통 ${formatNumber(cur.usual)}건)`}
            {cur.flag === "OPEN" && ` (${FLAG.OPEN.note})`}
          </span>
        ) : (
          <span>{isPhone ? "칸을 누르면 그 달 건수가 보입니다" : "칸에 손을 대면 그 달 건수가 보입니다"}</span>
        )}
      </div>
      <div style={gridWrapStyle}>
        <div style={gridStyle(isPhone)} role="grid" aria-label={`${t.label} 거래 연월별 건수`}>
          <span />
          {MONTH_LABELS.map((m) => (
            <span key={m} style={colHeadStyle}>
              {m}
            </span>
          ))}
          {years.map((y) => (
            <React.Fragment key={y}>
              <span style={rowHeadStyle}>{isPhone ? `'${String(y).slice(2)}` : y}</span>
              {MONTH_LABELS.map((_, i) => {
                const key = `${y}-${String(i + 1).padStart(2, "0")}`;
                const m = byMonth[key];
                if (!m) return <span key={key} style={cellBlankStyle} />;
                const level = shade(m.count, max);
                return (
                  <button
                    key={key}
                    type="button"
                    title={`${key} ${formatNumber(m.count)}건`}
                    aria-label={`${key} ${formatNumber(m.count)}건 ${FLAG[m.flag].text}`}
                    onMouseEnter={() => setHover(key)}
                    onFocus={() => setHover(key)}
                    onClick={() => setHover(key)}
                    style={cellStyle(m.flag, SHADES[level], hover === key, level >= 4)}
                  >
                    {!isPhone && (m.flag === "MISSING" ? "0" : compact(m.count))}
                  </button>
                );
              })}
            </React.Fragment>
          ))}
        </div>
      </div>
      <div style={legendStyle}>
        <span style={legendItemStyle}>
          <span style={{ ...legendSwatch, background: SHADES[1] }} />
          <span style={{ ...legendSwatch, background: SHADES[3] }} />
          <span style={{ ...legendSwatch, background: SHADES[5] }} />
          건수(그 종류의 가장 많은 달 대비)
        </span>
        <span style={legendItemStyle}>
          <span style={{ ...legendSwatch, border: `2px solid ${colors.danger}` }} />
          빠진 달(0건)
        </span>
        <span style={legendItemStyle}>
          <span style={{ ...legendSwatch, border: `2px solid ${colors.warn}` }} />
          적게 들어옴
        </span>
        <span style={legendItemStyle}>
          <span style={{ ...legendSwatch, border: `1px dashed ${colors.lineStrong}` }} />
          신고 받는 중(최근 두 달)
        </span>
      </div>
    </div>
  );
}

export default EstateCalendarPanel;

const wrapStyle = { display: "flex", flexDirection: "column", gap: "1.15rem" };
const tileGridStyle = (isPhone) => ({
  display: "grid",
  gridTemplateColumns: isPhone ? "repeat(2, minmax(0, 1fr))" : "repeat(4, minmax(0, 1fr))",
  gap: "0.75rem",
});
const panelCardStyle = { ...card, padding: "1.15rem", display: "flex", flexDirection: "column", gap: "0.85rem", minWidth: 0 };
const panelHeadStyle = { display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: "0.4rem" };

const alertListStyle = { display: "flex", flexDirection: "column", gap: "0.5rem" };
const alertRowBase = {
  display: "flex",
  alignItems: "flex-start",
  gap: "0.6rem",
  padding: "0.75rem 0.95rem",
  borderRadius: "10px",
  fontSize: "0.86rem",
  lineHeight: 1.55,
  color: colors.text,
  overflowWrap: "anywhere",
};
const warnRowStyle = { ...alertRowBase, background: colors.warnSoft, border: `1px solid ${colors.warnLine}` };
const dangerRowStyle = { ...alertRowBase, background: colors.dangerSoft, border: `1px solid ${colors.dangerLine}` };
const okBoxStyle = { ...alertRowBase, alignItems: "center", background: colors.okSoft, border: `1px solid ${colors.okLine}` };
const infoRowStyle = { ...alertRowBase, alignItems: "center", background: colors.brandSoft, border: `1px solid ${colors.brandLine}` };
const noteBoxStyle = {
  padding: "1.2rem",
  borderRadius: "10px",
  background: colors.raised,
  border: `1px solid ${colors.line}`,
  color: colors.textSoft,
  fontSize: "0.84rem",
  textAlign: "center",
};
const emptyStyle = { padding: "1.1rem", textAlign: "center", color: colors.textFaint, fontSize: "0.84rem", borderRadius: "10px", background: colors.raised };

const tableWrapStyle = { width: "100%", overflowX: "auto" };
const tableStyle = { width: "100%", borderCollapse: "collapse", minWidth: "720px", fontSize: "0.84rem" };
const thStyle = {
  textAlign: "left",
  padding: "0.55rem 0.7rem",
  color: colors.textFaint,
  fontWeight: 600,
  fontSize: "0.76rem",
  borderBottom: `1px solid ${colors.lineStrong}`,
  whiteSpace: "nowrap",
};
const thRightStyle = { ...thStyle, textAlign: "right" };
const trStyle = { borderBottom: `1px solid ${colors.line}`, cursor: "pointer" };
const tdStyle = { padding: "0.6rem 0.7rem", color: colors.textSoft, whiteSpace: "nowrap" };
const tdStrongStyle = { ...tdStyle, color: colors.text, fontWeight: 600 };
const nameStyle = { color: colors.text, fontWeight: 600 };
const tdRightStyle = { ...tdStyle, textAlign: "right", color: colors.text, fontWeight: 600, fontVariantNumeric: "tabular-nums" };
const cellSubStyle = { color: colors.textFaint, fontSize: "0.76rem", lineHeight: 1.5 };

const cardListStyle = { display: "flex", flexDirection: "column", gap: "0.5rem" };
const tableCardStyle = (active) => ({
  textAlign: "left",
  padding: "0.7rem 0.85rem",
  borderRadius: "10px",
  background: active ? colors.raisedHover : colors.raised,
  border: `1px solid ${active ? colors.brandLine : colors.line}`,
  color: colors.text,
  display: "flex",
  flexDirection: "column",
  gap: "0.3rem",
  cursor: "pointer",
  fontFamily: "inherit",
});
const tableCardHeadStyle = { display: "flex", justifyContent: "space-between", alignItems: "center", gap: "0.5rem" };

const pickerWrapStyle = { display: "flex", flexWrap: "wrap", gap: "0.5rem" };
const segRowStyle = { display: "inline-flex", flexWrap: "wrap", gap: "2px", padding: "3px", borderRadius: "10px", background: colors.raised, border: `1px solid ${colors.line}` };
const segStyle = (active) => ({
  padding: "0.38rem 0.8rem",
  borderRadius: "8px",
  border: "none",
  background: active ? colors.brand : "transparent",
  color: active ? "#fff" : colors.textSoft,
  fontWeight: active ? 700 : 500,
  fontSize: "0.82rem",
  cursor: "pointer",
  fontFamily: "inherit",
});

const detailStyle = { fontSize: "0.8rem", color: colors.textFaint, minHeight: "1.3em" };
const gridWrapStyle = { width: "100%", overflowX: "auto" };
const gridStyle = (isPhone) => ({
  display: "grid",
  gridTemplateColumns: `${isPhone ? "30px" : "48px"} repeat(12, minmax(${isPhone ? "18px" : "44px"}, 1fr))`,
  gap: "3px",
  alignItems: "stretch",
});
const colHeadStyle = { fontSize: "0.72rem", color: colors.textFaint, textAlign: "center", paddingBottom: "2px" };
const rowHeadStyle = { fontSize: "0.74rem", color: colors.textFaint, display: "flex", alignItems: "center", fontVariantNumeric: "tabular-nums" };
const cellBlankStyle = { minHeight: "24px" };
const cellStyle = (flag, bg, active, dark) => ({
  minHeight: "24px",
  padding: "0 2px",
  borderRadius: "4px",
  background: flag === "MISSING" ? colors.dangerSoft : bg,
  border:
    flag === "MISSING"
      ? `2px solid ${colors.danger}`
      : flag === "LOW"
        ? `2px solid ${colors.warn}`
        : flag === "OPEN"
          ? `1px dashed ${colors.lineStrong}`
          : `1px solid ${active ? colors.text : "transparent"}`,
  outline: active ? `1px solid ${colors.text}` : "none",
  color: flag === "MISSING" ? colors.danger : dark ? "#0b1424" : colors.textSoft,
  fontSize: "0.7rem",
  fontWeight: 600,
  fontVariantNumeric: "tabular-nums",
  cursor: "pointer",
  fontFamily: "inherit",
  lineHeight: "20px",
  overflow: "hidden",
  whiteSpace: "nowrap",
});
const legendStyle = { display: "flex", flexWrap: "wrap", gap: "0.4rem 1rem" };
const legendItemStyle = { display: "inline-flex", alignItems: "center", gap: "0.3rem", fontSize: "0.78rem", color: colors.textSoft };
const legendSwatch = { width: "14px", height: "12px", borderRadius: "3px", boxSizing: "border-box", display: "inline-block" };
