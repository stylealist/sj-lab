#!/usr/bin/env python3
"""
임장 노트 · 시설물관리에 생긴 기능이 공개 API(sj-lab-openapi)와 관리자 페이지(sj-lab-admin)에
빠짐없이 반영됐는지 확인한다(2026-12-24). 규칙은 docs/feature-sync-checklist.md.

검사 세 가지:
  1) 공개 API — 원천 서비스(sj-lab-estate · mapservice-rest · fast-api-ai)의 GET 주소마다
     카탈로그(api-catalog.json)에 열려 있거나, 아래 PUBLIC_API_EXCLUDED 에 "열지 않는 까닭" 이 적혀 있어야 한다.
     카탈로그에 적힌 원천 주소가 원천 코드에 없으면(이름이 바뀌었는데 카탈로그만 남음) 그것도 실패다.
  2) 관리자 표 — db/ 아래 표 생성 스크립트의 estate · map · member 표마다
     관리자 서버 코드가 그 표를 읽거나, ADMIN_TABLE_EXCLUDED 에 까닭이 적혀 있어야 한다.
  3) 관리자 색인 — fast-api-ai 의 상태 주소(…/status)마다 관리자 서버가 그 주소를 읽어야 한다
     (서버 메모리에 만드는 AI 색인은 표가 아니라서 2)로는 잡히지 않는다).
  4) 활용 페이지 — sj-lab-openapi-web 화면 코드에 API 개수 · 종류 수를 손으로 적은 글("12개", "6종", "3묶음")이
     없어야 한다. 카탈로그는 늘었는데 소개 화면만 "공공데이터 6종" 으로 남아 있던 일(2026-12-24 사용자 지적)을 막는다.

새 지도 · 주변시설 레이어(map.*)의 세부 등록(임장 노트 · WFS · 카탈로그 id · 관리자 세 곳)은
scripts/check-layer-sync.py 가 따로 본다. 둘 다 통과해야 한다.

사용: python scripts/check-feature-sync.py   (실패하면 종료 코드 1)
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

WORKSPACE = Path(r"C:\developer\workspace")
SJ_LAB = WORKSPACE / "sj-lab"

# ── 1) 공개 API 에 열지 않기로 한 원천 주소 ──────────────────────────────────────────
# 키는 원천 주소(경로 변수는 {} 로 줄임, 끝이 /** 면 그 아래 전부). 값은 까닭.
# 판단 기준은 docs/openapi-expose-checklist.md 의 네 가지 + "다른 묶음과 겹치지 않는다".
PUBLIC_API_EXCLUDED = {
    "/estate/status": "운영 정보(서비스 준비 여부)",
    "/estate/{}/meta": "운영 정보(적재 현황) — 2026-12-08 사용자 지적으로 내림",
    "/estate/{}/regions": "행정구역 묶음(/v1/admin-area/**)과 같은 값",
    "/estate/{}/regions/emd": "행정구역 묶음(/v1/admin-area/**)과 같은 값",
    "/estate/{}/map/regions": "지도용 경계 · 전국 집계가 캐시에 없으면 28초",
    "/estate/{}/map/complexes": "지도용 핀 · 화면 범위마다 무거운 집계",
    "/estate/{}/map/facilities": "공공데이터 11종(/v1/{편의점…})과 같은 자료",
    "/estate/member/**": "로그인이 필요한 개인 기록 · 외부 키(TMAP · 카카오) 중계",
    "/estate/share/{}": "한 사람이 링크로 나눈 임장 기록(2026-12-30). 링크 값이 곧 열쇠라 목록으로 열 수 없다",
    "/estate/share/{}/files/{}/{}": "같은 링크의 임장 사진(2026-12-30)",
    "/estate/internal/**": "관리자 서버 전용(게이트웨이가 404 로 막음)",
    "/map/internal/**": "관리자 서버 전용(게이트웨이가 404 로 막음)",
    "/map/hello-world": "연결 확인용",
    "/map/hello-world-bean": "연결 확인용",
    "/map/hello-world-bean/path-variable/{}": "연결 확인용",
    "/map/hello-world-internationalized": "연결 확인용",
    "/map/welcome": "연결 확인용",
    "/map/message": "연결 확인용",
    "/map/check": "연결 확인용",
    "/map/qfield/facilities/{}/media": "QFieldCloud 계정이 필요한 첨부 중계",
    "/map/qfield/facilities/{}/office-works": "내업 기록에 담당자 이름 · 전화(개인정보)",
    "/map/qfield/office-works/{}/photos": "내업 사진(현장 내부 사진)",
    "/map/qfield/office-works/{}/photos/{}": "내업 사진(현장 내부 사진)",
    "/map/qfield/facilities/{}/report/pdf": "보고서에 담당자 이름 · 전화(개인정보)",
    "/map/qfield/facilities/report/pdf": "보고서에 담당자 이름 · 전화(개인정보)",
    "/fast-api-ai/test/": "연결 확인용",
    "/fast-api-ai/test/health": "연결 확인용",
    "/fast-api-ai/similar/status": "운영 정보(색인 상태) — 관리자 수집 현황에 있음",
    # 비교 요약(2026-12-28). 요약을 만드는 POST /fast-api-ai/compare/summary 는 로그인한 사람의 임장 점수를 받고
    # CPU 를 10초 넘게 쓰므로 열지 않는다(이 검사는 GET 만 보지만 까닭은 docs/feature-sync-checklist.md 에 함께 적었다).
    "/fast-api-ai/compare/status": "운영 정보(언어 모델 상태) — 관리자 수집 현황에 있음",
}

# ── 2) 관리자 화면에 두지 않기로 한 표 ────────────────────────────────────────────────
ADMIN_TABLE_EXCLUDED = {
    "map.facility_icon": "설정 표(아이콘 모양) — 수집 · 기록이 아니다",
    "map.facility_office_work_photo": "바이너리 사진 — 건수는 내업 기록 줄이 대신한다",
}

ESTATE_CONTROLLERS = WORKSPACE / "sj-lab-estate/src/main/java"
MAP_CONTROLLERS = WORKSPACE / "mapservice-rest/src/main/java"
AI_ROUTES = WORKSPACE / "fast-api-ai/routes"
CATALOG = WORKSPACE / "sj-lab-openapi/src/main/resources/catalog/api-catalog.json"
ADMIN_SRC = WORKSPACE / "sj-lab-admin/src/main"
OPENAPI_WEB_SRC = Path(r"C:\vscode_develop\sj-lab-openapi-web\src")


def norm(path: str) -> str:
    path = re.sub(r"\{[^}]+\}", "{}", path)
    return re.sub(r"/+", "/", path)


def java_get_paths(root: Path, context: str) -> set[str]:
    """컨트롤러의 GET 주소(context-path 포함). 클래스의 @RequestMapping 을 앞에 붙인다."""
    found: set[str] = set()
    for f in root.rglob("*Controller.java"):
        text = f.read_text(encoding="utf-8")
        text = re.sub(r"^\s*//.*$", "", text, flags=re.M)
        cls = re.search(r"@RequestMapping\(\s*(?:value\s*=\s*|path\s*=\s*)?\"([^\"]*)\"[^)]*\)\s*(?:@\w+(?:\([^)]*\))?\s*)*public\s+class", text)
        base = cls.group(1) if cls else ""
        for m in re.finditer(r"@GetMapping(\(([^)]*)\))?", text):
            args = m.group(2) or ""
            p = re.search(r"\"([^\"]*)\"", args)
            found.add(norm(context + "/" + base + "/" + (p.group(1) if p else "")).rstrip("/") or "/")
    return found


def python_get_paths(root: Path, root_path: str) -> set[str]:
    found: set[str] = set()
    for f in root.rglob("*.py"):
        text = f.read_text(encoding="utf-8")
        pre = re.search(r"APIRouter\([^)]*prefix\s*=\s*\"([^\"]*)\"", text)
        prefix = pre.group(1) if pre else ""
        for m in re.finditer(r"@router\.get\(\s*\"([^\"]*)\"", text):
            found.add(norm(root_path + prefix + m.group(1)))
    return found


def excluded(path: str) -> str | None:
    if path in PUBLIC_API_EXCLUDED:
        return PUBLIC_API_EXCLUDED[path]
    for key, reason in PUBLIC_API_EXCLUDED.items():
        if key.endswith("/**") and (path + "/").startswith(key[:-2]):
            return reason
    return None


def check_public_api() -> list[str]:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    opened = {norm(api["upstream"]): api["id"] for g in catalog["groups"] for api in g["apis"]}
    backend = (
        java_get_paths(ESTATE_CONTROLLERS, "/estate")
        | java_get_paths(MAP_CONTROLLERS, "/map")
        | python_get_paths(AI_ROUTES, "/fast-api-ai")
    )
    problems: list[str] = []
    print(f"[1] 공개 API — 원천 GET {len(backend)}개 · 카탈로그 {len(opened)}개")
    for path in sorted(backend):
        if path in opened:
            mark = f"열림  {opened[path]}"
        elif excluded(path):
            mark = f"안 엶  {excluded(path)}"
        else:
            mark = "누락"
            problems.append(f"공개 API: {path} — 카탈로그에 열거나 PUBLIC_API_EXCLUDED 에 까닭을 적을 것")
        print(f"    {path:<55} {mark}")
    for path, api_id in sorted(opened.items()):
        if path not in backend:
            problems.append(f"공개 API: 카탈로그 {api_id} 의 원천 {path} 가 원천 코드에 없다(경로가 바뀌었나?)")
    for key in PUBLIC_API_EXCLUDED:
        if not key.endswith("/**") and key not in backend:
            problems.append(f"공개 API: 제외 목록의 {key} 가 원천 코드에 없다 — 목록에서 지울 것")
    return problems


def created_tables() -> set[str]:
    tables: set[str] = set()
    pattern = re.compile(r"create\s+table\s+(?:if\s+not\s+exists\s+)?([a-z_]+)\.([a-z_0-9]+)", re.I)
    # 회원 표(member.*)는 스크립트가 db/estate 에 있다 — 폴더가 아니라 스키마 이름으로 고른다.
    schemas = ("estate", "map", "member")
    for f in (SJ_LAB / "db").rglob("*.sql"):
        for m in pattern.finditer(f.read_text(encoding="utf-8")):
            if m.group(1).lower() in schemas:
                tables.add(f"{m.group(1).lower()}.{m.group(2).lower()}")
    return tables


def admin_text() -> str:
    parts = []
    for f in ADMIN_SRC.rglob("*"):
        if f.suffix in (".java", ".xml"):
            parts.append(f.read_text(encoding="utf-8"))
    return "\n".join(parts)


def check_admin_tables(text: str) -> list[str]:
    problems: list[str] = []
    tables = sorted(created_tables())
    print(f"\n[2] 관리자 표 — 표 생성 스크립트의 표 {len(tables)}개")
    for table in tables:
        if re.search(r"(?<![a-z_])" + re.escape(table) + r"(?![a-z_0-9])", text):
            print(f"    {table:<40} 관리자에 있음")
        elif table in ADMIN_TABLE_EXCLUDED:
            print(f"    {table:<40} 안 둠  {ADMIN_TABLE_EXCLUDED[table]}")
        else:
            print(f"    {table:<40} 누락")
            problems.append(f"관리자: {table} — 수집 현황 · 데이터 관리 · 회원 현황 중 맞는 곳에 넣거나 ADMIN_TABLE_EXCLUDED 에 까닭을 적을 것")
    return problems


def check_admin_status(text: str) -> list[str]:
    problems: list[str] = []
    statuses = sorted(p for p in python_get_paths(AI_ROUTES, "/fast-api-ai") if p.endswith("/status"))
    print(f"\n[3] 관리자 색인 — AI 상태 주소 {len(statuses)}개")
    for path in statuses:
        if path in text:
            print(f"    {path:<40} 관리자에 있음")
        else:
            print(f"    {path:<40} 누락")
            problems.append(f"관리자: {path} — 수집 현황의 AI 분석 줄(AiIndexStatusService 같은 것)로 보이게 할 것")
    return problems


def check_openapi_web() -> list[str]:
    """화면 코드의 문자열 안에 숫자 + 개/종/묶음 이 있으면 손으로 적은 개수로 본다(주석은 뺀다)."""
    problems: list[str] = []
    pattern = re.compile(r"[\"'`][^\"'`\n]*?\b\d+\s*(개|종|묶음)(?![가-힣])[^\"'`\n]*[\"'`]")
    files = sorted(OPENAPI_WEB_SRC.rglob("*.js"))
    print(f"\n[4] 활용 페이지 — 화면 코드 {len(files)}개에서 손으로 적은 개수 찾기")
    for f in files:
        for no, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("//", 1)[0]
            m = pattern.search(code)
            if m:
                print(f"    {f.name}:{no}  {m.group(0)[:60]}")
                problems.append(f"활용 페이지: {f.name}:{no} 에 개수를 글로 적었다 — 카탈로그(catalog prop)로 세어 그릴 것")
    if not problems:
        print("    없음")
    return problems


def main() -> int:
    text = admin_text()
    problems = check_public_api() + check_admin_tables(text) + check_admin_status(text) + check_openapi_web()
    if problems:
        print("\n[FAIL]")
        for p in problems:
            print("  - " + p)
        return 1
    print("\n[PASS] 공개 API · 관리자 반영 누락 없음.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
