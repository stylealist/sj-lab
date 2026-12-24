import React, { useEffect, useRef, useState } from "react";
import { askMyRecords, fetchRecordAskStatus } from "../api";
import { colors, chip, ghostButton, hint, input, primaryButton } from "../theme";
import useIsPhone from "../useIsPhone";

/**
 * 내 기록에 묻기(2026-12-24, 임장 노트 "비교하기").
 *
 * <p>"주차 편하다고 적은 곳이 어디였지?" 처럼 물으면, 내가 남긴 단지 메모 · 임장 한 줄평 · 점수 ·
 * 중개사에게 들은 말 · 본 매물 · 임장 계획 메모 · 사진 설명 중에서 <b>뜻이 가까운 문장</b>을 골라
 * 그 단지와 함께 보여 준다. 계산은 AI 서버(fast-api-ai)가 이 서버에서 직접 돌리는 문장 임베딩
 * 모델(multilingual-e5-small)로 한다 — 유료 AI API 를 쓰지 않는다.
 *
 * <p><b>글을 지어내지 않는다.</b> 보여 주는 문장은 내가 쓴 그대로다. 점수(1~5)는 서버가 "주차 4점,
 * 주차가 편함" 같은 문장으로 바꿔 함께 찾는다. 뜻으로 고르므로 엉뚱한 기록이 섞일 수 있어 그 사실을
 * 칸 아래에 적는다(점수만으로는 맞고 틀림을 가를 기준값을 정할 수 없었다).
 *
 * <p>서버가 준비되지 않았으면(설정 없음 · 모델 파일 없음 · 옛 서버) <b>칸을 그리지 않는다</b> —
 * 비슷한 단지와 같은 규칙이다.
 *
 * @param onSelectComplex 결과의 "단지 보기" — 지도로 넘어가 그 단지 상세를 연다(카드를 누른 것과 같다)
 */
const EXAMPLES = ["주차 편한 곳", "시끄럽다고 적은 곳", "학교 가까운 곳", "중개사가 한 말", "다시 가 보기로 한 곳"];

// 강조할 때 질문 끝의 뜻 없는 말을 뗀다(서버의 STOP_WORDS 와 같은 생각, 화면은 강조에만 쓴다)
const TRAILING = /(어디였지|어디야|어디|였지|었지|했던|적은|곳은|곳|데가|데|은|는|이|가|을|를)$/;

function highlightWords(question) {
  return String(question || "")
    .split(/\s+/)
    .map((w) => w.replace(TRAILING, ""))
    .filter((w) => w.length >= 2)
    .map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
}

function Highlighted({ text, words }) {
  if (!words.length) return text;
  const pattern = new RegExp(`(${words.join("|")})`, "g");
  return String(text)
    .split(pattern)
    .map((part, i) => (i % 2 === 1 ? <mark key={i} style={markStyle}>{part}</mark> : <React.Fragment key={i}>{part}</React.Fragment>));
}

function RecordAsk({ onSelectComplex }) {
  const isPhone = useIsPhone();
  const [ready, setReady] = useState(false);
  const [question, setQuestion] = useState("");
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState(null);
  const [error, setError] = useState("");
  const seqRef = useRef(0);

  useEffect(() => {
    let alive = true;
    fetchRecordAskStatus()
      .then((body) => alive && setReady(Boolean(body && body.ready)))
      .catch(() => alive && setReady(false));
    return () => {
      alive = false;
    };
  }, []);

  if (!ready) return null;

  const ask = (text) => {
    const q = String(text ?? question).trim();
    if (!q || busy) return;
    setQuestion(q);
    setBusy(true);
    setError("");
    const seq = ++seqRef.current;
    askMyRecords(q, 6)
      .then((body) => {
        if (seq !== seqRef.current) return;
        if (body && body.ready === false) {
          setResult(null);
          setError("기록을 찾는 서버가 아직 준비되지 않았습니다. 잠시 뒤 다시 물어 주세요.");
          return;
        }
        setResult(body);
      })
      .catch((e) => seq === seqRef.current && setError(e.message || "묻지 못했습니다."))
      .finally(() => seq === seqRef.current && setBusy(false));
  };

  const items = (result && result.items) || [];
  const words = highlightWords(result && result.question);
  const empty =
    result && items.length === 0
      ? result.reason === "NO_RECORDS"
        ? "아직 남긴 기록이 없습니다. 임장 기록이나 단지 메모를 남기면 여기서 물어볼 수 있습니다."
        : result.message || "맞는 기록을 찾지 못했습니다. 다른 말로 물어보세요."
      : "";

  return (
    <section style={boxStyle} aria-label="내 기록에 묻기">
      <div style={headStyle}>
        <h2 style={titleStyle}>기록에 묻기</h2>
        <span style={badgeStyle}>AI</span>
        {!isPhone && <span style={subStyle}>내가 남긴 메모 · 임장 기록 · 들은 말에서 찾습니다</span>}
      </div>

      <form
        style={isPhone ? formPhoneStyle : formStyle}
        onSubmit={(e) => {
          e.preventDefault();
          ask();
        }}
      >
        <input
          type="search"
          value={question}
          maxLength={200}
          onChange={(e) => setQuestion(e.target.value)}
          placeholder="예: 주차 편하다고 적은 곳이 어디였지?"
          aria-label="기록에 물어볼 말"
          style={inputStyle}
        />
        <button type="submit" style={busy || !question.trim() ? askOffStyle : askStyle} disabled={busy || !question.trim()}>
          {busy ? "찾는 중…" : "묻기"}
        </button>
      </form>

      <div style={exampleRowStyle}>
        {EXAMPLES.map((text) => (
          <button key={text} type="button" style={chip} onClick={() => ask(text)} disabled={busy}>
            {text}
          </button>
        ))}
      </div>

      {error && <p style={errorStyle}>{error}</p>}
      {empty && <p style={emptyStyle}>{empty}</p>}

      {items.length > 0 && (
        <>
          <p style={summaryStyle}>
            기록 {result.record_count}개 중 뜻이 가까운 {items.length}개
            {result.complexes && result.complexes.length > 0 ? ` · 단지 ${result.complexes.length}곳` : ""}
          </p>
          <ol style={listStyle}>
            {items.map((item) => (
              <li key={`${item.rank}-${item.apt_seq}-${item.text}`} style={itemStyle}>
                <div style={itemTopStyle}>
                  <span style={kindStyle}>{item.kind}</span>
                  <span style={aptStyle} title={item.apt_nm}>
                    {item.apt_nm}
                  </span>
                  {item.date && <span style={dateStyle}>{item.date.replace(/-/g, ".")}</span>}
                  {onSelectComplex && (
                    <button
                      type="button"
                      style={openStyle}
                      onClick={() => onSelectComplex(item)}
                      aria-label={`${item.apt_nm} 지도에서 보기`}
                      title="지도에서 이 단지 열기"
                    >
                      지도 ›
                    </button>
                  )}
                </div>
                <p style={textStyle}>
                  <Highlighted text={item.text} words={words} />
                </p>
                {item.context && <p style={contextStyle}>{item.context}</p>}
              </li>
            ))}
          </ol>
        </>
      )}

      <p style={noteStyle}>
        AI 가 이 서버에서 뜻이 가까운 문장을 고릅니다(multilingual-e5-small). 글을 지어내지 않고 내가 쓴 문장을
        그대로 보여 줍니다. 뜻으로 고르므로 엉뚱한 기록이 섞일 수 있습니다.
      </p>
    </section>
  );
}

