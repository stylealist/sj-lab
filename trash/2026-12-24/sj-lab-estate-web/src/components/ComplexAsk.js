import React, { useEffect, useRef, useState } from "react";
import { askComplexes, fetchComplexAskStatus } from "../api";
import { colors, chip, chipOn, hint, input, primaryButton, rowHeight } from "../theme";
import { CONTROL_WIDTH } from "./PinFilter";

/**
 * 단지 묻기(2026-12-24, AI). 지도 오른쪽 "주변시설" 바로 아래(사용자 요청).
 *
 * <p>"초등학교 가깝고 신축인 대단지" 처럼 물으면 <b>지금 고른 탭(아파트 · 오피스텔 · 빌라)의 단지 전체</b>에서
 * 조건에 맞는 곳을 골라 준다. 질문을 조건으로 바꾸는 일은 AI 서버(fast-api-ai)가 이 서버에서 직접 돌리는
 * 문장 임베딩 모델(multilingual-e5-small)로 한다 — "숲세권" → 공원 가까움처럼 적어 두지 않은 말도 알아듣는다.
 * 고르는 재료는 비슷한 단지와 같은 공공 실거래 · 공공시설 자료다(회원 기록은 읽지 않는다).
 *
 * <p><b>무엇으로 알아들었는지를 먼저 보여 준다</b>(조건 · 숫자 · 지역 · 자료가 없어 뺀 것 · 알아듣지 못한 말).
 * 뜻으로 고르는 기능이라 엇나갈 수 있는데, 그 사실을 숨기면 결과를 믿을 수 없다.
 *
 * <p>범위는 기본이 탭 전체(전국)이고, 지도가 보고 있는 시도 · 시군구로 좁힐 수 있다. 질문에 지역 이름이
 * 있으면("강남구 신축") 서버가 그쪽을 따른다.
 *
 * <p>서버가 그 탭을 준비하지 못했으면(모델 파일 없음 · 색인 만드는 중 · 단독다가구) <b>버튼을 그리지 않는다</b>.
 *
 * @param propertyType 지금 탭(apt · offi · villa · rh · sh)
 * @param region 지도가 보고 있는 지역 {sidoCd, sidoNm, sggCd, sggNm}
 * @param onSelect 결과를 누르면 — 헤더 검색에서 고른 것과 같이 단지 상세를 열고 지도를 옮긴다
 */
const EXAMPLES = {
  apt: ["초등학교 가깝고 신축인 대단지", "숲세권 구축 30평대", "10억 이하 갭 작은 곳"],
  offi: ["신축 오피스텔", "버스 타기 편하고 싼 곳", "병원 가까운 소형"],
  villa: ["신축 빌라", "공원 가깝고 싼 곳", "초등학교 가까운 넓은 집"],
};

function askType(propertyType) {
  if (propertyType === "rh") return "villa";
  return propertyType;
}

