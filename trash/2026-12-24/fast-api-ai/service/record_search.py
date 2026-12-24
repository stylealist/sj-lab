# service/record_search.py
"""
내 기록에 묻기(2026-12-24, 임장 노트 "비교하기").

"지난달 본 곳 중 주차 좋다고 적은 데가 어디였지?" 같은 질문에, 로그인한 사람이 남긴 기록
(단지 메모 · 임장 한 줄평 · 점수 · 중개사에게 들은 말 · 본 매물 · 임장 계획 메모 · 사진 설명)에서
뜻이 가까운 문장을 찾아 **근거 문장과 함께** 돌려준다. RAG 의 "찾기(retrieval)" 부분이다.

- **유료 AI API 를 쓰지 않는다**(사용자 지정). 문장 임베딩 모델 multilingual-e5-small 을 8비트 ONNX 로
  이 서버에서 직접 돌린다(onnxruntime). 모델 파일은 `scripts/fetch_model.py` 가 받는다.
- **글을 지어내지 않는다.** 답은 사용자가 쓴 문장 그대로이고, 위에 붙는 한 줄도 찾은 결과를 세어 만든
  틀 문장이다. 작은 LLM 으로 답을 쓰는 일(C7)은 메모리를 따로 재고 나서 한다.
- **회원 기록은 남의 것이 섞이면 안 된다.** 모든 질의에 `username = %(u)s` 를 건다. 질문 · 기록 내용은
  로그에 찍지 않는다. 기억해 두는 것은 문장의 해시 → 벡터뿐이다(글은 남기지 않는다).
- 점수(1~5)는 숫자라 뜻으로 찾을 수 없다. 그래서 "주차 5점, 주차가 아주 편함" 같은 문장으로 바꿔 함께
  찾는다 — "주차 좋은 곳" 이 점수로도 걸린다. 소음은 조용할수록 높은 점수다(임장 기록 화면과 같다).
- 모델은 **처음 질문이 올 때** 올린다(약 1초, 메모리 약 175MB). 비슷한 단지 색인만 쓰는 동안에는
  메모리를 쓰지 않는다.
"""
import hashlib
import logging
import re
import threading
import time
from collections import OrderedDict, deque
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np

from core.config import settings
from db.connection import connect, db_configured

logger = logging.getLogger("uvicorn")

KST = timezone(timedelta(hours=9))
MODEL_NAME = "multilingual-e5-small (8비트 ONNX)"
MAX_TOKENS = 256          # 문장 하나에서 읽는 토큰 수(넘으면 자른다)
BATCH = 16                # 한 번에 벡터로 바꾸는 문장 수
VECTOR_CACHE_MAX = 20000  # 문장 해시 → 벡터(384 × 4바이트) 기억 상한, 약 30MB
ROWS_MAX = 500            # 기록 종류마다 읽는 줄 상한
QUESTION_MAX = 200
LIMIT_DEFAULT = 6
LIMIT_MAX = 20
# 가장 가까운 문장과 이만큼 넘게 떨어지면 결과에서 뺀다. e5 는 점수가 0.75 ~ 0.9 사이에 몰려 있어
# 절대값보다 "가장 가까운 것과의 차이" 가 더 믿을 만하다(로컬 실측으로 정함).
SCORE_GAP = 0.06
LEXICAL_WEIGHT = 0.12     # 질문과 글자 두 개짜리 조각이 겹치는 만큼 더하는 점수
PER_MINUTE = 30           # 한 사람이 1분에 물을 수 있는 수
# 좋음 ↔ 나쁨 방향 보정. 임베딩은 "주차 편한 곳" 과 "주차가 불편함" 을 거의 같게 본다(같은 낱말이 겹친다).
# 그래서 같은 모델로 "좋다 · 편하다" 와 "나쁘다 · 불편하다" 의 차이 방향을 만들어 두고, 질문과 기록이
# 같은 쪽이면 조금 올리고 반대쪽이면 조금 내린다. 사람이 적은 낱말 목록이 아니라 모델이 잰 방향이다.
# 로컬 실측: 좋은 기록 +0.07 ~ +0.14, 나쁜 기록 -0.06 ~ +0.04 → 기록 쪽은 0.05 를 가운데로 본다.
POLARITY_POSITIVE = ["좋은 점", "만족스럽다", "편하다", "좋다"]
POLARITY_NEGATIVE = ["나쁜 점", "불만스럽다", "불편하다", "나쁘다"]
POLARITY_WEIGHT = 3.0
POLARITY_CENTER = 0.05
POLARITY_MIN_QUERY = 0.03  # 질문 방향이 이보다 약하면(가격 · 위치처럼 좋고 나쁨이 없는 질문) 보정하지 않는다

