import React, { useEffect, useState } from "react";
import { fetchReviewWeights, saveReviewWeights } from "../api";
import { colors, ghostButton, hint } from "../theme";
import { DEFAULT_WEIGHT, WEIGHT_LABELS, hasCustomWeight } from "../reviewScore";
import { REVIEW_ITEMS } from "./VisitReview";

/**
 * 점수 중요도 — "나에게 무엇이 더 중요한가" 를 항목마다 1~5 로 적는 칸(2026-12-15).
 *
 * <p><b>왜 필요한가</b> — 비교 창은 다섯 항목을 똑같은 무게로 평균 냅니다. 학군이 전부인
 * 사람에게 "학군 2 · 주차 5" 와 "학군 5 · 주차 2" 가 같은 3.5 로 보이면, 비교하려고 만든
 * 점수가 되레 판단을 흐립니다. 중요도를 적어 두면 비교 창에 <b>내 기준 총점</b> 줄이
 * 하나 더 섭니다(평균은 그대로 둡니다).
 *
 * <p><b>항목 목록은 서버가 줍니다.</b> 주차 칸이 없는 DB 에서는 넷뿐인데, 화면이 스스로
 * 목록을 들고 있으면 있지도 않은 항목에 중요도를 매기게 됩니다.
 *
 * <p>표가 없으면 이 칸을 아예 그리지 않습니다(`weightReady`).
 */
function ReviewWeights({ weightReady }) {
  const [keys, setKeys] = useState([]);
  const [weights, setWeights] = useState({});
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [savedAt, setSavedAt] = useState(0);

  useEffect(() => {
    if (!weightReady) return undefined;
    let alive = true;
    setLoading(true);
    fetchReviewWeights()
      .then((data) => {
        if (!alive || !data) return;
        setKeys(Array.isArray(data.keys) ? data.keys : []);
        setWeights(data.weights || {});
      })
      .catch((e) => alive && setError((e && e.message) || "중요도를 불러오지 못했습니다."))
      .finally(() => alive && setLoading(false));
    return () => {
      alive = false;
    };
  }, [weightReady]);

  if (!weightReady) return null;

  const items = REVIEW_ITEMS.filter((item) => keys.includes(item.key));

  /*
    **누르면 바로 저장한다.** 값이 다섯 개뿐이고 되돌리기도 누르면 끝이라, 저장 버튼을
    따로 두면 "눌렀는데 안 바뀌네" 가 생긴다. 저장 중에도 화면은 새 값을 보여 준다.
  */
  const pick = (key, value) => {
    if (saving) return;
    const next = { ...weights, [key]: value };
    setWeights(next);
    setSaving(true);
    setError("");
    saveReviewWeights(next)
      .then((data) => {
        if (data && data.weights) setWeights(data.weights);
        setSavedAt(Date.now());
      })
      .catch((e) => setError((e && e.message) || "저장하지 못했습니다."))
      .finally(() => setSaving(false));
  };

  const custom = hasCustomWeight(weights, items);

  return (
    <div style={boxStyle}>
      <div style={headStyle}>
        <b style={titleStyle}>점수 중요도</b>
        <span style={hintStyle}>
          {custom
            ? "비교 창에 내 기준 총점 줄이 함께 보입니다."
            : "전부 보통이면 지금처럼 평균으로만 비교합니다."}
        </span>
      </div>
      {loading && items.length === 0 ? (
        <div style={hint}>불러오는 중…</div>
      ) : (
        <div style={listStyle}>
          {items.map((item) => (
            <div key={item.key} style={rowStyle}>
              <span style={labelStyle}>{item.label}</span>
              <span style={pickRowStyle}>
                {[1, 2, 3, 4, 5].map((value) => {
                  const on = Number(weights[item.key] || DEFAULT_WEIGHT) === value;
                  return (
                    <button
                      key={value}
                      type="button"
                      style={on ? pickOnStyle : pickStyle}
                      aria-pressed={on}
                      title={WEIGHT_LABELS[value]}
                      onClick={() => pick(item.key, value)}
                    >
                      {value}
                    </button>
                  );
                })}
              </span>
              <span style={valueLabelStyle}>
                {WEIGHT_LABELS[Number(weights[item.key] || DEFAULT_WEIGHT)]}
              </span>
            </div>
          ))}
        </div>
      )}
      {error && <div style={errorStyle}>{error}</div>}
      {!error && savedAt > 0 && <div style={okStyle}>저장했습니다.</div>}
    </div>
  );
}

const boxStyle = {
  padding: "0.7rem 0.8rem",
  borderRadius: "10px",
  border: `1px solid ${colors.line}`,
  background: colors.raised,
  display: "grid",
  gap: "0.5rem",
};
const headStyle = {
  display: "flex",
  alignItems: "baseline",
  flexWrap: "wrap",
  gap: "0.5rem",
};
const titleStyle = { fontSize: "0.86rem", color: colors.text };
const hintStyle = { ...hint, fontSize: "0.72rem" };
const listStyle = { display: "grid", gap: "0.3rem" };
const rowStyle = {
  display: "flex",
  alignItems: "center",
  gap: "0.5rem",
  flexWrap: "wrap",
};
const labelStyle = {
  minWidth: "2.6rem",
  fontSize: "0.76rem",
  fontWeight: 700,
  color: colors.textSoft,
};
const pickRowStyle = { display: "inline-flex", gap: "0.2rem" };
const pickStyle = {
  ...ghostButton,
  width: "1.7rem",
  padding: "0.16rem 0",
  borderRadius: "999px",
  border: `1px solid ${colors.line}`,
  background: "transparent",
  color: colors.textFaint,
  fontSize: "0.72rem",
  fontWeight: 700,
};
const pickOnStyle = {
  ...pickStyle,
  border: `1px solid ${colors.accentBar}`,
  background: colors.accentSoft,
  color: colors.accent,
};
const valueLabelStyle = { fontSize: "0.72rem", color: colors.textFaint };
const errorStyle = { fontSize: "0.74rem", color: colors.danger };
const okStyle = { fontSize: "0.74rem", color: colors.teal };

export default ReviewWeights;
