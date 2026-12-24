# routes/ask/complex_ask.py
"""
단지 묻기 API(2026-12-24). 게이트웨이 경로는 /fast-api-ai/ask/...

- GET /ask/status                                  모델 · 색인 준비 상태(종류별은 types, 질문 내용은 없다)
- GET /ask/{property_type}?q=&sido=&sgg=&limit=    그 종류 단지 전체에서 질문에 맞는 곳
  property_type 은 화면의 매물 종류와 같다 — apt · offi · villa(연립 · 다세대). 단독 · 다가구는
  비슷한 단지와 같은 까닭으로 받지 않는다(읍면동마다 한 곳으로 모은 핀이다).
  sido(2자리) · sgg(5자리)는 화면이 지금 보는 지역이다. 질문에 지역 이름이 있으면 질문이 이긴다.

공공 실거래 · 공공시설로 만든 결과라 로그인 없이 부를 수 있다(회원 기록은 읽지 않는다).
한 곳(IP)에서 1분에 40번까지다. 준비 전이면 오류가 아니라 200 + ready:false 로 답한다.
"""
from fastapi import APIRouter, HTTPException, Request
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import JSONResponse

from service.complex_ask import LIMIT_DEFAULT, QUESTION_MAX, complex_ask

router = APIRouter(prefix="/ask")

KIND_OF = {"apt": "apt", "offi": "offi", "villa": "rh", "rh": "rh"}
NO_STORE = {"Cache-Control": "no-store"}


def _client(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for", "")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "-"


@router.get("/status")
def ask_status():
    return JSONResponse(complex_ask.status(), headers=NO_STORE)


@router.get("/{property_type}")
async def ask_complexes(request: Request, property_type: str, q: str = "", sido: str = "", sgg: str = "", limit: int = LIMIT_DEFAULT):
    if property_type == "sh":
        body = {"ready": True, "reason": "NOT_SUPPORTED", "property_type": property_type, "items": [],
                "message": "단독 · 다가구는 읍면동마다 한 곳으로 모아 보여 주어 단지마다 물을 수 없습니다"}
        return JSONResponse(body, headers=NO_STORE)
    kind = KIND_OF.get(property_type)
    if kind is None:
        raise HTTPException(status_code=400, detail={"code": "INVALID_PROPERTY_TYPE", "message": "매물 종류는 apt · offi · villa 중 하나입니다"})
    question = (q or "").strip()
    if not question:
        raise HTTPException(status_code=400, detail={"code": "MISSING_PARAMETER", "message": "q(물어볼 말)가 필요합니다"})
    if len(question) > QUESTION_MAX:
        raise HTTPException(status_code=400, detail={"code": "QUESTION_TOO_LONG", "message": f"물어볼 말은 {QUESTION_MAX}자까지입니다"})
    if not complex_ask.allow(_client(request)):
        body = {"ready": True, "reason": "TOO_MANY", "items": [], "message": "잠시 뒤 다시 물어 주세요(1분에 40번까지)"}
        return JSONResponse(body, status_code=429, headers=NO_STORE)
    body = await run_in_threadpool(complex_ask.ask, kind, question, sido, sgg, limit)
    return JSONResponse(body, headers=NO_STORE)