SCORE_ITEMS = [
    # (칸, 이름, 점수별 문장) — 1점부터 5점까지
    ("score_traffic", "교통", ["교통이 아주 불편함", "교통이 불편함", "교통은 보통", "교통이 편함", "교통이 아주 편함"]),
    ("score_school", "학군", ["학군이 아주 나쁨", "학군이 나쁨", "학군은 보통", "학군이 좋음", "학군이 아주 좋음"]),
    ("score_quiet", "소음", ["아주 시끄러움, 소음이 심함", "시끄러운 편", "소음은 보통", "조용한 편", "아주 조용함, 소음이 거의 없음"]),
    ("score_manage", "관리", ["관리가 아주 안 됨", "관리가 잘 안 됨", "관리는 보통", "관리가 잘 됨", "관리가 아주 잘 됨"]),
    ("score_parking", "주차", ["주차가 아주 불편함", "주차가 불편함", "주차는 보통", "주차가 편함", "주차가 아주 편함"]),
]

# 질문에서 뜻이 없는 말. 글자 조각 겹침을 셀 때만 뺀다(임베딩에는 질문을 그대로 넣는다).
STOP_WORDS = ["어디였지", "어디야", "어디", "였지", "었지", "했던", "적은", "말한", "있는", "있던", "곳은", "곳", "데가", "데", "단지", "알려줘", "찾아줘", "뭐였지", "중에", "중"]

MEANINGFUL = re.compile(r"[가-힣A-Za-z]")
SPLIT_PATTERN = re.compile(r"[\n\r]+|(?<=[.!?。])\s+|(?<=다\.)|[·;]\s*")


def _now_kst() -> datetime:
    return datetime.now(KST)


def _model_dir() -> Path:
    if settings.RECORD_MODEL_DIR:
        return Path(settings.RECORD_MODEL_DIR)
    return Path(__file__).resolve().parent.parent / "models" / "e5"