export default RecordAsk;

const boxStyle = {
  margin: "1rem 0 1.2rem",
  padding: "0.9rem 1rem 0.8rem",
  borderRadius: "12px",
  border: `1px solid ${colors.line}`,
  background: colors.raised,
  minWidth: 0,
};

const headStyle = { display: "flex", alignItems: "center", gap: "0.45rem", flexWrap: "wrap", marginBottom: "0.6rem" };

const titleStyle = {
  margin: 0,
  fontFamily: "Poppins, Inter, sans-serif",
  fontSize: "1rem",
  fontWeight: 700,
  color: colors.text,
};

const badgeStyle = {
  padding: "0.05rem 0.42rem",
  borderRadius: "999px",
  background: colors.accentSoft,
  border: `1px solid ${colors.accentSolid}`,
  color: colors.accent,
  fontSize: "0.68rem",
  fontWeight: 700,
};

const subStyle = { ...hint, marginLeft: "0.2rem" };

const formStyle = { display: "flex", gap: "0.5rem", minWidth: 0 };
const formPhoneStyle = { display: "flex", gap: "0.4rem", minWidth: 0 };

const inputStyle = {
  ...input,
  flex: 1,
  minWidth: 0,
  height: "2.4rem",
  padding: "0 0.75rem",
  fontSize: "0.88rem",
};

const askStyle = { ...primaryButton, flexShrink: 0, padding: "0 1rem", height: "2.4rem", fontSize: "0.85rem" };
const askOffStyle = { ...askStyle, opacity: 0.55, cursor: "default" };

const exampleRowStyle = { display: "flex", flexWrap: "wrap", gap: "0.35rem", marginTop: "0.6rem" };

const summaryStyle = { ...hint, margin: "0.85rem 0 0.4rem" };

const listStyle = { listStyle: "none", margin: 0, padding: 0, display: "grid", gap: "0.45rem" };

const itemStyle = {
  padding: "0.6rem 0.7rem",
  borderRadius: "10px",
  border: `1px solid ${colors.line}`,
  background: colors.surfaceSolid,
  minWidth: 0,
};

const itemTopStyle = { display: "flex", alignItems: "center", gap: "0.45rem", minWidth: 0 };

const kindStyle = {
  flexShrink: 0,
  padding: "0.08rem 0.45rem",
  borderRadius: "6px",
  background: colors.accentSoft,
  color: colors.accent,
  fontSize: "0.7rem",
  fontWeight: 600,
};

const aptStyle = {
  minWidth: 0,
  flex: 1,
  overflow: "hidden",
  textOverflow: "ellipsis",
  whiteSpace: "nowrap",
  fontSize: "0.82rem",
  fontWeight: 600,
  color: colors.text,
};

const dateStyle = { flexShrink: 0, fontSize: "0.72rem", color: colors.textFaint };

const textStyle = {
  margin: "0.4rem 0 0",
  fontSize: "0.88rem",
  lineHeight: 1.55,
  color: colors.text,
  overflowWrap: "anywhere",
};

const markStyle = { background: colors.warnSoft, color: colors.warn, borderRadius: "3px", padding: "0 0.1rem" };

const contextStyle = {
  margin: "0.3rem 0 0",
  fontSize: "0.76rem",
  lineHeight: 1.5,
  color: colors.textFaint,
  overflowWrap: "anywhere",
};

const openStyle = { ...ghostButton, flexShrink: 0, padding: "0.18rem 0.5rem", fontSize: "0.72rem" };

const errorStyle = {
  margin: "0.7rem 0 0",
  padding: "0.5rem 0.7rem",
  borderRadius: "9px",
  background: colors.dangerSoft,
  border: `1px solid ${colors.dangerLine}`,
  color: colors.danger,
  fontSize: "0.8rem",
};

const emptyStyle = { ...hint, margin: "0.8rem 0 0", color: colors.textSoft };

const noteStyle = { ...hint, margin: "0.75rem 0 0", fontSize: "0.7rem" };