function ComplexAsk({ propertyType, region, onSelect }) {
  const type = askType(propertyType);
  const [status, setStatus] = useState(null);
  const [open, setOpen] = useState(false);
  const [question, setQuestion] = useState("");
  const [scope, setScope] = useState("all");
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState(null);
  const [error, setError] = useState("");
  const boxRef = useRef(null);
  const seqRef = useRef(0);

  useEffect(() => {
    let alive = true;
    const load = () =>
      fetchComplexAskStatus()
        .then((body) => alive && setStatus(body))
        .catch(() => alive && setStatus(null));
    load();
    // 색인은 서버가 뜬 뒤 2분쯤 걸려 만든다 — 그동안 버튼이 없다가 준비되면 생긴다
    const timer = setInterval(load, 60000);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, []);

  // 탭이 바뀌면 앞 탭의 결과를 지운다(아파트 결과가 오피스텔 탭에 남으면 다른 종류로 읽힌다)
  useEffect(() => {
    seqRef.current += 1;
    setResult(null);
    setError("");
    setBusy(false);
  }, [type]);

  useEffect(() => {
    if (!open) return undefined;
    const onDown = (event) => {
      if (boxRef.current && !boxRef.current.contains(event.target)) setOpen(false);
    };
    const onKey = (event) => {
      if (event.key === "Escape") setOpen(false);
    };
    document.addEventListener("mousedown", onDown);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onDown);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const typeStatus = status && Array.isArray(status.types) ? status.types.find((t) => t.property_type === type) : null;
  if (!typeStatus || !typeStatus.ready) return null;

  const scopes = [{ id: "all", label: `전국 ${typeStatus.label}` }];
  if (region && region.sidoCd && region.sidoNm) scopes.push({ id: "sido", label: region.sidoNm });
  if (region && region.sggCd && region.sggNm) scopes.push({ id: "sgg", label: region.sggNm });
  const scopeNow = scopes.find((s) => s.id === scope) ? scope : "all";

  const ask = (text) => {
    const q = String(text ?? question).trim();
    if (!q || busy) return;
    setQuestion(q);
    setBusy(true);
    setError("");
    const seq = ++seqRef.current;
    askComplexes(type, q, {
      sido: scopeNow === "sido" ? region.sidoCd : undefined,
      sgg: scopeNow === "sgg" ? region.sggCd : undefined,
      limit: 20,
    })
      .then((body) => {
        if (seq !== seqRef.current) return;
        if (!body || body.ready === false) {
          setResult(null);
          setError("단지 자료를 준비하는 중입니다. 잠시 뒤 다시 물어 주세요.");
          return;
        }
        setResult(body);
      })
      .catch((e) => {
        if (seq !== seqRef.current) return;
        setError(e.status === 429 ? "잠시 뒤 다시 물어 주세요(1분에 40번까지)." : e.message || "묻지 못했습니다.");
      })
      .finally(() => seq === seqRef.current && setBusy(false));
  };

  const items = (result && result.items) || [];
  const chips = [];
  if (result) {
    (result.regions || []).forEach((t) => chips.push({ text: t, tone: "region" }));
    // by: "llm" 은 규칙으로 못 읽은 말을 서버의 작은 언어 모델이 읽은 조건이다(2026-12-24). 이름 뒤에 "AI" 를 붙여 가른다.
    (result.understood || []).forEach((u) =>
      chips.push({
        text: u.by === "llm" ? `${u.label} · AI` : u.label,
        tone: "on",
        title: u.by === "llm" ? `"${u.from}" 을(를) 언어 모델이 이 조건으로 읽었습니다` : `"${u.from}" 을(를) 이 조건으로 알아들었습니다`,
      })
    );
    (result.filters || []).forEach((t) => chips.push({ text: t, tone: "on" }));
  }

  return (
    <div style={open ? wrapOpenStyle : wrapStyle} ref={boxRef}>
      <button
        type="button"
        style={result && items.length ? buttonOnStyle : buttonStyle}
        onClick={() => setOpen((prev) => !prev)}
        aria-expanded={open}
        title="원하는 조건을 말로 적으면 이 탭의 단지 전체에서 찾아 줍니다"
      >
        <span style={aiBadgeStyle}>AI</span>
        <span>단지 묻기</span>
      </button>

      {open && (
        <div style={panelStyle} role="dialog" aria-label="단지 묻기">
          <div style={headStyle}>
            <span style={headTitleStyle}>단지 묻기</span>
            <span style={headHintStyle}>{typeStatus.label} {Number(typeStatus.complexes || 0).toLocaleString()}곳에서 찾습니다</span>
          </div>

          <form
            style={formStyle}
            onSubmit={(e) => {
              e.preventDefault();
              ask();
            }}
          >
            <input
              type="search"
              value={question}
              maxLength={100}
              onChange={(e) => setQuestion(e.target.value)}
              placeholder="예: 초등학교 가깝고 신축인 대단지"
              aria-label="원하는 단지 조건"
              style={inputStyle}
            />
            <button type="submit" style={busy || !question.trim() ? askOffStyle : askStyle} disabled={busy || !question.trim()}>
              {busy ? "찾는 중" : "찾기"}
            </button>
          </form>

          {scopes.length > 1 && (
            <div style={rowStyle} role="group" aria-label="찾을 범위">
              <span style={rowLabelStyle}>범위</span>
              {scopes.map((s) => (
                <button key={s.id} type="button" style={s.id === scopeNow ? chipOn : chip} onClick={() => setScope(s.id)} aria-pressed={s.id === scopeNow}>
                  {s.label}
                </button>
              ))}
            </div>
          )}

          {!result && !error && (
            <div style={rowStyle}>
              {(EXAMPLES[type] || EXAMPLES.apt).map((text) => (
                <button key={text} type="button" style={chip} onClick={() => ask(text)} disabled={busy}>
                  {text}
                </button>
              ))}
            </div>
          )}

          {error && <p style={errorStyle}>{error}</p>}

          {result && (
            <div style={understoodStyle}>
              {chips.length > 0 && (
                <div style={chipRowStyle}>
                  <span style={rowLabelStyle}>알아들은 조건</span>
                  {chips.map((c, i) => (
                    <span key={i} style={c.tone === "region" ? regionChipStyle : condChipStyle} title={c.title}>
                      {c.text}
                    </span>
                  ))}
                </div>
              )}
              {/* 자료가 없지만 가까운 자료로 대신 찾은 것(서버가 `instead` 를 붙인다. 예: 공기 질 → 공원 가까움).
                  대신 찾았다는 사실을 숨기면 "공기 좋은 곳" 결과를 공기 자료로 고른 줄 안다. */}
              {(result.unsupported || []).filter((u) => u.instead).map((u, i) => (
                <p key={`instead-${i}`} style={noteLineStyle}>
                  {u.label} 자료는 없어 {u.instead.replace(/ 가까움$/, " 가까운 곳")}으로 대신 찾았습니다.
                </p>
              ))}
              {(result.unsupported || []).some((u) => !u.instead) && (
                <p style={noteLineStyle}>
                  자료가 없어 빼고 찾았습니다:{" "}
                  {result.unsupported
                    .filter((u) => !u.instead)
                    .map((u) => u.label)
                    .join(", ")}
                </p>
              )}
              {result.llm_used && (
                <p style={noteLineStyle}>"· AI" 가 붙은 조건은 규칙으로 못 읽은 말을 언어 모델이 읽은 것입니다.</p>
              )}
              {(result.unknown || []).length > 0 && (
                <p style={noteLineStyle}>알아듣지 못한 말: {result.unknown.map((t) => `"${t}"`).join(", ")}</p>
              )}
              {result.reason === "NOT_UNDERSTOOD" && (
                <p style={emptyStyle}>
                  조건을 알아듣지 못했습니다. 학교 · 공원 · 병원 · 버스정류장 거리, 신축 · 구축, 평형, 가격(10억 이하),
                  대단지, 전세가율처럼 물어 주세요.
                </p>
              )}
              {result.reason === "NO_MATCH" && <p style={emptyStyle}>조건에 맞는 곳이 없습니다. 조건을 줄여 보세요.</p>}
              {result.reason === "NOT_SUPPORTED" && <p style={emptyStyle}>{result.message}</p>}
              {items.length > 0 && (
                <p style={summaryStyle}>
                  {result.scope_label} {Number(result.candidates).toLocaleString()}곳 중 {result.order} {items.length}곳
                </p>
              )}
            </div>
          )}

          {items.length > 0 && (
            <ol style={listStyle}>
              {items.map((item) => (
                <li key={item.apt_seq}>
                  <button
                    type="button"
                    style={itemStyle}
                    onClick={() => {
                      // 창을 닫아 지도와 단지 상세가 보이게 한다. 결과는 남아 있어 다시 열면 그대로다.
                      setOpen(false);
                      if (onSelect) onSelect(item);
                    }}
                    title="단지 상세를 열고 지도를 옮깁니다"
                  >
                    <span style={itemTopStyle}>
                      <span style={rankStyle}>{item.rank}</span>
                      <span style={nameStyle}>{item.apt_nm}</span>
                      <span style={placeStyle}>{[item.sgg_nm, item.umd_nm].filter(Boolean).join(" ")}</span>
                    </span>
                    {item.facts && item.facts.length > 0 && <span style={factsStyle}>{item.facts.join(" · ")}</span>}
                  </button>
                </li>
              ))}
            </ol>
          )}

          <p style={footStyle}>
            AI 가 질문을 조건으로 바꿉니다(낱말 규칙 · multilingual-e5-small, 못 읽은 말은 작은 언어 모델 Qwen3 1.7B, 모두 이 서버에서 계산). 최근 2년 실거래와 공공시설 거리로
            고르며, 거리는 직선거리입니다. 가격을 예측하지 않습니다.
          </p>
        </div>
      )}
    </div>
  );
}

export default ComplexAsk;

const wrapStyle = { position: "relative", display: "flex", justifyContent: "flex-end" };
const wrapOpenStyle = { ...wrapStyle, zIndex: 40 };

// 주변시설 버튼과 같은 꼴 · 같은 폭(한 줄로 서야 한 묶음으로 읽힌다)
const buttonStyle = {
  display: "inline-flex",
  alignItems: "center",
  gap: "0.35rem",
  height: rowHeight,
  width: CONTROL_WIDTH,
  justifyContent: "flex-start",
  boxSizing: "border-box",
  padding: "0 0.75rem",
  borderRadius: "999px",
  border: `1px solid ${colors.line}`,
  background: colors.surface,
  color: colors.textSoft,
  fontSize: "0.82rem",
  fontWeight: 500,
  fontFamily: "inherit",
  cursor: "pointer",
  whiteSpace: "nowrap",
  boxShadow: colors.shadowSoft,
};
const buttonOnStyle = { ...buttonStyle, border: `1px solid ${colors.accent}`, color: colors.accent };

const aiBadgeStyle = {
  display: "inline-flex",
  alignItems: "center",
  justifyContent: "center",
  height: "1.05rem",
  padding: "0 0.3rem",
  borderRadius: "5px",
  background: colors.accentSoft,
  border: `1px solid ${colors.accentSolid}`,
  color: colors.accent,
  fontSize: "0.6rem",
  fontWeight: 800,
  letterSpacing: "0.02em",
};

// 오른쪽 끝을 맞춰 아래로 연다(주변시설과 같은 규칙). 결과 목록이 있어 더 넓고, 길면 안에서 민다.
const panelStyle = {
  position: "absolute",
  top: "calc(100% + 0.5rem)",
  right: 0,
  width: "min(22rem, calc(100vw - 1.5rem))",
  maxHeight: "min(34rem, calc(100vh - 13rem))",
  overflowY: "auto",
  boxSizing: "border-box",
  padding: "0.75rem 0.8rem 0.7rem",
  borderRadius: "12px",
  background: colors.surfaceSolid,
  border: `1px solid ${colors.line}`,
  boxShadow: colors.shadow,
  zIndex: 30,
};

const headStyle = { display: "flex", alignItems: "baseline", gap: "0.5rem", flexWrap: "wrap", marginBottom: "0.55rem" };
const headTitleStyle = { fontSize: "0.86rem", fontWeight: 700, color: colors.text };
const headHintStyle = { ...hint, fontSize: "0.7rem" };

const formStyle = { display: "flex", gap: "0.4rem", minWidth: 0 };
const inputStyle = { ...input, flex: 1, minWidth: 0, height: "2.2rem", padding: "0 0.65rem", fontSize: "0.84rem" };
const askStyle = { ...primaryButton, flexShrink: 0, height: "2.2rem", padding: "0 0.85rem", fontSize: "0.8rem" };
const askOffStyle = { ...askStyle, opacity: 0.55, cursor: "default" };

const rowStyle = { display: "flex", flexWrap: "wrap", alignItems: "center", gap: "0.3rem", marginTop: "0.55rem" };
const rowLabelStyle = { fontSize: "0.68rem", fontWeight: 600, color: colors.textFaint, marginRight: "0.1rem" };

const understoodStyle = { marginTop: "0.6rem" };
const chipRowStyle = { display: "flex", flexWrap: "wrap", alignItems: "center", gap: "0.28rem" };
const condChipStyle = {
  padding: "0.12rem 0.45rem",
  borderRadius: "999px",
  background: colors.accentSoft,
  color: colors.accent,
  fontSize: "0.72rem",
  fontWeight: 600,
};
const regionChipStyle = { ...condChipStyle, background: colors.tealSoft, color: colors.teal };
const noteLineStyle = { ...hint, margin: "0.35rem 0 0", fontSize: "0.7rem", color: colors.warn, overflowWrap: "anywhere" };
const emptyStyle = { ...hint, margin: "0.5rem 0 0", color: colors.textSoft };
const summaryStyle = { ...hint, margin: "0.5rem 0 0", fontSize: "0.7rem" };

const listStyle = { listStyle: "none", margin: "0.45rem 0 0", padding: 0, display: "grid", gap: "0.3rem" };
const itemStyle = {
  display: "block",
  width: "100%",
  textAlign: "left",
  padding: "0.45rem 0.55rem",
  borderRadius: "9px",
  border: `1px solid ${colors.line}`,
  background: colors.raised,
  color: colors.text,
  fontFamily: "inherit",
  cursor: "pointer",
  boxSizing: "border-box",
};
const itemTopStyle = { display: "flex", alignItems: "baseline", gap: "0.4rem", minWidth: 0 };
const rankStyle = { flexShrink: 0, minWidth: "1.1rem", fontSize: "0.72rem", fontWeight: 700, color: colors.accent };
const nameStyle = {
  minWidth: 0,
  overflow: "hidden",
  textOverflow: "ellipsis",
  whiteSpace: "nowrap",
  fontSize: "0.82rem",
  fontWeight: 600,
};
const placeStyle = {
  marginLeft: "auto",
  flexShrink: 0,
  maxWidth: "45%",
  overflow: "hidden",
  textOverflow: "ellipsis",
  whiteSpace: "nowrap",
  fontSize: "0.68rem",
  color: colors.textFaint,
};
const factsStyle = {
  display: "block",
  marginTop: "0.2rem",
  paddingLeft: "1.5rem",
  fontSize: "0.72rem",
  color: colors.textSoft,
  overflowWrap: "anywhere",
};

const errorStyle = {
  margin: "0.55rem 0 0",
  padding: "0.45rem 0.6rem",
  borderRadius: "9px",
  background: colors.dangerSoft,
  border: `1px solid ${colors.dangerLine}`,
  color: colors.danger,
  fontSize: "0.76rem",
};

const footStyle = { ...hint, margin: "0.6rem 0 0", fontSize: "0.66rem" };
