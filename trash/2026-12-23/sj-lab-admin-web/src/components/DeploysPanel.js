import React from "react";
import { formatNumber } from "../api";
import { badgeStyle, card, colors, ghostButton, hint, sectionTitle } from "../theme";
import useIsPhone from "../useIsPhone";
import { PageHeader, StatTile } from "./ui";

/**
 * 배포 · 가동 현황(2026-12-23, 관리자 후보 4번 "서비스 판 · 가동 시간").
 * GET /admin/deploys 한 번으로 그린다. 서버가 쿠버네티스 API 에서 서비스마다 지금 떠 있는 판(이미지 태그) ·
 * 가동 시간 · 재시작 · 마지막 종료 이유 · 메모리를 읽어 온다. 클러스터 밖(로컬)이면 Eureka 등록 시각만 온다(source=eureka).
 */
const STATUS = {
  OK: { text: "정상", tone: "ok" },
  WARN: { text: "주의", tone: "warn" },
  DANGER: { text: "위험", tone: "danger" },
  OFF: { text: "꺼짐", tone: "neutral" },
};

const ROLLOUT = {
  DONE: "배포 끝남",
  ROLLING: "새 판으로 바꾸는 중",
  STUCK: "배포 멈춤",
  OFF: "대수 0",
};

const EXIT_REASON = {
  OOMKilled: "메모리 한도 넘음(OOMKilled)",
  Error: "오류로 꺼짐(Error)",
  Completed: "스스로 끝남(Completed)",
  ContainerCannotRun: "실행 못 함",
};

function DeploysPanel({ data, loading, error, onRefresh }) {
  const isPhone = useIsPhone();
  const items = (data && data.items) || [];
  const alerts = (data && data.alerts) || [];
  const summary = (data && data.summary) || {};
  const kube = data && data.source === "kubernetes";
  const allReady = summary.pods > 0 && summary.ready_pods === summary.pods;
  // 한도가 있는 서비스끼리만 견준다(한도 없는 DB · Jenkins 까지 더하면 100% 를 넘는다).
  const memPct =
    summary.memory_used_limited_bytes != null && summary.memory_limit_bytes ? summary.memory_used_limited_bytes / summary.memory_limit_bytes : null;
  const noLimit = summary.no_limit || [];

  return (
    <div style={wrapStyle}>
      <PageHeader
        title="배포 · 가동"
        description="서비스마다 지금 떠 있는 판(이미지 태그), 언제 떴는지, 몇 번 다시 시작했는지, 마지막으로 왜 꺼졌는지, 메모리를 한도의 몇 % 쓰는지 봅니다."
        meta={data && data.checked_at ? `확인 시각 ${data.checked_at}${data.namespace ? ` · ${data.namespace}` : ""}` : null}
        actions={
          <button type="button" style={ghostButton} onClick={() => onRefresh(true)} disabled={loading}>
            {loading ? "확인 중..." : "↻ 다시 확인"}
          </button>
        }
      />

      {error && <div style={errorBoxStyle}>{error}</div>}
      {!data && loading && <div style={loadingBoxStyle}>서비스 상태를 읽는 중입니다...</div>}

      {data && (
        <>
          {!kube && data.message && (
            <div style={infoRowStyle}>
              <span style={badgeStyle("neutral")}>Eureka 만</span>
              <span>{data.message}</span>
            </div>
          )}
          {kube && <AlertList alerts={alerts} />}

          <div style={tileGridStyle(isPhone)}>
            <StatTile
              label="준비된 서버"
              value={formatNumber(summary.ready_pods)}
              unit={`/ ${formatNumber(summary.pods)}`}
              sub={`서비스 ${formatNumber(summary.workloads)}개${summary.rolling ? ` · 배포 중 ${summary.rolling}` : ""}${summary.stuck ? ` · 멈춤 ${summary.stuck}` : ""}`}
              tone={allReady ? "ok" : summary.pods ? "danger" : "neutral"}
            />
            <StatTile
              label="마지막으로 뜬 서비스"
              value={summary.latest_start_at ? relativeTime(summary.latest_start_at, data.checked_at) : "-"}
              sub={summary.latest_start_name ? `${summary.latest_start_name} · ${shortTime(summary.latest_start_at)}` : "시각을 모릅니다"}
              tone="accent"
            />
            <StatTile
              label="24시간 안 재시작"
              value={kube ? formatNumber(summary.restarted_recently) : "-"}
              unit={kube ? "개 서비스" : null}
              sub={
                kube
                  ? `메모리 초과 ${formatNumber(summary.oom_recently)} · 누적 ${formatNumber(summary.restarts_total)}회`
                  : "클러스터 안에서만 보입니다"
              }
              tone={!kube ? "neutral" : summary.oom_recently ? "danger" : summary.restarted_recently ? "warn" : "ok"}
            />
            <StatTile
              label="메모리 사용 합계"
              value={kube && summary.memory_used_bytes != null ? formatMi(summary.memory_used_bytes) : "-"}
              sub={
                !kube
                  ? "클러스터 안에서만 보입니다"
                  : !data.metrics_ready
                    ? "metrics-server 가 없어 사용량을 모릅니다"
                    : `${memPct == null ? "" : `한도 대비 ${Math.round(memPct * 100)}%`}${noLimit.length ? `${memPct == null ? "" : " · "}한도 없음 ${noLimit.length}` : ""}`
              }
              tone={memPct == null ? "neutral" : memPct >= 0.85 ? "warn" : "ok"}
            />
          </div>

          <div style={cardGridStyle(isPhone)}>
            {items.map((it) => (
              <WorkloadCard key={`${it.kind}-${it.name}`} item={it} kube={kube} metricsReady={data.metrics_ready} />
            ))}
          </div>
          {items.length === 0 && <div style={loadingBoxStyle}>보이는 서비스가 없습니다.</div>}

          {kube && noLimit.length > 0 && (
            <div style={noteBoxStyle}>
              메모리 한도가 없는 서비스: {noLimit.join(" · ")}. 한도가 없으면 그 서비스가 노드 메모리를 끝없이 쓸 수 있어, 커지면 같은 노드의 다른
              서비스까지 함께 멈춥니다. 사용량을 며칠 지켜본 뒤 차트에 한도를 넣을 것을 권합니다.
            </div>
          )}
          {kube && (
            <div style={noteBoxStyle}>
              판은 Jenkins 가 빌드해 올린 이미지 태그(빌드 번호)입니다. 다시 시작 횟수는 그 서버가 뜬 뒤로 센 값이라, 새 판이 배포되면 0 으로
              돌아갑니다. "메모리 한도 넘음(OOMKilled)" 이 보이면 차트의 메모리 한도를 올리거나 최대 힙을 줄여야 합니다. 둘은 함께 고칩니다.
            </div>
          )}
        </>
      )}
    </div>
  );
}

