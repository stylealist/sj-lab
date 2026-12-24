# routes/records/record_ask.py
"""
내 기록에 묻기 API(2026-12-24). 게이트웨이 경로는 /fast-api-ai/records/...

- GET  /records/status  모델 · DB 준비 여부와 오늘 질문 수(내용 없음). 관리자 수집 현황이 읽는다.
- POST /records/ask     {question, limit} → 내 기록에서 뜻이 가까운 문장(근거)과 그 단지

**로그인이 필요하다**(회원 기록을 읽는다). 출입증은 로그인 서버에 물어 확인한다(core/auth.py).
질문을 주소에 싣지 않으려고 POST 로 받는다 — 주소는 게이트웨이 · 서버 접근 기록에 남는다.
회원 기록이라 공개 API(sj-lab-openapi)에는 열지 않는다(sj-lab/scripts/check-feature-sync.py 제외 목록).

준비되지 않았으면(설정 없음 · 모델 파일 없음) 오류가 아니라 200 + ready:false 로 답한다 —
화면이 그 칸만 숨길 수 있게 한다(비슷한 단지와 같은 규칙).
"""
from fastapi import APIRouter, Header
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from core.auth import require_username
from service.record_search import LIMIT_DEFAULT, LIMIT_MAX, QUESTION_MAX, record_search

router = APIRouter(prefix="/records")


class AskBody(BaseModel):
    question: str = Field(min_length=1, max_length=QUESTION_MAX)
    limit: int = Field(default=LIMIT_DEFAULT, ge=1, le=LIMIT_MAX)


@router.get("/status")
def records_status():
    return JSONResponse(record_search.status(), headers={"Cache-Control": "no-store"})


@router.post("/ask")
async def records_ask(body: AskBody, authorization: str | None = Header(default=None)):
    username = await require_username(authorization)
    result = await run_in_threadpool(record_search.ask, username, body.question, body.limit)
    # 개인 기록이라 어디에도 담아 두지 않게 한다
    return JSONResponse(result, headers={"Cache-Control": "no-store, private"})
