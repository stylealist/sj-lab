# core/auth.py
"""
"이 요청은 누구 것인가" 를 로그인 서버(sj-lab-authserver)에 묻는다(`GET /auth/me`).

내 기록에 묻기(2026-12-24)가 회원 기록을 읽으므로 처음으로 로그인이 필요해졌다.
sj-lab-estate 의 `AuthClient` 와 같은 방식이다.

- JWT 서명 키를 이 서버에 복사해 두지 않는다. 키가 여러 곳에 퍼지면 바꿀 때 한 곳이 빠져
  조용히 로그인이 깨진다.
- 주소는 `AUTH_BASE_URL` 이 있으면 그 주소, 없으면 Eureka 에서 `SJ-LAB-AUTHSERVER` 를 찾는다.
- **토큰 → 계정을 60초 기억한다.** 기억하는 것은 계정 이름뿐이고 토큰을 로그에 남기지 않는다.
- 틀린 토큰(401 · 403)은 401 로, 로그인 서버를 부르지 못한 것은 503 으로 가른다.
  "로그인 안 함" 과 "로그인 서버가 잠깐 죽음" 은 다른 이야기다.
"""
import logging
import time

import requests
from fastapi import HTTPException
from starlette.concurrency import run_in_threadpool

from core.config import settings

logger = logging.getLogger("uvicorn")

AUTH_APP_NAME = "SJ-LAB-AUTHSERVER"
CACHE_TTL_SEC = 60
CACHE_MAX = 500
_cache: dict[str, tuple[str, float]] = {}


def _unauthorized(message: str) -> HTTPException:
    return HTTPException(status_code=401, detail={"code": "LOGIN_REQUIRED", "message": message})


def _unavailable() -> HTTPException:
    return HTTPException(
        status_code=503,
        detail={"code": "AUTH_UNAVAILABLE", "message": "로그인 서버에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요."},
    )


async def _me_url() -> str:
    if settings.AUTH_BASE_URL:
        return settings.AUTH_BASE_URL.rstrip("/") + "/auth/me"
    from py_eureka_client import eureka_client

    # walker 가 주소만 돌려주게 해 Eureka 에서 살아 있는 인스턴스 주소를 얻는다.
    url = await eureka_client.walk_nodes_async(AUTH_APP_NAME, "/auth/me", prefer_ip=True, walker=lambda u: u)
    if not url:
        raise RuntimeError("authserver 인스턴스 없음")
    return url


def _call_me(url: str, authorization: str) -> requests.Response:
    return requests.get(url, headers={"Authorization": authorization}, timeout=5)


async def require_username(authorization: str | None) -> str:
    """Authorization 헤더의 출입증이 누구 것인지 확인한다. 없거나 틀리면 401."""
    if not authorization or not authorization.strip():
        raise _unauthorized("로그인이 필요합니다.")

    cached = _cache.get(authorization)
    if cached and time.monotonic() - cached[1] < CACHE_TTL_SEC:
        return cached[0]

    try:
        url = await _me_url()
        response = await run_in_threadpool(_call_me, url, authorization)
    except Exception as error:  # noqa: BLE001
        logger.warning("로그인 서버 호출 실패: %s", type(error).__name__)
        raise _unavailable() from None

    if response.status_code in (401, 403):
        _cache.pop(authorization, None)
        raise _unauthorized("로그인이 만료됐거나 올바르지 않습니다. 다시 로그인해 주세요.")
    if response.status_code != 200:
        logger.warning("로그인 서버 응답 %s", response.status_code)
        raise _unavailable()
    try:
        username = str((response.json() or {}).get("username") or "").strip()
    except ValueError:
        username = ""
    if not username:
        raise _unauthorized("로그인 정보를 확인하지 못했습니다.")
    if len(_cache) >= CACHE_MAX:
        _cache.clear()
    _cache[authorization] = (username, time.monotonic())
    return username