function AlertList({ alerts }) {
  if (!alerts.length) {
    return (
      <div style={okBoxStyle}>
        <span style={badgeStyle("ok")}>정상</span>
        <span>모든 서비스가 마지막 판으로 떠 있고, 24시간 안에 다시 시작된 서버가 없습니다.</span>
      </div>
    );
  }
  return (
    <div style={alertListStyle}>
      {alerts.map((a, i) => (
        <div key={i} style={a.level === "danger" ? dangerRowStyle : a.level === "warn" ? warnRowStyle : infoRowStyle}>
          <span style={badgeStyle(a.level === "danger" ? "danger" : a.level === "warn" ? "warn" : "neutral")}>
            {a.level === "danger" ? "위험" : a.level === "warn" ? "주의" : "알림"}
          </span>
          <span>{a.message}</span>
        </div>
      ))}
    </div>
  );
}

function WorkloadCard({ item, kube, metricsReady }) {
  const st = STATUS[item.status] || { text: item.status, tone: "neutral" };
  const running = item.running_tags || [];
  const rolling = item.rollout === "ROLLING" || item.rollout === "STUCK";
  const oldTags = running.filter((t) => t !== item.tag);
  const pods = item.pods || [];
  const notes = (item.notes || []).filter(Boolean);
  return (
    <section style={wlCardStyle(st.tone)}>
      <div style={wlHeadStyle}>
        <div style={{ minWidth: 0 }}>
          <div style={wlTitleStyle}>{item.label || item.name}</div>
          <div style={wlSubStyle}>
            {item.name} · {item.kind}
          </div>
        </div>
        <span style={badgeStyle(st.tone)}>{st.text}</span>
      </div>

      {kube && (
        <div style={tagRowStyle}>
          <span style={tagLabelStyle}>판</span>
          {rolling && oldTags.length > 0 && (
            <>
              <span style={tagOldStyle}>{oldTags.join(", ")}</span>
              <span style={{ color: colors.textFaint }}>→</span>
            </>
          )}
          <span style={tagStyle}>{item.tag || "-"}</span>
          {item.image && <span style={imageStyle}>{item.image}</span>}
        </div>
      )}

      {notes.length > 0 && item.status !== "OK" && <div style={messageStyle(st.tone)}>{notes.join(" ")}</div>}

      <dl style={factsStyle}>
        <Fact name="가동 시간" value={formatUptime(item.uptime_sec)} />
        <Fact name="뜬 시각" value={item.started_at ? shortTime(item.started_at) : "-"} />
        <Fact
          name="서버"
          value={`${formatNumber(item.ready_count)} / ${formatNumber(item.replicas != null ? item.replicas : item.pod_count)} 준비`}
          tone={item.ready_count < (item.replicas != null ? item.replicas : item.pod_count) ? "warn" : null}
        />
        {kube ? (
          <>
            <Fact
              name="다시 시작"
              value={`${formatNumber(item.restarts)}회`}
              tone={item.oom_recently ? "danger" : item.restarted_recently ? "warn" : null}
            />
            <Fact
              name="마지막 종료"
              value={item.last_exit_reason ? `${EXIT_REASON[item.last_exit_reason] || item.last_exit_reason}` : "없음"}
              tone={item.last_exit_reason === "OOMKilled" && item.oom_recently ? "danger" : null}
            />
            <Fact name="종료 시각" value={item.last_exit_at ? shortTime(item.last_exit_at) : "-"} />
            <Fact
              name="배포"
              value={ROLLOUT[item.rollout] || "-"}
              tone={item.rollout === "STUCK" ? "danger" : item.rollout === "ROLLING" ? "warn" : null}
            />
            {item.waiting_reason && <Fact name="기다리는 이유" value={item.waiting_reason} tone="danger" />}
          </>
        ) : null}
      </dl>

      {kube && <MemoryMeter item={item} metricsReady={metricsReady} />}

      {(pods.length > 1 || (!kube && pods.length > 0)) && (
        <details style={detailsStyle}>
          <summary style={summaryStyle}>{kube ? `서버 ${pods.length}대 보기` : `인스턴스 ${pods.length}개 보기`}</summary>
          <ul style={podListStyle}>
            {pods.map((p) => (
              <li key={p.name} style={podRowStyle}>
                <span style={podNameStyle} title={p.name}>
                  {p.name}
                </span>
                <span style={hint}>
                  {[
                    p.tag ? `판 ${p.tag}` : null,
                    p.ready ? formatUptime(p.uptime_sec) : p.waiting_reason || p.phase,
                    kube ? `재시작 ${formatNumber(p.restarts)}` : null,
                    p.node || null,
                  ]
                    .filter(Boolean)
                    .join(" · ")}
                </span>
              </li>
            ))}
          </ul>
        </details>
      )}
    </section>
  );
}