class Embedder:
    """문장 → 384차원 단위 벡터. 처음 쓸 때 모델을 올린다."""

    MODEL_FILE = "model_quantized.onnx"
    SP_FILE = "sentencepiece.bpe.model"

    def __init__(self):
        self._lock = threading.Lock()
        self._session = None
        self._sp = None
        self._needs_type_ids = False
        self._polarity = None  # (기록 쪽 방향, 질문 쪽 방향)
        self.loaded_at = None
        self.load_error = None

    def files_present(self) -> bool:
        base = _model_dir()
        return (base / self.MODEL_FILE).is_file() and (base / self.SP_FILE).is_file()

    @property
    def loaded(self) -> bool:
        return self._session is not None

    def _load(self):
        with self._lock:
            if self._session is not None:
                return
            import onnxruntime as ort
            import sentencepiece as spm

            base = _model_dir()
            options = ort.SessionOptions()
            # 한 요청이 CPU 를 다 쓰지 않게 하나만 쓴다. 메모리 덩어리 미리 잡기(arena)도 끈다 —
            # 켜 두면 배치를 키울 때마다 늘어난 메모리를 돌려주지 않는다(로컬 실측 459MB → 543MB).
            options.intra_op_num_threads = 1
            options.inter_op_num_threads = 1
            options.enable_cpu_mem_arena = False
            options.enable_mem_pattern = False
            options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_BASIC
            session = ort.InferenceSession(str(base / self.MODEL_FILE), options, providers=["CPUExecutionProvider"])
            self._needs_type_ids = "token_type_ids" in [i.name for i in session.get_inputs()]
            self._sp = spm.SentencePieceProcessor(model_file=str(base / self.SP_FILE))
            self._session = session
            self.loaded_at = _now_kst()
            self.load_error = None
            logger.info("내 기록에 묻기: 임베딩 모델을 올렸습니다(%s)", MODEL_NAME)

    def _ids(self, text: str) -> list[int]:
        # XLM-R 규칙: <s>=0 <pad>=1 </s>=2 <unk>=3, 나머지는 sentencepiece 번호 + 1
        pieces = [i + 1 if i != 0 else 3 for i in self._sp.encode(text)]
        return [0] + pieces[: MAX_TOKENS - 2] + [2]

    def polarity(self) -> tuple[np.ndarray, np.ndarray]:
        """좋음 ↔ 나쁨 방향(단위 벡터). 기록(passage)과 질문(query)은 앞말이 달라 따로 만든다."""
        if self._polarity is None:
            axes = []
            for is_query in (False, True):
                diff = self.embed(POLARITY_POSITIVE, is_query).mean(axis=0) - self.embed(POLARITY_NEGATIVE, is_query).mean(axis=0)
                axes.append(diff / np.linalg.norm(diff))
            self._polarity = (axes[0], axes[1])
        return self._polarity

    def embed(self, texts: list[str], is_query: bool) -> np.ndarray:
        if not texts:
            return np.zeros((0, 384), dtype=np.float32)
        self._load()
        prefix = "query: " if is_query else "passage: "
        out = []
        for start in range(0, len(texts), BATCH):
            chunk = [self._ids(prefix + t) for t in texts[start:start + BATCH]]
            width = max(len(ids) for ids in chunk)
            input_ids = np.ones((len(chunk), width), dtype=np.int64)
            mask = np.zeros((len(chunk), width), dtype=np.int64)
            for row, ids in enumerate(chunk):
                input_ids[row, : len(ids)] = ids
                mask[row, : len(ids)] = 1
            feeds = {"input_ids": input_ids, "attention_mask": mask}
            if self._needs_type_ids:
                feeds["token_type_ids"] = np.zeros_like(input_ids)
            hidden = self._session.run(None, feeds)[0]
            weight = mask[..., None].astype(np.float32)
            vectors = (hidden * weight).sum(axis=1) / np.clip(weight.sum(axis=1), 1e-9, None)
            vectors /= np.clip(np.linalg.norm(vectors, axis=1, keepdims=True), 1e-9, None)
            out.append(vectors.astype(np.float32))
        return np.vstack(out)


def _format_manwon(value) -> str:
    try:
        amount = int(value)
    except (TypeError, ValueError):
        return ""
    if amount <= 0:
        return ""
    eok, rest = divmod(amount, 10000)
    if eok and rest:
        return f"{eok}억 {rest:,}만"
    if eok:
        return f"{eok}억"
    return f"{rest:,}만"


def _sentences(text: str) -> list[str]:
    """글을 문장으로 나눈다. 너무 짧은 조각(한 글자)은 버린다."""
    parts = [p.strip(" -•\t") for p in SPLIT_PATTERN.split(text or "")]
    return [p for p in parts if p and len(p) >= 2]


def _bigrams(text: str) -> set[str]:
    compact = re.sub(r"[^0-9A-Za-z가-힣]", "", text or "").lower()
    return {compact[i:i + 2] for i in range(len(compact) - 1)}


def _question_bigrams(question: str) -> set[str]:
    words = []
    for word in re.split(r"\s+", question or ""):
        for stop in STOP_WORDS:
            if word.endswith(stop) and len(word) > len(stop):
                word = word[: -len(stop)]
                break
            if word == stop:
                word = ""
                break
        if word:
            words.append(word)
    return _bigrams(" ".join(words))


def _property_type(seq: str, given: str | None) -> str:
    if given in ("apt", "offi", "villa"):
        return given
    if "-O" in seq:
        return "offi"
    if "-R" in seq or "-S" in seq:
        return "villa"
    return "apt"


