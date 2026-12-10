"""받아 둔 표준데이터 XLSX → map.subway_station 생성·적재 스크립트.

사용법: python -I gen-subway-sql.py <xlsx 경로> <출력 sql 경로>
"""
import sys, datetime
import openpyxl

src, dst = sys.argv[1], sys.argv[2]
wb = openpyxl.load_workbook(src, read_only=True, data_only=True)
ws = wb[wb.sheetnames[0]]
rows = list(ws.iter_rows(values_only=True))
header = [str(h).strip() for h in rows[0]]
idx = {name: i for i, name in enumerate(header)}
data = [r for r in rows[1:] if r and r[0]]


def text(value, limit=None):
    if value is None:
        return "null"
    s = str(value).strip()
    if s == "" or s.lower() == "none":
        return "null"
    if limit:
        s = s[:limit]
    return "'" + s.replace("'", "''") + "'"


def number(value):
    if isinstance(value, (int, float)):
        return repr(float(value))
    return "null"


def day(value):
    if isinstance(value, datetime.datetime):
        return "'" + value.date().isoformat() + "'"
    if isinstance(value, datetime.date):
        return "'" + value.isoformat() + "'"
    return "null"


values, skipped, seen = [], 0, set()
for r in data:
    lat, lon = r[idx["역위도"]], r[idx["역경도"]]
    if not isinstance(lat, (int, float)) or not isinstance(lon, (int, float)):
        skipped += 1
        continue
    line_no = str(r[idx["노선번호"]] or "").strip()
    station_no = str(r[idx["역번호"]] or "").strip()
    key = (line_no + "-" + station_no)[:40]
    if key in seen:          # 같은 노선·역번호가 두 줄이면 뒤엣것은 버린다
        skipped += 1
        continue
    seen.add(key)
    values.append("(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)" % (
        text(key), text(station_no, 20), text(r[idx["역사명"]], 100),
        text(line_no, 20), text(r[idx["노선명"]], 100), text(r[idx["영문역사명"]], 120),
        text(r[idx["환승역구분"]], 40), text(r[idx["환승노선명"]], 300),
        text(r[idx["운영기관명"]], 100), text(r[idx["역사도로명주소"]], 300),
        text(r[idx["역사전화번호"]], 50),
        number(lat), number(lon), day(r[idx["데이터기준일자"]])))

head = """-- map.subway_station — 전국 도시철도 역사(지하철역) 위치
--
-- **출처**: 공공데이터포털 "전국도시철도역사정보표준데이터"(국가철도공단).
--   내려받은 곳: https://data.kric.go.kr/rips/dataset/download.file?type=filedata&id=32&operation=1
--   안내 페이지: https://www.data.go.kr/data/15013205/standard.do  ·  이용허락범위 제한 없음
--
-- **왜 수집 배치가 아니라 이 스크립트인가**: 원천이 **오픈 API 가 아니라 XLSX 파일 하나**이고
-- 갱신주기가 **연 1회**다. 날마다 부를 API 가 없고, 1년에 한 번 바뀌는 자료를 위해 수집기에
-- 엑셀 읽는 짐을 들일 이유가 없다. 새 파일이 올라오면 위 주소에서 다시 받아
-- `scripts/gen-subway-sql.py` 로 이 파일을 다시 만들면 된다.
--
-- **실행은 DB 담당자가 한다**(프로젝트 규칙). 실행 전에는 부동산 지도에서 지하철 단추가
-- 아예 뜨지 않고 나머지 기능은 그대로다.
--
-- 받은 날: %(today)s  ·  데이터기준일자: %(refdate)s  ·  넣는 역: %(count)d개
-- (원본 %(total)d줄 중 좌표가 없거나 같은 노선·역번호가 겹친 %(skipped)d줄은 뺐다)

create table if not exists map.subway_station (
    station_key       varchar(40)  primary key,   -- 노선번호-역번호(역번호는 기관마다 겹친다)
    station_no        varchar(20),
    station_nm        varchar(100) not null,
    line_no           varchar(20),
    line_nm           varchar(100),
    station_en        varchar(120),
    transfer_se       varchar(40),                -- 환승역 / 일반역
    transfer_line_nm  varchar(300),
    operator_nm       varchar(100),
    rdnmadr           varchar(300),
    tel               varchar(50),
    lat               double precision,
    lon               double precision,
    geom              geometry(Point, 3857),
    reference_date    date,
    created_at        timestamp default now(),
    updated_at        timestamp default now()
);

comment on table map.subway_station is '전국 도시철도 역사(국가철도공단 표준데이터). 노선마다 한 줄이라 환승역은 여러 줄이다 - 화면은 map.v_subway_station 을 본다';

create index if not exists ix_subway_station_geom on map.subway_station using gist (geom);
create index if not exists ix_subway_station_nm on map.subway_station (station_nm);

insert into map.subway_station (
    station_key, station_no, station_nm, line_no, line_nm, station_en,
    transfer_se, transfer_line_nm, operator_nm, rdnmadr, tel, lat, lon, geom, reference_date)
-- **형 변환을 적어 둘 것**: values 목록의 글자값은 text 로 잡혀서, 날짜 칸에 그냥 넣으면
-- "column is of type date but expression is of type text" 로 거절당한다.
select v.station_key, v.station_no, v.station_nm, v.line_no, v.line_nm, v.station_en,
       v.transfer_se, v.transfer_line_nm, v.operator_nm, v.rdnmadr, v.tel,
       v.lat::double precision, v.lon::double precision,
       ST_Transform(ST_SetSRID(ST_MakePoint(v.lon::double precision, v.lat::double precision), 4326), 3857),
       v.reference_date::date
  from (values
""" % {"today": datetime.date.today().isoformat(),
       "refdate": str(data[0][idx["데이터기준일자"]])[:10],
       "count": len(values), "total": len(data), "skipped": skipped}