function MemoryMeter({ item, metricsReady }) {
  const used = item.memory_used_bytes;
  const limit = item.memory_limit_bytes;
  const pct = used != null && limit ? used / limit : null;
  const tone = pct == null ? "neutral" : pct >= 0.95 ? "danger" : pct >= 0.85 ? "warn" : "ok";
  const barColor = tone === "danger" ? colors.danger : tone === "warn" ? colors.warn : tone === "ok" ? colors.ok : colors.neutralBar;
  let text;
  if (!limit) text = used != null ? `${formatMi(used)} 사용 · 한도 없음` : "한도 없음";
  else if (used == null) text = `사용량 모름 · 한도 ${formatMi(limit)}${metricsReady ? "" : " (metrics-server 없음)"}`;
  else text = `${formatMi(used)} / ${formatMi(limit)} (${Math.round(pct * 100)}%)`;
  return (
    <div style={meterWrapStyle}>
      <div style={meterHeadStyle}>
        <span style={factNameStyle}>메모리</span>
        <span
          style={{
            ...meterTextStyle,
            color: !limit ? colors.warn : colors.textSoft,
          }}
        >
          {text}
        </span>
      </div>
      <div style={meterTrackStyle} role="img" aria-label={`메모리 ${text}`}>
        {pct != null && (
          <div
            style={{
              ...meterFillStyle,
              width: `${Math.min(100, Math.max(2, pct * 100))}%`,
              background: barColor,
            }}
          />
        )}
      </div>
    </div>
  );
}

