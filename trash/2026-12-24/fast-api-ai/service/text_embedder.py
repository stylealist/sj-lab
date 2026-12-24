# service/text_embedder.py
"""
문장 → 384차원 단위 벡터(2026-12-24). 단지 묻기(`service/complex_ask.py`)가 쓴다.

- **유료 AI API 를 쓰지 않는다**(사용자 지정). 문장 임베딩 모델 multilingual-e5-small 을 8비트 ONNX 로
  이 서버에서 직접 돌린다(onnxruntime). 모델 파일은 `scripts/fetch_model.py` 가 받는다(Docker 빌드 때).
- 토크나이저는 `tokenizer.json`(메모리 263MB) 대신 sentencepiece 파일(약 39MB)을 읽고 XLM-R 번호 규칙으로
  바꾼다(HF 토크나이저와 같은 번호가 나오는 것을 확인했다).
- 모델은 **처음 쓸 때** 올린다(약 1초, 메모리 약 +196MB). 비슷한 단지 색인만 쓰는 동안에는 메모리를 쓰지 않는다.
"""
import logging
import threading
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np

from core.config import settings

logger = logging.getLogger("uvicorn")

KST = timezone(timedelta(hours=9))
MODEL_NAME = "multilingual-e5-small (8비트 ONNX)"
MAX_TOKENS = 256  # 문장 하나에서 읽는 토큰 수(넘으면 자른다)
BATCH = 16        # 한 번에 벡터로 바꾸는 문장 수
# 좋음 ↔ 나쁨 방향을 만드는 말. 사람이 적은 낱말 목록으로 거르지 않고, 이 말들의 차이를 모델이 잰 방향으로 쓴다.
POLARITY_POSITIVE = ["좋은 점", "만족스럽다", "편하다", "좋다"]
POLARITY_NEGATIVE = ["나쁜 점", "불만스럽다", "불편하다", "나쁘다"]


def _now_kst() -> datetime:
    return datetime.now(KST)


def _model_dir() -> Path:
    if settings.EMBED_MODEL_DIR:
        return Path(settings.EMBED_MODEL_DIR)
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
            logger.info("문장 임베딩 모델을 올렸습니다(%s)", MODEL_NAME)

    def _ids(self, text: str) -> list[int]:
        # XLM-R 규칙: <s>=0 <pad>=1 </s>=2 <unk>=3, 나머지는 sentencepiece 번호 + 1
        pieces = [i + 1 if i != 0 else 3 for i in self._sp.encode(text)]
        return [0] + pieces[: MAX_TOKENS - 2] + [2]

    def polarity(self) -> tuple[np.ndarray, np.ndarray]:
        """좋음 ↔ 나쁨 방향(단위 벡터). 글(passage)과 질문(query)은 앞말이 달라 따로 만든다."""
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


embedder = Embedder()