tail = """
       ) as v (station_key, station_no, station_nm, line_no, line_nm, station_en,
               transfer_se, transfer_line_nm, operator_nm, rdnmadr, tel, lat, lon, reference_date)
on conflict (station_key) do update set
    station_nm       = excluded.station_nm,
    line_nm          = excluded.line_nm,
    station_en       = excluded.station_en,
    transfer_se      = excluded.transfer_se,
    transfer_line_nm = excluded.transfer_line_nm,
    operator_nm      = excluded.operator_nm,
    rdnmadr          = coalesce(excluded.rdnmadr, map.subway_station.rdnmadr),
    tel              = coalesce(excluded.tel, map.subway_station.tel),
    lat              = excluded.lat,
    lon              = excluded.lon,
    geom             = excluded.geom,
    reference_date   = excluded.reference_date,
    updated_at       = now();

-- 화면이 보는 것은 이 뷰다 — **환승역을 한 점으로 묶는다**.
-- 원천은 노선마다 한 줄이라 그대로 찍으면 강남역에 점이 두 개 겹치고, "가장 가까운 역"도
-- 같은 역이 노선 수만큼 나온다. 같은 이름이라도 **서울 시청과 부산 시청은 다른 역**이므로
-- 이름만으로 묶지 않고 **1.2km 안에 모인 것끼리**(ST_ClusterDBSCAN) 묶는다.
create or replace view map.v_subway_station as
with grouped as (
    select s.*,
           ST_ClusterDBSCAN(s.geom, eps := 1200, minpoints := 1) over (partition by s.station_nm) as cluster_id
      from map.subway_station s
     where s.geom is not null
)
select min(g.station_key)                                  as station_key,
       g.station_nm,
       string_agg(distinct g.line_nm, ' · ' order by g.line_nm) as line_nms,
       count(distinct g.line_nm)                           as line_count,
       bool_or(g.transfer_se like '%환승%')                as is_transfer,
       min(g.operator_nm)                                  as operator_nm,
       min(g.rdnmadr)                                      as rdnmadr,
       min(g.tel)                                          as tel,
       avg(g.lat)                                          as lat,
       avg(g.lon)                                          as lon,
       ST_Transform(ST_SetSRID(ST_MakePoint(avg(g.lon), avg(g.lat)), 4326), 3857)::geometry(Point, 3857) as geom
  from grouped g
 group by g.station_nm, g.cluster_id;

comment on view map.v_subway_station is '환승역을 한 점으로 묶은 지하철역(부동산 지도·주변 환경이 보는 것)';

-- 부동산 서비스 계정이 읽을 수 있게.
grant select on map.subway_station to openapi_svc;
grant select on map.v_subway_station to openapi_svc;
"""

with open(dst, "w", encoding="utf-8", newline="\n") as fp:
    fp.write(head)
    fp.write(",\n".join("           " + v for v in values))
    fp.write(tail)

print("넣는 역:", len(values), "· 뺀 줄:", skipped)