def _ymd(value) -> str:
    if value is None:
        return ""
    try:
        return value.strftime("%Y-%m-%d")
    except AttributeError:
        return str(value)[:10]


class RecordSearch:
    def __init__(self):
        self.embedder = Embedder()
        self._vectors: OrderedDict[str, np.ndarray] = OrderedDict()
        self._vector_lock = threading.Lock()
        self._stats_lock = threading.Lock()
        self._day = ""
        self._questions_today = 0
        self._total_ms_today = 0
        self._last_question_at = None
        self._recent: dict[str, deque] = {}

    # ---------- 상태 ----------
    def status(self) -> dict:
        configured = db_configured()
        files = self.embedder.files_present()
        if not configured:
            reason = "NOT_CONFIGURED"
        elif not files:
            reason = "MODEL_MISSING"
        elif self.embedder.load_error:
            reason = "LOAD_FAILED"
        else:
            reason = "READY"
        with self._stats_lock:
            self._roll_day()
            asked = self._questions_today
            avg = round(self._total_ms_today / asked) if asked else None
            last = self._last_question_at
        return {
            "ready": reason == "READY",
            "reason": reason,
            "model": MODEL_NAME,
            "model_loaded": self.embedder.loaded,
            "loaded_at": self.embedder.loaded_at.strftime("%Y-%m-%d %H:%M:%S") if self.embedder.loaded_at else None,
            "cached_vectors": len(self._vectors),
            "questions_today": asked,
            "avg_ms_today": avg,
            "last_question_at": last.strftime("%Y-%m-%d %H:%M:%S") if last else None,
        }

    def _roll_day(self):
        today = _now_kst().strftime("%Y-%m-%d")
        if today != self._day:
            self._day = today
            self._questions_today = 0
            self._total_ms_today = 0

    def _allow(self, username: str) -> bool:
        now = time.monotonic()
        with self._stats_lock:
            stamps = self._recent.setdefault(username, deque())
            while stamps and now - stamps[0] > 60:
                stamps.popleft()
            if len(stamps) >= PER_MINUTE:
                return False
            stamps.append(now)
            if len(self._recent) > 2000:
                self._recent = {k: v for k, v in self._recent.items() if v and now - v[-1] <= 60}
            return True

    # ---------- 기록 읽기 ----------
    @staticmethod
    def _rows(conn, sql: str, params: dict) -> list[dict]:
        """표나 칸이 없으면(아직 스크립트를 안 돌린 DB) 그 종류만 빼고 넘어간다."""
        try:
            with conn.cursor() as cur:
                cur.execute(sql, params)
                names = [d.name for d in cur.description]
                return [dict(zip(names, row)) for row in cur.fetchall()]
        except Exception as error:  # noqa: BLE001
            logger.info("내 기록에 묻기: 기록 한 종류를 건너뜀(%s)", type(error).__name__)
            return []

    def _load_records(self, username: str) -> tuple[list[dict], dict]:
        p = {"u": username, "n": ROWS_MAX}
        chunks: list[dict] = []
        with connect(statement_timeout_ms=10000) as conn:
            notes = self._rows(conn, """
                select apt_seq, property_type, note, coalesce(update_at, reg_date) as at
                  from member.estate_note where username = %(u)s and coalesce(note, '') <> ''
                 order by at desc nulls last limit %(n)s""", p)
            reviews = self._rows(conn, """
                select apt_seq, property_type, score_traffic, score_school, score_quiet, score_manage, score_parking,
                       visit_date, remark, agent_memo, coalesce(update_at, reg_date) as at
                  from member.estate_review where username = %(u)s
                 order by at desc nulls last limit %(n)s""", p) or self._rows(conn, """
                select apt_seq, property_type, score_traffic, score_school, score_quiet, score_manage,
                       visit_date, remark, coalesce(update_at, reg_date) as at
                  from member.estate_review where username = %(u)s
                 order by at desc nulls last limit %(n)s""", p)
            listings = self._rows(conn, """
                select listing_id, apt_seq, asking_price, asking_pyeong, dong, floor_info, agent_nm, agent_memo,
                       coalesce(update_at, reg_date) as at
                  from member.estate_review_listing where username = %(u)s
                 order by apt_seq, sort_no limit %(n)s""", p)
            plans = self._rows(conn, """
                select plan_id, apt_seq, property_type, plan_date, plan_time, plan_status, memo
                  from member.estate_visit_plan where username = %(u)s and coalesce(memo, '') <> ''
                 order by plan_date desc limit %(n)s""", p)
            files = self._rows(conn, """
                select file_id, apt_seq, kind, caption, reg_date as at
                  from member.estate_review_file
                 where username = %(u)s and use_yn = 'y' and coalesce(caption, '') <> ''
                 order by reg_date desc limit %(n)s""", p)

            def add(source, label, row, text, date, ref=None, context=None, polarity=0):
                text = (text or "").strip()
                # 완성된 글자가 두 자 넘게 없으면(자모만 친 "ㄹㄹ" · 숫자만) 뜻을 잴 수 없어 뺀다.
                # 이런 조각은 어떤 질문과도 비슷하게 재어져 결과 앞자리를 차지한다(실제 기록에서 확인).
                if len(MEANINGFUL.findall(text)) < 2:
                    return
                chunks.append({
                    "source": source,
                    "kind": label,
                    "apt_seq": row["apt_seq"],
                    "property_type": row.get("property_type"),
                    "text": text[:300],
                    "context": (context or "").strip()[:300] or None,
                    "date": date,
                    "ref": ref,
                    # 벡터로 바꿀 글에는 기록 종류를 앞에 붙인다 — "중개사가 한 말" · "사진에 적은 것" 처럼
                    # 종류를 묻는 질문이 그 종류의 기록에 걸리게 한다.
                    "embed": f"{label}: {text[:300]}",
                    # 점수 기록은 좋고 나쁨이 숫자로 정해져 있다(+1 = 4~5점, -1 = 1~2점)
                    "polarity": polarity,
                })

            for row in notes:
                parts = _sentences(row["note"])
                for part in parts:
                    add("note", "단지 메모", row, part, _ymd(row["at"]), context=row["note"] if len(parts) > 1 else None)
            for row in reviews:
                day = _ymd(row.get("visit_date")) or _ymd(row.get("at"))
                for part in _sentences(row.get("remark")):
                    add("review", "임장 한 줄평", row, part, day, context=row.get("remark"))
                for part in _sentences(row.get("agent_memo")):
                    add("agent", "중개사에게 들은 말", row, part, day, context=row.get("agent_memo"))
                for column, name, phrases in SCORE_ITEMS:
                    score = row.get(column)
                    if score and 1 <= int(score) <= 5:
                        s = int(score)
                        add("score", "임장 점수", row, f"{name} {s}점, {phrases[s - 1]}", day,
                            polarity=1 if s >= 4 else (-1 if s <= 2 else 0))
            for row in listings:
                bits = []
                if row.get("asking_pyeong"):
                    bits.append(f"{row['asking_pyeong']}평")
                price = _format_manwon(row.get("asking_price"))
                if price:
                    bits.append(f"호가 {price}")
                place = " ".join(x for x in [f"{row['dong']}동" if row.get("dong") else "", row.get("floor_info") or ""] if x)
                if place:
                    bits.append(place)
                if row.get("agent_nm"):
                    bits.append(row["agent_nm"])
                summary = " · ".join(bits)
                if summary:
                    add("listing", "본 매물", row, f"매물 {summary}", _ymd(row.get("at")), ref=row["listing_id"])
                for part in _sentences(row.get("agent_memo")):
                    add("listing", "본 매물 메모", row, part, _ymd(row.get("at")), ref=row["listing_id"],
                        context=summary or None)
            for row in plans:
                for part in _sentences(row.get("memo")):
                    add("plan", "임장 계획 메모", row, part, _ymd(row.get("plan_date")), ref=row["plan_id"],
                        context=row.get("memo"))
            for row in files:
                label = "동영상 설명" if (row.get("kind") or "").upper() == "VIDEO" else "사진 설명"
                add("file", label, row, row.get("caption"), _ymd(row.get("at")), ref=row["file_id"])

            places = self._load_places(conn, username, {c["apt_seq"] for c in chunks})
        return chunks, places

    def _load_places(self, conn, username: str, seqs: set[str]) -> dict:
        """단지 이름 · 지역 · 좌표. 관심 · 최근 본 단지 이름을 먼저 쓰고 좌표는 단지 표에서 가져온다."""
        if not seqs:
            return {}
        keys = sorted(seqs)
        places: dict[str, dict] = {k: {} for k in keys}
        for row in self._rows(conn, """
                select apt_seq, apt_nm, sgg_cd, umd_nm from member.estate_recent
                 where username = %(u)s and apt_seq = any(%(k)s)""", {"u": username, "k": keys}) + self._rows(conn, """
                select apt_seq, apt_nm, sgg_cd, umd_nm from member.estate_favorite
                 where username = %(u)s and apt_seq = any(%(k)s)""", {"u": username, "k": keys}):
            places[row["apt_seq"]].update({k: v for k, v in row.items() if v})
        for sql in (
            "select apt_seq as seq, apt_nm as nm, sgg_cd, umd_nm, lon, lat from estate.apt_complex where apt_seq = any(%(k)s)",
            "select offi_seq as seq, offi_nm as nm, sgg_cd, umd_nm, lon, lat from estate.offi_complex where offi_seq = any(%(k)s)",
            "select rh_seq as seq, mhouse_nm as nm, sgg_cd, umd_nm, lon, lat from estate.rh_complex where rh_seq = any(%(k)s)",
        ):
            for row in self._rows(conn, sql, {"k": keys}):
                place = places.get(row["seq"])
                if place is None:
                    continue
                place.setdefault("apt_nm", row["nm"])
                place.setdefault("sgg_cd", row["sgg_cd"])
                place.setdefault("umd_nm", row["umd_nm"])
                if row.get("lon") and row.get("lat"):
                    place["lon"], place["lat"] = float(row["lon"]), float(row["lat"])
        return places

    # ---------- 벡터 ----------
    def _passage_vectors(self, texts: list[str]) -> np.ndarray:
        keys = [hashlib.sha1(t.encode("utf-8")).hexdigest() for t in texts]
        with self._vector_lock:
            missing = [i for i, k in enumerate(keys) if k not in self._vectors]
        if missing:
            fresh = self.embedder.embed([texts[i] for i in missing], is_query=False)
            with self._vector_lock:
                for row, i in enumerate(missing):
                    self._vectors[keys[i]] = fresh[row]
                while len(self._vectors) > VECTOR_CACHE_MAX:
                    self._vectors.popitem(last=False)
        with self._vector_lock:
            out = []
            for k in keys:
                vector = self._vectors.get(k)
                if vector is None:  # 아주 드물게 상한에 밀려 방금 넣은 것이 빠졌을 때
                    vector = self.embedder.embed([texts[keys.index(k)]], is_query=False)[0]
                else:
                    self._vectors.move_to_end(k)
                out.append(vector)
        return np.vstack(out)

    # ---------- 묻기 ----------
    def ask(self, username: str, question: str, limit: int = LIMIT_DEFAULT) -> dict:
        started = time.perf_counter()
        question = re.sub(r"\s+", " ", (question or "")).strip()[:QUESTION_MAX]
        limit = max(1, min(int(limit or LIMIT_DEFAULT), LIMIT_MAX))
        state = self.status()
        if not state["ready"]:
            return {"ready": False, "reason": state["reason"], "items": []}
        if not self._allow(username):
            return {"ready": True, "reason": "TOO_MANY", "question": question, "items": [],
                    "message": "잠깐 사이에 많이 물었습니다. 1분 뒤에 다시 물어 주세요."}

        try:
            chunks, places = self._load_records(username)
        except Exception as error:  # noqa: BLE001
            logger.warning("내 기록에 묻기: 기록을 읽지 못함(%s)", type(error).__name__)
            return {"ready": False, "reason": "DB_FAILED", "items": []}
        if not chunks:
            return self._done(started, {"ready": True, "reason": "NO_RECORDS", "question": question,
                                        "record_count": 0, "items": [], "complexes": []})

        try:
            passages = self._passage_vectors([c["embed"] for c in chunks])
            query = self.embedder.embed([question], is_query=True)[0]
        except Exception as error:  # noqa: BLE001
            self.embedder.load_error = type(error).__name__
            logger.warning("내 기록에 묻기: 모델 실행 실패(%s)", type(error).__name__)
            return {"ready": False, "reason": "LOAD_FAILED", "items": []}

        semantic = passages @ query
        q_grams = _question_bigrams(question)
        lexical = np.array([
            (len(q_grams & _bigrams(c["text"])) / len(q_grams)) if q_grams else 0.0 for c in chunks
        ], dtype=np.float32)
        scores = semantic + LEXICAL_WEIGHT * lexical
        passage_axis, query_axis = self.embedder.polarity()
        query_polarity = float(query @ query_axis)
        if abs(query_polarity) >= POLARITY_MIN_QUERY:
            scores = scores + POLARITY_WEIGHT * query_polarity * (passages @ passage_axis - POLARITY_CENTER)
            # 점수 기록은 방향이 숫자로 정해져 있으니 질문과 반대쪽이면 아예 뺀다
            # ("관리 안 되는 곳" 에 "관리 4점, 관리가 잘 됨" 이 나오지 않게). 글 기록은 순위만 바꾼다.
            sign = 1 if query_polarity > 0 else -1
            for i, c in enumerate(chunks):
                if c["polarity"] and c["polarity"] != sign:
                    scores[i] = -np.inf
        order = np.argsort(-scores)
        best = float(scores[order[0]])
        if not np.isfinite(best):
            return self._done(started, {"ready": True, "reason": "NO_MATCH", "question": question,
                                        "record_count": len(chunks), "items": [], "complexes": []})

        items = []
        for rank, index in enumerate(order[:limit], start=1):
            score = float(scores[index])
            if not np.isfinite(score) or (rank > 1 and score < best - SCORE_GAP):
                break
            chunk = chunks[index]
            place = places.get(chunk["apt_seq"], {})
            items.append({
                "rank": rank,
                "source": chunk["source"],
                "kind": chunk["kind"],
                "text": chunk["text"],
                "context": chunk["context"] if chunk["context"] and chunk["context"] != chunk["text"] else None,
                "date": chunk["date"] or None,
                "apt_seq": chunk["apt_seq"],
                "property_type": _property_type(chunk["apt_seq"], chunk.get("property_type")),
                "apt_nm": place.get("apt_nm") or chunk["apt_seq"],
                "umd_nm": place.get("umd_nm"),
                "sgg_cd": place.get("sgg_cd"),
                "lon": place.get("lon"),
                "lat": place.get("lat"),
                "score": round(score, 3),
                # 순위 보정 없는 뜻 가까움(코사인). e5 는 0.8 아래로 거의 내려가지 않는다
                "similarity": round(float(semantic[index]), 3),
                "word_match": bool(lexical[index] > 0),
            })

        complexes: dict[str, dict] = {}
        for item in items:
            entry = complexes.setdefault(item["apt_seq"], {
                "apt_seq": item["apt_seq"], "apt_nm": item["apt_nm"], "property_type": item["property_type"],
                "umd_nm": item["umd_nm"], "sgg_cd": item["sgg_cd"], "lon": item["lon"], "lat": item["lat"], "hits": 0,
            })
            entry["hits"] += 1
        body = {
            "ready": True,
            "reason": "OK",
            "question": question,
            "record_count": len(chunks),
            "items": items,
            "complexes": list(complexes.values()),
            "model": MODEL_NAME,
        }
        return self._done(started, body)

    def _done(self, started: float, body: dict) -> dict:
        took = round((time.perf_counter() - started) * 1000)
        body["took_ms"] = took
        with self._stats_lock:
            self._roll_day()
            self._questions_today += 1
            self._total_ms_today += took
            self._last_question_at = _now_kst()
        return body


record_search = RecordSearch()
