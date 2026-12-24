# scripts/fetch_llm.py
"""
단지 묻기(2026-12-24)가 규칙으로 못 읽은 말을 맡기는 작은 언어 모델과 그 실행 파일을 내려받는다.

    python scripts/fetch_llm.py [저장할 폴더]      # 기본: 저장소의 models/llm

- 모델: Qwen3 1.7B(Apache-2.0) 8비트 GGUF(약 1.8GB). 유료 AI API 를 쓰지 않고 이 서버에서 직접 돌린다(사용자 지정).
- 실행 파일: llama.cpp 공식 릴리스의 Linux x64 CPU 판(llama-server, 약 25MB 압축). CPU 종류에 맞는 코드를
  실행할 때 고른다(libggml-cpu-*.so). pip 의 llama-cpp-python 미리 빌드 판은 AVX-512 를 요구해
  그 명령이 없는 CPU 에서 죽었다(2026-12-24 로컬 실측, 0xc000001d) — 그래서 서버 실행 파일을 쓴다.
- **판(revision · 릴리스)과 SHA-256 을 고정한다**(fetch_model.py 와 같은 규칙). 해시가 다르면 실패로 끝낸다.
- Windows 에서는 모델만 받는다. 실행 파일은 같은 릴리스의 win-cpu-x64 판을 받아 LLM_SERVER_BIN 에 적는다
  (docs: fast-api-ai CLAUDE.md "단지 묻기 언어 모델").
"""
import platform
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fetch_model import fetch  # noqa: E402

LLAMA_RELEASE = "b13673"
MODEL = (
    "qwen3-1.7b-q8_0.gguf",
    "https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf",
    "061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a",
)
SERVER_LINUX = (
    f"llama-{LLAMA_RELEASE}-bin-ubuntu-x64.tar.gz",
    f"https://github.com/ggml-org/llama.cpp/releases/download/{LLAMA_RELEASE}/llama-{LLAMA_RELEASE}-bin-ubuntu-x64.tar.gz",
    "331202fd6ed2bf0a0a684d51ae53532a58003876ae3ed775e972dc384287a853",
)
# 서버에 필요한 것만 푼다(나머지 도구 20여 개는 쓰지 않는다)
KEEP = ("llama-server", "libllama", "libggml", "libmtmd", "LICENSE")


def unpack_server(archive: Path, target_dir: Path) -> None:
    bin_dir = target_dir / "bin"
    bin_dir.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive) as tar:
        members = []
        for m in tar.getmembers():
            name = Path(m.name).name
            other_tool = name.endswith("-impl.so") and not name.startswith("libllama-server")   # 다른 도구 몫
            if not name.startswith(KEEP) or other_tool:
                continue
            m.name = name   # 맨 위 폴더(llama-bXXXX/)를 뗀다
            if m.issym() or m.islnk():
                m.linkname = Path(m.linkname).name
            members.append(m)
        tar.extractall(bin_dir, members=members, filter="data")
    server = bin_dir / "llama-server"
    server.chmod(0o755)
    archive.unlink()
    print(f"[fetch_llm] llama-server 풀어 둠 ({len(members)}개 파일)")


def main() -> None:
    default_dir = Path(__file__).resolve().parent.parent / "models" / "llm"
    target_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else default_dir
    target_dir.mkdir(parents=True, exist_ok=True)
    fetch(*MODEL, target_dir)
    if platform.system() == "Linux":
        if (target_dir / "bin" / "llama-server").exists():
            print("[fetch_llm] llama-server 이미 있음")
        else:
            fetch(*SERVER_LINUX, target_dir)
            unpack_server(target_dir / SERVER_LINUX[0], target_dir)
    else:
        print(f"[fetch_llm] {platform.system()} 에서는 모델만 받았습니다. llama.cpp {LLAMA_RELEASE} 의 이 OS 판 llama-server 경로를 LLM_SERVER_BIN 에 적으세요.")


if __name__ == "__main__":
    main()
