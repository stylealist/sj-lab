# service/llm_reader.py
"""
단지 묻기(2026-12-24)가 낱말 규칙 · 임베딩으로 못 읽은 말을 작은 언어 모델에게 맡긴다.

- 모델은 Qwen3 1.7B(8비트 GGUF, Apache-2.0)이고 llama.cpp 의 llama-server 를 이 컨테이너 안에서 자식
  프로세스로 띄워 127.0.0.1 로만 부른다. 유료 AI API 를 쓰지 않는다(사용자 지정).
- **규칙이 먼저다.** 모델은 규칙이 "알아듣지 못한 말" 로 남긴 조각만 본다 — 처음 보는 질문 50개에서
  모델 단독은 35/50(2.4초), 규칙 42/50(0.004초), 규칙 + 모델 43/50 이었다(2026-12-24 로컬 실측).
- 답은 JSON 스키마로 묶어 **정해 둔 조건 이름 안에서만** 고르게 한다. 글을 지어내지 않는다.
- 이상한 답(조건 5개 넘게 · 자료 없음 4개 넘게)은 버린다 — 시험에서 자료 없음 목록을 통째로 늘어놓는 일이 있었다.
- 실패 · 시간 초과 · 다른 질문을 처리 중이면 None 을 돌려주고, 단지 묻기는 규칙 결과만 쓴다.
"""
import json
import logging
import os
import subprocess
import tempfile
import threading
import time
import urllib.request
from collections import OrderedDict
from datetime import datetime, timedelta, timezone
from pathlib import Path

from core.config import settings

logger = logging.getLogger(__name__)
KST = timezone(timedelta(hours=9))
MODEL_LABEL = "Qwen3-1.7B (Q8_0, llama.cpp)"
CACHE_MAX = 2000

GUIDE = """너는 아파트 찾기 질문을 조건으로 바꾸는 도구다. JSON 하나만 답한다.
conditions: 질문이 바라는 조건. 다음 중에서만 고른다: {conds}.
- 학교 · 학군 · 아이 통학은 초등학교 가까움(중학교라고 하면 중학교 가까움).
- 산책 · 숲 · 녹지 · 놀이터 · 자연은 공원 가까움. 생활 편의 · 상가 · 슬세권은 편의점 가까움. 대중교통 · 출퇴근 버스는 버스정류장 가까움.
- 싸다 · 부담 없다 · 가성비는 평당가 낮음, 고급 · 부촌은 평당가 높음. 넓은 집 · 방 많은 집은 큰 평형, 혼자 살 작은 집은 작은 평형.
- 세대수 많은 단지는 대단지. 새로 지은 곳은 신축, 낡은 · 재건축 · 재개발은 오래된 단지.
- 갭 투자 · 전세 끼고 사기는 전세가율 높음, 전세 사기 · 깡통전세 걱정은 전세가율 낮음. 거래 · 매매가 활발하면 거래 많음.
- "A 말고 B" 는 B 만 고른다. "비싸도 된다" 처럼 상관없다는 말은 조건이 아니다.
no_data: 바라지만 자료가 없는 조건. 다음 중에서만: {nodata}.
- 공기 · 미세먼지는 공기 질, 산 · 등산은 산, 강 · 호수 · 개울 · 하천은 하천 · 호수(이 셋은 conditions 에 공원 가까움도 넣는다).
places: 자료가 없는 특정 장소(회사 · 시청 · 바다 같은 것)의 이름. 시 · 구 · 동 같은 지역 이름은 넣지 않는다.
숫자(가격 · 평수 · 연도)와 지역 이름은 무시한다. 해당 없는 칸은 빈 목록이다."""
FEWSHOT = [
    ("초품아 신축 대단지", {"conditions": ["초등학교 가까움", "신축", "대단지"], "no_data": [], "places": []}),
    ("역세권 저렴한 곳", {"conditions": ["평당가 낮음"], "no_data": ["지하철역 거리"], "places": []}),
    ("공기 맑고 넓은 집", {"conditions": ["공원 가까움", "큰 평형"], "no_data": ["공기 질"], "places": []}),
    ("시청 근처 오래된 아파트", {"conditions": ["오래된 단지"], "no_data": [], "places": ["시청"]}),
    ("강남구 대치동", {"conditions": [], "no_data": [], "places": []}),
]


def _now():
    return datetime.now(KST)


