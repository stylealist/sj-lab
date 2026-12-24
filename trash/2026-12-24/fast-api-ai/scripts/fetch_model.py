# scripts/fetch_model.py
"""
단지 묻기(2026-12-24)가 쓰는 문장 임베딩 모델을 내려받는다.

    python scripts/fetch_model.py [저장할 폴더]      # 기본: 저장소의 models/e5

- 모델은 multilingual-e5-small(다국어 문장 임베딩, 384차원)을 8비트로 줄인 ONNX 판이다(약 113MB).
  유료 AI API 를 쓰지 않고 이 서버에서 직접 돌린다(사용자 지정).
- 토크나이저는 tokenizer.json(메모리 약 260MB) 대신 sentencepiece 모델(5MB, 메모리 약 40MB)을 쓴다.
  같은 문장에서 두 토크나이저가 내는 번호가 같은 것을 확인했다(XLM-R 규칙: 번호 + 1, <s>=0 </s>=2 <unk>=3).
- **판(revision)과 SHA-256 을 고정한다.** 같은 이름의 파일이 바뀌어도 모르는 파일이 들어오지 않게 한다.
  해시가 다르면 저장하지 않고 실패로 끝낸다(Docker 빌드가 멈춘다).
- 이미 맞는 파일이 있으면 다시 받지 않는다.
"""
import hashlib
import os
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

FILES = [
    # (저장 이름, 주소, SHA-256)
    (
        "model_quantized.onnx",
        "https://huggingface.co/Xenova/multilingual-e5-small/resolve/761b726dd34fb83930e26aab4e9ac3899aa1fa78/onnx/model_quantized.onnx",
        "f80102d3f2a1229f387d3c81909990d8945513e347b0eab049f7de3c6f98c193",
    ),
    (
        "sentencepiece.bpe.model",
        "https://huggingface.co/intfloat/multilingual-e5-small/resolve/614241f622f53c4eeff9890bdc4f31cfecc418b3/sentencepiece.bpe.model",
        "cfc8146abe2a0488e9e2a0c56de7952f7c11ab059eca145a0a727afce0db2865",
    ),
]


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def fetch(name: str, url: str, expected: str, target_dir: Path) -> None:
    target = target_dir / name
    if target.exists() and sha256_of(target) == expected:
        print(f"[fetch_model] {name} 이미 있음")
        return
    last_error = None
    for attempt in range(1, 4):
        tmp = None
        try:
            with tempfile.NamedTemporaryFile(dir=target_dir, delete=False, suffix=".part") as out:
                tmp = Path(out.name)
                request = urllib.request.Request(url, headers={"User-Agent": "fast-api-ai-model-fetch"})
                with urllib.request.urlopen(request, timeout=60) as response:
                    for block in iter(lambda: response.read(1 << 20), b""):
                        out.write(block)
            actual = sha256_of(tmp)
            if actual != expected:
                raise ValueError(f"{name} SHA-256 이 다릅니다")
            os.replace(tmp, target)
            print(f"[fetch_model] {name} 받음 ({target.stat().st_size / 1e6:.1f}MB)")
            return
        except Exception as error:  # noqa: BLE001 — 몇 번 다시 해 보고 마지막 오류를 알린다
            last_error = error
            if tmp is not None and tmp.exists():
                tmp.unlink()
            print(f"[fetch_model] {name} {attempt}번째 실패: {type(error).__name__}: {error}")
            time.sleep(3 * attempt)
    raise SystemExit(f"[fetch_model] {name} 을 받지 못했습니다: {last_error}")


def main() -> None:
    default_dir = Path(__file__).resolve().parent.parent / "models" / "e5"
    target_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else default_dir
    target_dir.mkdir(parents=True, exist_ok=True)
    for name, url, expected in FILES:
        fetch(name, url, expected, target_dir)


if __name__ == "__main__":
    main()