function Fact({ name, value, tone }) {
  return (
    <div style={factStyle}>
      <dt style={factNameStyle}>{name}</dt>
      <dd
        style={{
          ...factValueStyle,
          color: tone === "danger" ? colors.danger : tone === "warn" ? colors.warn : tone === "ok" ? colors.ok : colors.text,
        }}
      >
        {value}
      </dd>
    </div>
  );
}

/** 바이트 → "300Mi" · "1.1Gi"(차트에 적는 단위와 같게) */
export function formatMi(bytes) {
  const n = Number(bytes);
  if (bytes == null || !Number.isFinite(n)) return "-";
  const mi = n / 1048576;
  if (mi >= 1024) return `${(mi / 1024).toFixed(1)}Gi`;
  return `${Math.round(mi)}Mi`;
}

/** 초 → "3일 4시간" · "5시간 12분" · "12분" */
export function formatUptime(sec) {
  const n = Number(sec);
  if (sec == null || !Number.isFinite(n)) return "-";
  const min = Math.floor(n / 60);
  if (min < 1) return "1분 안";
  if (min < 60) return `${min}분`;
  const h = Math.floor(min / 60);
  if (h < 24) return `${h}시간 ${min % 60}분`;
  return `${Math.floor(h / 24)}일 ${h % 24}시간`;
}

/** "2026-12-23 09:15:00" → "12-23 09:15" */
function shortTime(s) {
  return s && s.length >= 16 ? s.slice(5, 16) : s;
}

function relativeTime(at, now) {
  const a = Date.parse(String(at).replace(" ", "T"));
  const b = now ? Date.parse(String(now).replace(" ", "T")) : Date.now();
  if (Number.isNaN(a) || Number.isNaN(b)) return "";
  const min = Math.max(0, Math.round((b - a) / 60000));
  if (min < 60) return `${min}분 전`;
  const h = Math.floor(min / 60);
  if (h < 48) return `${h}시간 전`;
  return `${Math.floor(h / 24)}일 전`;
}

export default DeploysPanel;

const wrapStyle = { display: "flex", flexDirection: "column", gap: "1.15rem" };

const tileGridStyle = (isPhone) => ({
  display: "grid",
  gridTemplateColumns: isPhone ? "repeat(2, minmax(0, 1fr))" : "repeat(4, minmax(0, 1fr))",
  gap: "0.75rem",
});

const cardGridStyle = (isPhone) => ({
  display: "grid",
  gridTemplateColumns: isPhone ? "minmax(0, 1fr)" : "repeat(auto-fill, minmax(300px, 1fr))",
  gap: "0.9rem",
  alignItems: "stretch",
});

const toneLine = (tone) => (tone === "danger" ? colors.danger : tone === "warn" ? colors.warn : tone === "ok" ? colors.ok : colors.lineStrong);

const wlCardStyle = (tone) => ({
  ...card,
  padding: "1.05rem 1.1rem",
  display: "flex",
  flexDirection: "column",
  gap: "0.7rem",
  minWidth: 0,
  borderTop: `3px solid ${toneLine(tone)}`,
});

const wlHeadStyle = {
  display: "flex",
  justifyContent: "space-between",
  alignItems: "flex-start",
  gap: "0.5rem",
};
const wlTitleStyle = { ...sectionTitle, margin: 0 };
const wlSubStyle = {
  fontSize: "0.74rem",
  color: colors.textFaint,
  marginTop: "0.15rem",
  overflowWrap: "anywhere",
};

const tagRowStyle = {
  display: "flex",
  alignItems: "center",
  flexWrap: "wrap",
  gap: "0.4rem",
};
const tagLabelStyle = { fontSize: "0.72rem", color: colors.textFaint };
const tagStyle = {
  fontSize: "0.95rem",
  fontWeight: 700,
  fontVariantNumeric: "tabular-nums",
  padding: "0.1rem 0.55rem",
  borderRadius: "6px",
  background: colors.brandSoft,
  border: `1px solid ${colors.brandLine}`,
  color: colors.brandLight,
};
const tagOldStyle = {
  ...tagStyle,
  fontWeight: 500,
  background: colors.raised,
  border: `1px solid ${colors.line}`,
  color: colors.textFaint,
};
const imageStyle = {
  fontSize: "0.74rem",
  color: colors.textFaint,
  overflowWrap: "anywhere",
};