class LlmReader:
    def __init__(self):
        self._lock = threading.Lock()
        self._busy = threading.Semaphore(1)   # 한 번에 하나만 — 기다리는 질문이 쌓이지 않게
        self._proc = None
        self._thread = None
        self._stopping = False
        self.ready = False
        self.reason = "NOT_STARTED"
        self._prompts = {}
        self._cache = OrderedDict()
        self._day = None
        self._calls = self._used = self._skipped = self._failed = 0
        self._total_ms = 0
        self._log_path = Path(tempfile.gettempdir()) / "llama-server.log"
        self._names = ([], [])   # 단지 묻기가 configure() 로 넣는다(조건 이름 · 자료 없음 이름)

    def configure(self, conds: list, nodata: list):
        self._names = (list(conds), list(nodata))

    # ---------- 경로 ----------

    @staticmethod
    def _model_dir() -> Path:
        return Path(settings.LLM_DIR) if settings.LLM_DIR else Path(__file__).resolve().parent.parent / "models" / "llm"

    def _server_bin(self) -> Path:
        if settings.LLM_SERVER_BIN:
            return Path(settings.LLM_SERVER_BIN)
        return self._model_dir() / "bin" / "llama-server"

    def _model_path(self) -> Path:
        return self._model_dir() / "qwen3-1.7b-q8_0.gguf"

    # ---------- 띄우기 · 멈추기 ----------

    def start_background(self):
        if not settings.LLM_ENABLED:
            self.reason = "DISABLED"
            return
        if not self._server_bin().exists():
            self.reason = "BINARY_MISSING"
            logger.info("단지 묻기 언어 모델: 실행 파일이 없어 규칙만 씁니다(%s)", self._server_bin())
            return
        if not self._model_path().exists():
            self.reason = "MODEL_MISSING"
            logger.info("단지 묻기 언어 모델: 모델 파일이 없어 규칙만 씁니다")
            return
        self._thread = threading.Thread(target=self._run, name="llm-server", daemon=True)
        self._thread.start()

    def _command(self):
        threads = settings.LLM_THREADS or min(4, os.cpu_count() or 1)
        return [
            str(self._server_bin()), "-m", str(self._model_path()),
            "--host", "127.0.0.1", "--port", str(settings.LLM_PORT),
            "-c", "2048", "-t", str(threads), "-np", "1",
            "--jinja", "--no-webui",
            "--cache-ram", "0",   # 기본 8GB 까지 프롬프트를 쌓아 두는 기능 — 메모리 한도(3Gi)를 넘길 수 있다
            "--fit", "off",
        ]

    def _port_answers(self) -> bool:
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{settings.LLM_PORT}/health", timeout=2):
                return True
        except Exception:  # noqa: BLE001
            return False

    def _run(self):
        backoff = 10
        if self._port_answers():
            # 앞서 띄운 서버가 남아 있다(로컬에서 앱만 끈 경우). 남의 서버를 제 것으로 착각하지 않게 쓰지 않는다
            self.reason = "PORT_IN_USE"
            logger.warning("단지 묻기 언어 모델: %d 포트를 다른 프로그램이 쓰고 있어 규칙만 씁니다", settings.LLM_PORT)
            return
        while not self._stopping:
            self.reason = "STARTING"
            env = dict(os.environ)
            bin_dir = str(self._server_bin().parent)
            env["LD_LIBRARY_PATH"] = bin_dir + (os.pathsep + env["LD_LIBRARY_PATH"] if env.get("LD_LIBRARY_PATH") else "")
            started = time.monotonic()
            try:
                with open(self._log_path, "wb") as log:
                    self._proc = subprocess.Popen(self._command(), stdout=log, stderr=subprocess.STDOUT, env=env, cwd=bin_dir)
            except OSError as exc:
                self.reason = "START_FAILED"
                logger.warning("단지 묻기 언어 모델: 띄우지 못했습니다(%s)", type(exc).__name__)
                return
            if self._wait_healthy():
                self.ready = True
                self.reason = "READY"
                logger.info("단지 묻기 언어 모델 준비(%.0f초)", time.monotonic() - started)
                # 긴 안내문(약 1천 토큰)을 한 번 읽혀 둔다. 처음 읽기는 CPU 2개에서 20초 넘게 걸려(실측)
                # 질문 제한 시간(8초)으로는 실패한다 — 그래서 길게 기다리고 오늘 통계에 넣지 않는다.
                self.read("공원 가까운 신축", *self._names, timeout=120, count=False)
                backoff = 10
            code = self._proc.wait()
            self.ready = False
            if self._stopping:
                break
            self.reason = "EXITED"
            logger.warning("단지 묻기 언어 모델이 멈췄습니다(코드 %s). %d초 뒤 다시 띄웁니다. 마지막 기록: %s",
                           code, backoff, self._log_tail())
            time.sleep(backoff)
            backoff = min(backoff * 2, 600)

    def _wait_healthy(self) -> bool:
        deadline = time.monotonic() + settings.LLM_START_TIMEOUT_S
        while time.monotonic() < deadline and not self._stopping:
            if self._proc.poll() is not None:
                return False
            try:
                with urllib.request.urlopen(f"http://127.0.0.1:{settings.LLM_PORT}/health", timeout=2) as r:
                    if r.status == 200:
                        return True
            except Exception:  # noqa: BLE001 — 아직 올리는 중(503) · 아직 포트를 안 열었음
                pass
            time.sleep(1)
        if self._proc.poll() is None and not self._stopping:
            logger.warning("단지 묻기 언어 모델이 %d초 안에 준비되지 않아 멈춥니다", settings.LLM_START_TIMEOUT_S)
            self._proc.terminate()
        return False

    def _log_tail(self) -> str:
        try:
            lines = self._log_path.read_text(encoding="utf-8", errors="replace").strip().splitlines()
            return " | ".join(lines[-3:])[-400:]
        except OSError:
            return "-"

    def stop(self):
        self._stopping = True
        self.ready = False
        proc = self._proc
        if proc and proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()

    # ---------- 읽기 ----------

    def _messages(self, conds, nodata):
        key = (tuple(conds), tuple(nodata))
        msgs = self._prompts.get(key)
        if msgs is None:
            msgs = [{"role": "system", "content": GUIDE.format(conds=", ".join(conds), nodata=", ".join(nodata))}]
            for q, a in FEWSHOT:
                msgs += [{"role": "user", "content": q}, {"role": "assistant", "content": json.dumps(a, ensure_ascii=False)}]
            self._prompts[key] = msgs
        return msgs

    @staticmethod
    def _schema(conds, nodata):
        return {
            "type": "object",
            "properties": {
                "conditions": {"type": "array", "items": {"type": "string", "enum": conds}},
                "no_data": {"type": "array", "items": {"type": "string", "enum": nodata}},
                "places": {"type": "array", "items": {"type": "string", "maxLength": 12}},
            },
            "required": ["conditions", "no_data", "places"],
        }

    def _roll_day(self):
        today = _now().strftime("%Y-%m-%d")
        if today != self._day:
            self._day = today
            self._calls = self._used = self._skipped = self._failed = 0
            self._total_ms = 0

    def read(self, text: str, conds: list, nodata: list, timeout: float | None = None, count: bool = True):
        """{"conditions": [...], "no_data": [...], "places": [...]} 또는 None(못 읽음 · 쓸 수 없음)."""
        text = (text or "").strip()[:100]
        if not self.ready or not text or not conds:
            return None
        cache_key = (text, tuple(conds), tuple(nodata))
        with self._lock:
            self._roll_day()
            if cache_key in self._cache:
                self._cache.move_to_end(cache_key)
                self._calls += 1
                self._used += 1
                return self._cache[cache_key]
        if not self._busy.acquire(timeout=settings.LLM_WAIT_S):
            with self._lock:
                self._skipped += 1
            return None
        started = time.monotonic()
        try:
            body = {
                "messages": self._messages(conds, nodata) + [{"role": "user", "content": text}],
                "temperature": 0, "max_tokens": 120, "cache_prompt": True,
                "chat_template_kwargs": {"enable_thinking": False},
                "response_format": {"type": "json_schema", "json_schema": {"name": "ask", "schema": self._schema(conds, nodata)}},
            }
            req = urllib.request.Request(f"http://127.0.0.1:{settings.LLM_PORT}/v1/chat/completions",
                                         data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(req, timeout=timeout or settings.LLM_TIMEOUT_S) as r:
                answer = json.loads(json.loads(r.read())["choices"][0]["message"]["content"])
            out = self._clean(answer, conds, nodata)
        except Exception as exc:  # noqa: BLE001 — 시간 초과 · 서버 멈춤 · 이상한 JSON 은 모두 "못 읽음"
            logger.info("단지 묻기 언어 모델: 답을 쓰지 못했습니다(%s)", type(exc).__name__)
            out = None
            if count:
                with self._lock:
                    self._failed += 1
        finally:
            self._busy.release()
        took = round((time.monotonic() - started) * 1000)
        with self._lock:
            if count:
                self._calls += 1
                self._total_ms += took
                if out is not None:
                    self._used += 1
            if out is not None:
                self._cache[cache_key] = out
                if len(self._cache) > CACHE_MAX:
                    self._cache.popitem(last=False)
        return out

    @staticmethod
    def _clean(answer, conds, nodata):
        c = [x for x in dict.fromkeys(answer.get("conditions") or []) if x in conds]
        n = [x for x in dict.fromkeys(answer.get("no_data") or []) if x in nodata]
        p = [x.strip() for x in dict.fromkeys(answer.get("places") or []) if isinstance(x, str)]
        p = [x for x in p if 0 < len(x) <= 8 and " " not in x]
        if len(c) > 4 or len(n) > 3 or len(p) > 2:
            return None   # 목록을 통째로 늘어놓은 답(시험에서 실제로 나왔다)
        return {"conditions": c, "no_data": n, "places": p}

    def status(self) -> dict:
        with self._lock:
            self._roll_day()
            avg = round(self._total_ms / self._calls) if self._calls else None
            return {
                "enabled": bool(settings.LLM_ENABLED),
                "ready": self.ready,
                "reason": self.reason,
                "model": MODEL_LABEL,
                "calls_today": self._calls,
                "used_today": self._used,
                "skipped_today": self._skipped,
                "failed_today": self._failed,
                "avg_ms_today": avg,
            }


llm_reader = LlmReader()
