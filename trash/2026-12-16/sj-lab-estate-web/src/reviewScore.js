/**
 * 임장 점수를 중요도로 다시 매기는 계산(2026-12-15).
 *
 * **왜 필요한가** — 비교 창은 교통·학군·소음·관리·주차를 똑같은 무게로 평균 냅니다.
 * 그런데 사람마다 1순위가 다릅니다. 학군이 전부인 사람에게 "학군 2 · 주차 5" 와
 * "학군 5 · 주차 2" 가 **같은 3.5** 로 보이면, 비교하려고 만든 점수가 되레 판단을
 * 흐립니다.
 *
 * **왜 여기 한 곳에 두는가** — 비교 창 · 단지 상세 · 보고서가 같은 식을 저마다 쓰면
 * 언젠가 어긋납니다(단순 평균을 DB 한 곳에서 내는 것과 같은 까닭). 다만 가중 총점은
 * 사람마다 달라 DB 가 낼 수 없어, **화면 쪽의 한 곳**이 이 파일입니다.
 */

/** 중요도를 안 적은 항목은 보통으로 본다(서버의 기본값과 같은 값). */
export const DEFAULT_WEIGHT = 3;

export const WEIGHT_LABELS = {
  1: "상관없음",
  2: "조금",
  3: "보통",
  4: "중요",
  5: "매우 중요",
};

/**
 * 가중 총점. **매긴 항목만 센다** — 안 매긴 항목을 0 으로 치면 적게 매긴 단지가
 * 무조건 낮아져, 다 매긴 단지와 견줄 수 없습니다(평균이 null 을 빼고 내는 것과 같은 규칙).
 *
 * @param review 기록 한 줄(`score_traffic` 같은 칸을 가진 객체)
 * @param weights `{score_traffic: 5, ...}`
 * @param items   쓸 항목 목록(`{key, label}`)
 * @returns 1~5 사이 숫자. 매긴 항목이 없으면 null.
 */
export function weightedScore(review, weights, items) {
  if (!review || !items || items.length === 0) return null;
  let sum = 0;
  let weightSum = 0;
  items.forEach((item) => {
    const score = Number(review[item.key]);
    if (!Number.isFinite(score) || score <= 0) return;
    const raw = weights ? Number(weights[item.key]) : NaN;
    const weight = Number.isFinite(raw) ? raw : DEFAULT_WEIGHT;
    /*
      **중요도 1 도 무게가 있다.** 0 으로 두면 "상관없음" 을 고른 항목이 점수에서
      통째로 빠져, 그 항목만 매긴 단지가 점수 없음이 된다.
    */
    sum += score * weight;
    weightSum += weight;
  });
  if (weightSum === 0) return null;
  return sum / weightSum;
}

/** 중요도를 하나라도 바꿨는지. 전부 보통이면 가중 총점이 평균과 같아 줄을 그리지 않는다. */
export function hasCustomWeight(weights, items) {
  if (!weights || !items) return false;
  return items.some((item) => {
    const raw = Number(weights[item.key]);
    return Number.isFinite(raw) && raw !== DEFAULT_WEIGHT;
  });
}