const messageStyle = (tone) => ({
  padding: "0.55rem 0.75rem",
  borderRadius: "8px",
  fontSize: "0.8rem",
  lineHeight: 1.55,
  color: colors.text,
  background: tone === "danger" ? colors.dangerSoft : tone === "warn" ? colors.warnSoft : colors.raised,
  border: `1px solid ${tone === "danger" ? colors.dangerLine : tone === "warn" ? colors.warnLine : colors.line}`,
});

const factsStyle = {
  display: "grid",
  gridTemplateColumns: "repeat(2, minmax(0, 1fr))",
  gap: "0.55rem 0.8rem",
  margin: 0,
};
const factStyle = {
  display: "flex",
  flexDirection: "column",
  gap: "0.1rem",
  minWidth: 0,
};
const factNameStyle = { fontSize: "0.72rem", color: colors.textFaint };
const factValueStyle = {
  margin: 0,
  fontSize: "0.84rem",
  fontWeight: 600,
  fontVariantNumeric: "tabular-nums",
  overflowWrap: "anywhere",
};

// 메모리 막대는 카드 아래쪽에 붙여, 높이를 맞춘 카드끼리 같은 자리에 오게 한다.
const meterWrapStyle = {
  display: "flex",
  flexDirection: "column",
  gap: "0.3rem",
  marginTop: "auto",
};
const meterHeadStyle = {
  display: "flex",
  justifyContent: "space-between",
  alignItems: "baseline",
  gap: "0.5rem",
  flexWrap: "wrap",
};
const meterTextStyle = {
  fontSize: "0.78rem",
  fontVariantNumeric: "tabular-nums",
};
const meterTrackStyle = {
  height: "8px",
  borderRadius: "999px",
  background: colors.raised,
  border: `1px solid ${colors.line}`,
  overflow: "hidden",
};
const meterFillStyle = { height: "100%", borderRadius: "999px" };

const detailsStyle = { fontSize: "0.8rem" };
const summaryStyle = {
  cursor: "pointer",
  color: colors.accent,
  fontSize: "0.78rem",
};
const podListStyle = {
  listStyle: "none",
  margin: "0.45rem 0 0",
  padding: 0,
  display: "flex",
  flexDirection: "column",
  gap: "0.35rem",
};
const podRowStyle = {
  display: "flex",
  flexDirection: "column",
  gap: "0.05rem",
  padding: "0.4rem 0.55rem",
  borderRadius: "8px",
  background: colors.raised,
  minWidth: 0,
};
const podNameStyle = {
  fontSize: "0.78rem",
  color: colors.textSoft,
  overflowWrap: "anywhere",
};

const alertListStyle = {
  display: "flex",
  flexDirection: "column",
  gap: "0.5rem",
};
const alertRowBase = {
  display: "flex",
  alignItems: "flex-start",
  gap: "0.6rem",
  padding: "0.75rem 0.95rem",
  borderRadius: "10px",
  fontSize: "0.86rem",
  lineHeight: 1.55,
  color: colors.text,
};
const warnRowStyle = {
  ...alertRowBase,
  background: colors.warnSoft,
  border: `1px solid ${colors.warnLine}`,
};
const dangerRowStyle = {
  ...alertRowBase,
  background: colors.dangerSoft,
  border: `1px solid ${colors.dangerLine}`,
};
const infoRowStyle = {
  ...alertRowBase,
  background: colors.raised,
  border: `1px solid ${colors.line}`,
};
const okBoxStyle = {
  ...alertRowBase,
  alignItems: "center",
  background: colors.okSoft,
  border: `1px solid ${colors.okLine}`,
};

const noteBoxStyle = {
  padding: "0.7rem 0.9rem",
  borderRadius: "10px",
  background: colors.raised,
  border: `1px solid ${colors.line}`,
  color: colors.textSoft,
  fontSize: "0.8rem",
  lineHeight: 1.6,
};

const errorBoxStyle = {
  ...alertRowBase,
  background: colors.dangerSoft,
  border: `1px solid ${colors.dangerLine}`,
};
const loadingBoxStyle = {
  ...noteBoxStyle,
  textAlign: "center",
  padding: "1.4rem",
};
