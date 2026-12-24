#!/usr/bin/env python3
"""
sj-lab 주변시설/지도 레이어(map.*) 5개 저장소 동기화 검증 스크립트.

새 map.* 레이어를 추가했을 때 아래 5곳 중 어느 한 곳이라도 누락되면
종료 코드 1로 실패해 배포/커밋 전에 바로 잡아낸다.

검사 대상:
  1) sj-lab-estate      : EstateService.FACILITY_KINDS
  2) sj-lab-estate-web  : FacilityLayers.js FACILITY_KINDS
  3) mapservice-rest    : WfsController.java @GetMapping
  4) sj-lab-openapi     : catalog/api-catalog.json (public-data 그룹)
  5) sj-lab-admin       : AdminService.MAP_TABLES / AdminMapper.xml / DataBrowseCatalog.java
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

WORKSPACE = Path(r"C:\developer\workspace")
WEB_ROOT = Path(r"C:\vscode_develop")

# 데이터가 아직 0건이라 공개 API / WFS에 의도적으로 열지 않은 레이어 (수집 완료 시 여기서 제거)
UNPOPULATED_PUBLIC_API_ALLOWLIST = {
    "daycare": "공공데이터 API 미수집(0건) — 수집 완료 후 mapservice-rest + sj-lab-openapi에 추가",
}

# kind -> (mapservice-rest 경로 조각, openapi id)
ENDPOINT_MAP = {
    "convenience_store": ("/convenience-store", "convenience-store"),
    "bus_stop_info": ("/busStop-info", "bus-stop"),
    "cctv_info": ("/cctv-info", "cctv"),
    "pharmacy": ("/pharmacy-info", "pharmacy"),
    "hospital": ("/hospital-info", "hospital"),
    "government_office": ("/governmentOffice-info", "government-office"),
    "school": ("/school-info", "school"),
    "park": ("/park-info", "park"),
    "library": ("/library-info", "library"),
    "market": ("/market-info", "market"),
    "mart": ("/mart-info", "mart"),
}


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def parse_estate_kinds() -> list[str]:
    text = read_text(WORKSPACE / "sj-lab-estate/src/main/java/com/sjlab/estate/service/EstateService.java")
    m = re.search(r"FACILITY_KINDS\s*=\s*List\.of\((.*?)\);", text, re.S)
    if not m:
        raise RuntimeError("EstateService.FACILITY_KINDS를 찾지 못했습니다.")
    return re.findall(r'"([a-z0-9_]+)"', m.group(1))


def parse_estate_web_kinds() -> set[str]:
    text = read_text(WEB_ROOT / "sj-lab-estate-web/src/components/FacilityLayers.js")
    m = re.search(r"export const FACILITY_KINDS\s*=\s*\[(.*?)\n\];", text, re.S)
    if not m:
        raise RuntimeError("FacilityLayers.js FACILITY_KINDS를 찾지 못했습니다.")
    return set(re.findall(r'id:\s*"([a-z0-9_]+)"', m.group(1)))


def parse_mapservice_paths() -> set[str]:
    text = read_text(WORKSPACE / "mapservice-rest/src/main/java/com/example/mapservice/controller/WfsController.java")
    return set(re.findall(r'@GetMapping\("([^"]+)"\)', text))


def parse_openapi_public_data() -> dict[str, str]:
    data = json.loads(read_text(WORKSPACE / "sj-lab-openapi/src/main/resources/catalog/api-catalog.json"))
    for grp in data.get("groups", []):
        if grp.get("id") == "public-data":
            return {api["id"]: api["upstream"] for api in grp.get("apis", [])}
    raise RuntimeError("api-catalog.json에 public-data 그룹이 없습니다.")


def parse_admin_kinds() -> tuple[set[str], set[str], set[str]]:
    svc = read_text(WORKSPACE / "sj-lab-admin/src/main/java/com/sjlab/admin/service/AdminService.java")
    m = re.search(r"MAP_TABLES\s*=\s*List\.of\((.*?)\);", svc, re.S)
    map_tables = set(re.findall(r'new MapTableSpec\("([a-z0-9_]+)"', m.group(1))) if m else set()

    mapper = read_text(WORKSPACE / "sj-lab-admin/src/main/resources/mapper/AdminMapper.xml")
    mapper_kinds = set(re.findall(r"test=\"kind == '([a-z0-9_]+)'\"", mapper))

    browse = read_text(WORKSPACE / "sj-lab-admin/src/main/java/com/sjlab/admin/service/DataBrowseCatalog.java")
    browse_tables = set(re.findall(r'map\("map\.([a-z0-9_]+)"', browse))
    return map_tables, mapper_kinds, browse_tables


def expected_endpoint(kind: str) -> tuple[str, str]:
    if kind in ENDPOINT_MAP:
        return ENDPOINT_MAP[kind]
    kebab = kind.replace("_", "-")
    return f"/{kebab}-info", kebab


def main() -> int:
    estate_kinds = parse_estate_kinds()
    web_kinds = parse_estate_web_kinds()
    wfs_paths = parse_mapservice_paths()
    openapi_apis = parse_openapi_public_data()
    admin_tables, admin_mapper, admin_browse = parse_admin_kinds()

    all_kinds = list(dict.fromkeys(estate_kinds + sorted(web_kinds | admin_tables | admin_browse)))
    missing: list[str] = []

    header = f"{'KIND':<20} {'ESTATE':<7} {'WEB':<6} {'WFS':<6} {'OPENAPI':<8} {'ADMIN_M':<8} {'ADMIN_X':<8} {'ADMIN_B':<8}"
    print(header)
    print("-" * len(header))

    for kind in all_kinds:
        in_estate = kind in estate_kinds
        in_web = kind in web_kinds
        wfs_path, api_id = expected_endpoint(kind)
        in_wfs = wfs_path in wfs_paths
        in_openapi = api_id in openapi_apis and openapi_apis[api_id] == f"/map{wfs_path}"
        in_admin_m = kind in admin_tables
        in_admin_x = kind in admin_mapper
        in_admin_b = kind in admin_browse

        allow_no_api = kind in UNPOPULATED_PUBLIC_API_ALLOWLIST

        def mark(ok: bool, allowed: bool = False) -> str:
            if ok:
                return "OK"
            return "SKIP*" if allowed else "MISS"

        print(
            f"{kind:<20} "
            f"{mark(in_estate):<7} "
            f"{mark(in_web):<6} "
            f"{mark(in_wfs, allow_no_api):<6} "
            f"{mark(in_openapi, allow_no_api):<8} "
            f"{mark(in_admin_m):<8} "
            f"{mark(in_admin_x):<8} "
            f"{mark(in_admin_b):<8}"
        )

        if not in_estate:
            missing.append(f"{kind}: sj-lab-estate (EstateService.FACILITY_KINDS)")
        if not in_web:
            missing.append(f"{kind}: sj-lab-estate-web (FacilityLayers.js)")
        if not in_wfs and not allow_no_api:
            missing.append(f"{kind}: mapservice-rest (WfsController {wfs_path})")
        if not in_openapi and not allow_no_api:
            missing.append(f"{kind}: sj-lab-openapi (api-catalog.json id={api_id}, upstream=/map{wfs_path})")
        if not in_admin_m:
            missing.append(f"{kind}: sj-lab-admin (AdminService.MAP_TABLES)")
        if not in_admin_x:
            missing.append(f"{kind}: sj-lab-admin (AdminMapper.xml selectMapTableStats)")
        if not in_admin_b:
            missing.append(f"{kind}: sj-lab-admin (DataBrowseCatalog.java map.{kind})")

    if UNPOPULATED_PUBLIC_API_ALLOWLIST:
        print("\n* SKIP 허용 목록:")
        for k, reason in UNPOPULATED_PUBLIC_API_ALLOWLIST.items():
            print(f"  - {k}: {reason}")

    if missing:
        print("\n[FAIL] 누락된 레이어 등록 항목:")
        for item in missing:
            print(f"  - {item}")
        return 1

    print(f"\n[PASS] 총 {len(all_kinds)}개 레이어 5개 저장소 동기화 확인 완료.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
