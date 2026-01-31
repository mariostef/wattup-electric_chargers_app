from __future__ import annotations

import csv
import io
import json
import os
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional, Tuple

import mysql.connector
from fastapi import Body, FastAPI, File, Request, UploadFile
from fastapi.exceptions import HTTPException as FastAPIHTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, PlainTextResponse

PROVIDER_NAME = os.getenv("PROVIDER_NAME", "WattUP")
RESET_POINTS_JSON_PATH = os.getenv("RESET_POINTS_JSON_PATH", "database/resetpoints.json")
MAX_RESERVE_MINUTES = int(os.getenv("MAX_RESERVE_MINUTES", "60"))
DEFAULT_KWH_PRICE = float(os.getenv("DEFAULT_KWH_PRICE", "0.45"))
DEFAULT_CAP_KW = int(os.getenv("DEFAULT_CAP_KW", "22"))

DB_HOST = os.getenv("DB_HOST", "127.0.0.1")
DB_PORT = int(os.getenv("DB_PORT", "3306"))
DB_USER = os.getenv("DB_USER", "root")
DB_PASSWORD = os.getenv("DB_PASSWORD", "")
DB_NAME = os.getenv("DB_NAME", "ev_charging_db")

TS_OUT = "%Y-%m-%d %H:%M"
TS_IN_CANDIDATES = ("%Y-%m-%d %H:%M", "%Y-%m-%d %H:%M:%S")

ALLOWED_POINT_STATUSES = {"available", "reserved", "charging", "offline", "malfunction"}

REQUIRED_TABLES = {
    "User",
    "Station",
    "Charger",
    "PointStatusTransition",
    "ChargingEvent",
    "History",
    "ChargingSession",
    "Transaction",
    "Rating",
    "Booking",
}
OPTIONAL_TABLES = {"Booking"}

app = FastAPI()

_cors_raw = os.getenv("CORS_ALLOW_ORIGINS", "*")
_cors_origins = [o.strip() for o in _cors_raw.split(",") if o.strip()]
if not _cors_origins:
    _cors_origins = ["*"]

app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class ApiError(Exception):
    def __init__(self, status_code: int, error: str, debuginfo: str = ""):
        self.status_code = status_code
        self.error = error
        self.debuginfo = debuginfo
        super().__init__(error)


def _now() -> datetime:
    return datetime.now()


def _ts(dt: datetime) -> str:
    return dt.strftime(TS_OUT)


def _as_str(x: Any) -> str:
    if x is None:
        return ""
    return str(x)


def _originator_ip(req: Request) -> str:
    return req.client.host if req.client else "unknown"


def _error_log(req: Request, status_code: int, error: str, debuginfo: str) -> Dict[str, Any]:
    return {
        "call": str(req.url),
        "timeref": _ts(_now()),
        "originator": _originator_ip(req),
        "return_code": int(status_code),
        "error": error,
        "debuginfo": debuginfo or "",
    }


@app.exception_handler(ApiError)
async def _handle_api_error(req: Request, exc: ApiError):
    return JSONResponse(
        status_code=exc.status_code,
        content=_error_log(req, exc.status_code, exc.error, exc.debuginfo),
    )


# IMPORTANT: make 404 return the required error log object (instead of FastAPI default)
@app.exception_handler(FastAPIHTTPException)
async def _handle_http_exception(req: Request, exc: FastAPIHTTPException):
    code = int(exc.status_code)
    detail = _as_str(exc.detail)

    if code == 404:
        return JSONResponse(status_code=404, content=_error_log(req, 404, "Not found", detail))

    if code == 400:
        return JSONResponse(status_code=400, content=_error_log(req, 400, "Bad request", detail))

    # For any other HTTPException, keep error-log format for safety
    return JSONResponse(status_code=code, content=_error_log(req, code, "Error", detail))


@app.exception_handler(Exception)
async def _handle_unexpected(req: Request, exc: Exception):
    return JSONResponse(
        status_code=500,
        content=_error_log(req, 500, "Internal server error", repr(exc)),
    )


def _parse_dt(s: str) -> datetime:
    s = str(s).strip()
    for fmt in TS_IN_CANDIDATES:
        try:
            return datetime.strptime(s, fmt)
        except Exception:
            pass
    raise ApiError(400, "Bad request", "starttime/endtime must be in 'YYYY-MM-DD HH:MM' or 'YYYY-MM-DD HH:MM:SS' format")


def _parse_yyyymmdd(s: str) -> datetime:
    if len(s) != 8 or not s.isdigit():
        raise ApiError(400, "Bad request", f"Invalid date format: {s} (expected YYYYMMDD)")
    return datetime.strptime(s, "%Y%m%d")


def _range_from_to(from_s: str, to_s: str) -> Tuple[datetime, datetime]:
    start = _parse_yyyymmdd(from_s)
    end = _parse_yyyymmdd(to_s) + timedelta(days=1)
    if end <= start:
        raise ApiError(400, "Bad request", "Invalid date range: to must be >= from")
    return start, end


def _csv_response(rows: List[Dict[str, Any]], fieldnames: List[str]) -> PlainTextResponse:
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=fieldnames, extrasaction="ignore", delimiter=",", lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow({k: r.get(k, "") for k in fieldnames})
    return PlainTextResponse(content=buf.getvalue(), media_type="text/csv")


def _validate_status(status: str) -> str:
    s = _as_str(status).strip()
    if s not in ALLOWED_POINT_STATUSES:
        # PDF typo fixed: 401 -> 400
        raise ApiError(400, "Bad request", f"Invalid status: {s}. Allowed: {sorted(ALLOWED_POINT_STATUSES)}")
    return s


def _get_conn():
    try:
        return mysql.connector.connect(
            host=DB_HOST,
            port=DB_PORT,
            user=DB_USER,
            password=DB_PASSWORD,
            database=DB_NAME,
            autocommit=False,
        )
    except Exception as e:
        raise ApiError(400, "Database connection failed", repr(e))


def _table_exists(conn, name: str) -> bool:
    cur = conn.cursor()
    cur.execute(
        "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=%s AND table_name=%s",
        (DB_NAME, name),
    )
    return int(cur.fetchone()[0]) > 0


def _require_schema(conn, allow_optional: bool = True) -> None:
    required = set(REQUIRED_TABLES)
    if allow_optional:
        required -= OPTIONAL_TABLES
    missing = [t for t in sorted(required) if not _table_exists(conn, t)]
    if missing:
        raise ApiError(400, "Database schema missing", f"Missing tables: {missing}. Load database/schema.sql first.")


def _require_booking_table(conn) -> None:
    if not _table_exists(conn, "Booking"):
        raise ApiError(400, "Database schema missing", "Missing tables: ['Booking']. Load database/schema.sql first.")


def _get_point_row(conn, pointid: str) -> Optional[Dict[str, Any]]:
    cur = conn.cursor(dictionary=True)
    cur.execute(
        """
        SELECT
            charger_id AS pointid,
            lon,
            lat,
            status,
            cap,
            reservation_end_time,
            kwh_price
        FROM Charger
        WHERE charger_id = %s
        """,
        (pointid,),
    )
    return cur.fetchone()


def _point_to_points_item(row: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "providerName": _as_str(row.get("provider_name") or PROVIDER_NAME),
        "pointid": _as_str(row["pointid"]),
        "lon": _as_str(row.get("lon")),
        "lat": _as_str(row.get("lat")),
        "status": _as_str(row.get("status")),
        "cap": int(row["cap"]) if row.get("cap") is not None else None,
        "stationId": _as_str(row.get("station_id")),
        "stationName": _as_str(row.get("station_name")),
        "stationAddress": _as_str(row.get("station_address")),
        "kwhPrice": float(row.get("kwh_price")) if row.get("kwh_price") is not None else None,
        "reservationEndTime": _ts(row.get("reservation_end_time")) if row.get("reservation_end_time") is not None else "",
    }


def _point_to_points_compact_item(row: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "providerName": _as_str(row.get("provider_name") or PROVIDER_NAME),
        "pointid": _as_str(row["pointid"]),
        "lon": _as_str(row.get("lon")),
        "lat": _as_str(row.get("lat")),
        "status": _as_str(row.get("status")),
        "cap": int(row["cap"]) if row.get("cap") is not None else None,
    }


def _point_to_point_item(row: Dict[str, Any]) -> Dict[str, Any]:
    reservation_end = row.get("reservation_end_time")

    # If not reserved -> current datetime
    if row.get("status") == "reserved" and reservation_end is not None:
        reservation_end_s = _ts(reservation_end)
    else:
        reservation_end_s = _ts(_now())

    return {
        "pointid": _as_str(row["pointid"]),
        "lon": _as_str(row.get("lon")),
        "lat": _as_str(row.get("lat")),
        "status": _as_str(row.get("status")),
        "cap": int(row["cap"]) if row.get("cap") is not None else None,
        "reservationendtime": reservation_end_s,
        "kwhprice": float(row["kwh_price"]) if row.get("kwh_price") is not None else None,
    }


def _fetch_points_rows(conn, status: Optional[str]) -> List[Dict[str, Any]]:
    cur = conn.cursor(dictionary=True)

    if status:
        raw = [x.strip() for x in str(status).split(",") if x.strip()]
        statuses = [_validate_status(x) for x in raw]
        if len(statuses) == 1:
            cur.execute(
                """
            SELECT
                c.charger_id AS pointid,
                c.provider_name,
                c.lon,
                c.lat,
                c.status,
                c.cap,
                c.kwh_price,
                c.reservation_end_time,
                c.station_id,
                s.name AS station_name,
                s.address AS station_address
            FROM Charger c
            LEFT JOIN Station s ON s.station_id = c.station_id
            WHERE c.status = %s
            ORDER BY c.charger_id
                """,
                (statuses[0],),
            )
        else:
            placeholders = ",".join(["%s"] * len(statuses))
            cur.execute(
                f"""
                SELECT
                    c.charger_id AS pointid,
                    c.provider_name,
                    c.lon,
                    c.lat,
                    c.status,
                    c.cap,
                    c.kwh_price,
                    c.reservation_end_time,
                    c.station_id,
                    s.name AS station_name,
                    s.address AS station_address
                FROM Charger c
                LEFT JOIN Station s ON s.station_id = c.station_id
                WHERE c.status IN ({placeholders})
                ORDER BY c.charger_id
                """,
                tuple(statuses),
            )
    else:
        cur.execute(
            """
            SELECT
                c.charger_id AS pointid,
                c.provider_name,
                c.lon,
                c.lat,
                c.status,
                c.cap,
                c.kwh_price,
                c.reservation_end_time,
                c.station_id,
                s.name AS station_name,
                s.address AS station_address
            FROM Charger c
            LEFT JOIN Station s ON s.station_id = c.station_id
            ORDER BY c.charger_id
            """
        )

    rows = cur.fetchall()

    # refresh state for expired reservations and active bookings
    booking_enabled = _table_exists(conn, "Booking")
    refreshed: List[Dict[str, Any]] = []
    for r in rows:
        pointid = _as_str(r.get("pointid"))
        reservation_end = r.get("reservation_end_time")
        now = _now()

        # auto-release if reservation expired
        if r.get("status") in {"reserved", "charging"} and reservation_end is not None:
            if reservation_end <= now:
                cur.execute(
                    "UPDATE Charger SET status='available', reservation_end_time=NULL WHERE charger_id=%s",
                    (pointid,),
                )
                r["status"] = "available"
                r["reservation_end_time"] = None

        # if charging without reservation window, cap to max minutes
        if r.get("status") == "charging" and r.get("reservation_end_time") is None:
            cur.execute(
                "UPDATE Charger SET reservation_end_time=%s WHERE charger_id=%s",
                (_now() + timedelta(minutes=MAX_RESERVE_MINUTES), pointid),
            )
            r["reservation_end_time"] = _now() + timedelta(minutes=MAX_RESERVE_MINUTES)

        # enforce active booking window as reserved
        if booking_enabled:
            active_booking = _get_active_booking(conn, pointid)
            if active_booking:
                end_t = active_booking.get("end_time")
                if r.get("status") != "reserved" or r.get("reservation_end_time") != end_t:
                    cur.execute(
                        "UPDATE Charger SET status='reserved', reservation_end_time=%s WHERE charger_id=%s",
                        (end_t, pointid),
                    )
                    r["status"] = "reserved"
                    r["reservation_end_time"] = end_t
        refreshed.append(r)

    conn.commit()
    return refreshed


def _fetch_stations_for_match(conn) -> List[Dict[str, Any]]:
    cur = conn.cursor(dictionary=True)
    cur.execute("SELECT station_id, latitude, longitude FROM Station")
    return cur.fetchall()


def _nearest_station_id(stations: List[Dict[str, Any]], lon: Optional[float], lat: Optional[float]) -> Optional[int]:
    if lon is None or lat is None or not stations:
        return None
    best_id = None
    best_dist = None
    for s in stations:
        try:
            slat = float(s.get("latitude"))
            slon = float(s.get("longitude"))
        except Exception:
            continue
        d = (slat - lat) ** 2 + (slon - lon) ** 2
        if best_dist is None or d < best_dist:
            best_dist = d
            best_id = s.get("station_id")
    return int(best_id) if best_id is not None else None


def _load_station_map(full_json_path: str) -> Dict[int, Dict[str, Any]]:
    try:
        if not os.path.exists(full_json_path):
            return {}
        with open(full_json_path, "r", encoding="utf-8") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            return {}
        stations = data.get("stations", [])
        if not isinstance(stations, list):
            return {}
        out: Dict[int, Dict[str, Any]] = {}
        for st in stations:
            try:
                sid = int(st.get("station_id"))
            except Exception:
                continue
            out[sid] = st
        return out
    except Exception:
        return {}


def _charger_to_connector_item(row: Dict[str, Any]) -> Dict[str, Any]:
    status = _as_str(row.get("status"))
    cap = row.get("cap")
    return {
        "id": _as_str(row.get("charger_id")),
        "type": _as_str(row.get("provider_name")) or "Charger",
        "powerKw": int(float(cap)) if cap not in (None, "") else 0,
        "available": status == "available",
        "status": status,
    }


def _station_item_from_rows(station_row: Dict[str, Any], charger_rows: List[Dict[str, Any]]) -> Dict[str, Any]:
    connectors = [_charger_to_connector_item(r) for r in charger_rows]
    available = sum(1 for c in connectors if c.get("available"))
    total = len(connectors)
    max_kw = max([c.get("powerKw", 0) for c in connectors], default=0)

    prices = [
        float(r.get("kwh_price"))
        for r in charger_rows
        if r.get("kwh_price") not in (None, "")
    ]
    price_per_kwh = float(sum(prices) / len(prices)) if prices else 0.0

    return {
        "stationId": _as_str(station_row.get("station_id")),
        "name": _as_str(station_row.get("name")),
        "address": _as_str(station_row.get("address")),
        "city": _as_str(station_row.get("city")),
        "lat": float(station_row.get("latitude") or 0),
        "lon": float(station_row.get("longitude") or 0),
        "operatorName": _as_str(station_row.get("operator_name")),
        "status": bool(station_row.get("status")),
        "available": int(available),
        "total": int(total),
        "maxKw": int(max_kw),
        "pricePerKwh": float(price_per_kwh),
        "chargers": connectors,
    }


def _parse_user_id(body: Dict[str, Any]) -> int:
    uid = body.get("user_id", body.get("userId", 1))
    try:
        return int(uid)
    except Exception:
        raise ApiError(400, "Bad request", f"Invalid user_id: {uid}")


def _get_next_booking(conn, pointid: str) -> Optional[Dict[str, Any]]:
    if not _table_exists(conn, "Booking"):
        return None
    cur = conn.cursor(dictionary=True)
    cur.execute(
        """
        SELECT booking_id, start_time, end_time
        FROM Booking
        WHERE charger_id=%s AND status='booked' AND start_time > %s
        ORDER BY start_time ASC
        LIMIT 1
        """,
        (pointid, _now()),
    )
    return cur.fetchone()


def _get_active_booking(conn, pointid: str) -> Optional[Dict[str, Any]]:
    if not _table_exists(conn, "Booking"):
        return None
    cur = conn.cursor(dictionary=True)
    cur.execute(
        """
        SELECT booking_id, start_time, end_time
        FROM Booking
        WHERE charger_id=%s AND status='booked' AND start_time <= %s AND end_time > %s
        ORDER BY start_time ASC
        LIMIT 1
        """,
        (pointid, _now(), _now()),
    )
    return cur.fetchone()


def _get_active_booking_for_user(conn, user_id: int, pointid: str) -> Optional[Dict[str, Any]]:
    if not _table_exists(conn, "Booking"):
        return None
    cur = conn.cursor(dictionary=True)
    cur.execute(
        """
        SELECT booking_id, start_time, end_time
        FROM Booking
        WHERE user_id=%s AND charger_id=%s AND status='booked'
          AND start_time <= %s AND end_time > %s
        ORDER BY start_time DESC
        LIMIT 1
        """,
        (user_id, pointid, _now(), _now()),
    )
    return cur.fetchone()


def _get_next_booking_for_user(conn, user_id: int, pointid: str) -> Optional[Dict[str, Any]]:
    if not _table_exists(conn, "Booking"):
        return None
    cur = conn.cursor(dictionary=True)
    cur.execute(
        """
        SELECT booking_id, start_time, end_time
        FROM Booking
        WHERE user_id=%s AND charger_id=%s AND status='booked' AND start_time > %s
        ORDER BY start_time ASC
        LIMIT 1
        """,
        (user_id, pointid, _now()),
    )
    return cur.fetchone()


def _log_transition(conn, pointid: str, old_state: str, new_state: str, when: Optional[datetime] = None) -> None:
    old_s = _validate_status(old_state)
    new_s = _validate_status(new_state)
    when = when or _now()
    cur = conn.cursor()
    cur.execute(
        "INSERT INTO PointStatusTransition (pointid, timeref, old_state, new_state) VALUES (%s, %s, %s, %s)",
        (pointid, when, old_s, new_s),
    )


@app.get("/api/admin/healthcheck")
def admin_healthcheck(req: Request):
    conn = _get_conn()
    try:
        _require_schema(conn)
        cur = conn.cursor()
        cur.execute("SELECT COUNT(*) FROM Charger")
        n_points = int(cur.fetchone()[0])
        cur.execute("SELECT COUNT(*) FROM Charger WHERE status <> 'offline'")
        n_online = int(cur.fetchone()[0])
        cur.execute("SELECT COUNT(*) FROM Charger WHERE status = 'offline'")
        n_offline = int(cur.fetchone()[0])
        conn.commit()
        return {
            "status": "OK",
            "dbconnection": f"mysql://{DB_USER}@{DB_HOST}:{DB_PORT}/{DB_NAME}",
            "n_charge_points": n_points,
            "n_charge_points_online": n_online,
            "n_charge_points_offline": n_offline,
        }
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(400, "Database operation failed", repr(e))
    finally:
        conn.close()


@app.post("/api/admin/resetpoints")
def admin_resetpoints(req: Request):
    conn = _get_conn()
    try:
        _require_schema(conn)
        path = os.getenv("RESET_POINTS_JSON_PATH", RESET_POINTS_JSON_PATH)
        if not os.path.exists(path):
            raise ApiError(400, "Bad request", f"Reset points json not found: {path}")

        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)

        if not isinstance(data, list):
            raise ApiError(400, "Bad request", "resetpoints.json must contain a JSON array")

        cur = conn.cursor()
        stations = _fetch_stations_for_match(conn)
        station_ids = {int(s.get("station_id")) for s in stations if s.get("station_id") is not None}
        full_path = os.path.join(os.path.dirname(path), "resetpoints_full.json")
        station_map = _load_station_map(full_path)

        # Collect station coords from items for fallback station creation.
        station_coords: Dict[int, Tuple[float, float]] = {}
        for item in data:
            if not isinstance(item, dict):
                continue
            sid_raw = item.get("station_id", item.get("stationId"))
            if sid_raw in (None, ""):
                continue
            try:
                sid = int(sid_raw)
            except Exception:
                continue
            if sid in station_coords:
                continue
            try:
                lon = float(item.get("lon"))
                lat = float(item.get("lat"))
                station_coords[sid] = (lat, lon)
            except Exception:
                continue

        # Ensure stations exist for any station_id present in resetpoints.json
        for sid in sorted(station_coords.keys()):
            if sid in station_ids:
                continue
            st = station_map.get(sid)
            if st:
                name = _as_str(st.get("name") or f"Station {sid}")
                address = st.get("address")
                city = st.get("city")
                lat = float(st.get("latitude") or station_coords[sid][0])
                lon = float(st.get("longitude") or station_coords[sid][1])
                operator_name = st.get("operator_name")
                status = 1 if st.get("status") in (True, 1, "1") else 0
            else:
                name = f"Station {sid}"
                address = None
                city = None
                lat, lon = station_coords[sid]
                operator_name = None
                status = 1
            cur.execute(
                """
                INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status)
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
                ON DUPLICATE KEY UPDATE
                    name=VALUES(name),
                    address=VALUES(address),
                    city=VALUES(city),
                    latitude=VALUES(latitude),
                    longitude=VALUES(longitude),
                    operator_name=VALUES(operator_name),
                    status=VALUES(status)
                """,
                (sid, name, address, city, lat, lon, operator_name, status),
            )
            station_ids.add(sid)

        # ✅ Ensure reset makes DB match the JSON exactly
        # Some schemas have FK constraints (e.g., PointStatusLog -> Charger).
        cur.execute("SET FOREIGN_KEY_CHECKS=0")
        cur.execute("TRUNCATE TABLE PointStatusTransition")
        if _table_exists(conn, "PointStatusLog"):
            cur.execute("TRUNCATE TABLE PointStatusLog")
        cur.execute("TRUNCATE TABLE ChargingEvent")
        cur.execute("TRUNCATE TABLE Charger")
        cur.execute("SET FOREIGN_KEY_CHECKS=1")

        for item in data:
            if not isinstance(item, dict):
                raise ApiError(400, "Bad request", "Invalid JSON item (expected object)")

            pointid = _as_str(item.get("pointid")).strip()
            if not pointid:
                raise ApiError(400, "Bad request", "Missing pointid in resetpoints.json")

            lon = item.get("lon")
            lat = item.get("lat")
            status = _validate_status(item.get("status"))
            cap = item.get("cap")
            cap_i = int(cap) if cap not in (None, "") else DEFAULT_CAP_KW
            station_id = item.get("station_id", item.get("stationId", None))
            try:
                station_id_i = int(station_id) if station_id not in (None, "") else None
            except Exception:
                station_id_i = None
            if station_id_i is None:
                try:
                    station_id_i = _nearest_station_id(
                        stations,
                        float(lon) if lon not in (None, "") else None,
                        float(lat) if lat not in (None, "") else None,
                    )
                except Exception:
                    station_id_i = None
            if station_id_i is not None and station_id_i not in station_ids:
                station_id_i = None

            cur.execute(
                """
                INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id)
                VALUES (%s, %s, %s, %s, %s, %s, %s, NULL, NULL)
                """,
                (pointid, PROVIDER_NAME, lon, lat, status, cap_i, DEFAULT_KWH_PRICE),
            )
            if station_id_i is not None:
                cur.execute(
                    "UPDATE Charger SET station_id=%s WHERE charger_id=%s",
                    (station_id_i, pointid),
                )

        conn.commit()
        # ✅ Success code per spec: 200
        return JSONResponse(status_code=200, content={})
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/admin/addpoints")
async def admin_addpoints(req: Request, file: UploadFile = File(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)

        # ✅ Strict as spec
        if file.content_type != "text/csv":
            raise ApiError(400, "Bad request", f"Invalid content_type: {file.content_type} (expected text/csv)")

        raw = await file.read()
        text = raw.decode("utf-8", errors="replace")
        reader = csv.DictReader(io.StringIO(text), delimiter=",")

        required = {"pointid", "lon", "lat", "status", "cap"}
        if not reader.fieldnames or not required.issubset(set(reader.fieldnames)):
            raise ApiError(400, "Bad request", f"CSV must include columns: {sorted(required)}")

        cur = conn.cursor()
        stations = _fetch_stations_for_match(conn)
        station_ids = {int(s.get("station_id")) for s in stations if s.get("station_id") is not None}
        for row in reader:
            pointid = _as_str(row.get("pointid")).strip()
            if not pointid:
                raise ApiError(400, "Bad request", "CSV row missing pointid")

            lon = row.get("lon")
            lat = row.get("lat")
            status = _validate_status(row.get("status"))
            cap = row.get("cap")
            cap_i = int(float(cap)) if cap not in (None, "") else DEFAULT_CAP_KW
            station_id = row.get("station_id") or row.get("stationId")
            try:
                station_id_i = int(station_id) if station_id not in (None, "") else None
            except Exception:
                station_id_i = None
            if station_id_i is None:
                try:
                    station_id_i = _nearest_station_id(
                        stations,
                        float(lon) if lon not in (None, "") else None,
                        float(lat) if lat not in (None, "") else None,
                    )
                except Exception:
                    station_id_i = None
            if station_id_i is not None and station_id_i not in station_ids:
                station_id_i = None

            cur.execute(
                """
                INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id)
                VALUES (%s, %s, %s, %s, %s, %s, %s, NULL, NULL)
                ON DUPLICATE KEY UPDATE
                    provider_name=VALUES(provider_name),
                    lon=VALUES(lon),
                    lat=VALUES(lat),
                    status=VALUES(status),
                    cap=VALUES(cap),
                    kwh_price=VALUES(kwh_price)
                """,
                (pointid, PROVIDER_NAME, lon, lat, status, cap_i, DEFAULT_KWH_PRICE),
            )
            if station_id_i is not None:
                cur.execute(
                    "UPDATE Charger SET station_id=%s WHERE charger_id=%s",
                    (station_id_i, pointid),
                )

        conn.commit()
        return JSONResponse(status_code=200, content={})
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/points")
def get_points(req: Request, status: Optional[str] = None, format: str = "json", user_id: Optional[int] = None):
    conn = _get_conn()
    try:
        _require_schema(conn)
        refreshed = _fetch_points_rows(conn, status)
        items = [_point_to_points_compact_item(r) for r in refreshed]

        if format.lower() == "csv":
            fieldnames = ["providerName", "pointid", "lon", "lat", "status", "cap"]
            return _csv_response(items, fieldnames)

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/points_full")
def get_points_full(req: Request, status: Optional[str] = None, format: str = "json", user_id: Optional[int] = None):
    conn = _get_conn()
    try:
        _require_schema(conn)
        refreshed = _fetch_points_rows(conn, status)

        booking_enabled = _table_exists(conn, "Booking")
        uid = int(user_id) if user_id is not None else None
        items = []
        for r in refreshed:
            item = _point_to_points_item(r)
            if booking_enabled:
                next_b = _get_next_booking(conn, _as_str(r.get("pointid")))
                if next_b:
                    item["nextBookingStart"] = _ts(next_b.get("start_time"))
                    item["nextBookingEnd"] = _ts(next_b.get("end_time"))
                else:
                    item["nextBookingStart"] = ""
                    item["nextBookingEnd"] = ""
            else:
                item["nextBookingStart"] = ""
                item["nextBookingEnd"] = ""
            if booking_enabled and uid is not None:
                my_b = _get_active_booking_for_user(conn, uid, _as_str(r.get("pointid")))
                if my_b:
                    item["myActiveBooking"] = True
                    item["myBookingId"] = int(my_b.get("booking_id"))
                    item["myBookingStart"] = _ts(my_b.get("start_time"))
                    item["myBookingEnd"] = _ts(my_b.get("end_time"))
                else:
                    next_my = _get_next_booking_for_user(conn, uid, _as_str(r.get("pointid")))
                    if next_my:
                        item["myActiveBooking"] = True
                        item["myBookingId"] = int(next_my.get("booking_id"))
                        item["myBookingStart"] = _ts(next_my.get("start_time"))
                        item["myBookingEnd"] = _ts(next_my.get("end_time"))
                    else:
                        item["myActiveBooking"] = False
                        item["myBookingId"] = None
                        item["myBookingStart"] = ""
                        item["myBookingEnd"] = ""
            else:
                item["myActiveBooking"] = False
                item["myBookingId"] = None
                item["myBookingStart"] = ""
                item["myBookingEnd"] = ""
            items.append(item)

        if format.lower() == "csv":
            fieldnames = ["providerName", "pointid", "lon", "lat", "status", "cap"]
            return _csv_response(items, fieldnames)

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/stations")
def get_stations(req: Request):
    conn = _get_conn()
    try:
        _require_schema(conn)
        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT station_id, name, address, city, latitude, longitude, operator_name, status
            FROM Station
            ORDER BY station_id
            """
        )
        stations = cur.fetchall()
        if not stations:
            return []

        station_ids = [s["station_id"] for s in stations]
        chargers_by_station: Dict[Any, List[Dict[str, Any]]] = {sid: [] for sid in station_ids}

        placeholders = ",".join(["%s"] * len(station_ids))
        cur.execute(
            f"""
            SELECT charger_id, provider_name, status, cap, kwh_price, station_id
            FROM Charger
            WHERE station_id IN ({placeholders})
            ORDER BY station_id, charger_id
            """,
            station_ids,
        )
        for row in cur.fetchall():
            chargers_by_station[row["station_id"]].append(row)

        return [_station_item_from_rows(s, chargers_by_station.get(s["station_id"], [])) for s in stations]
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/station/{station_id}")
def get_station(req: Request, station_id: str):
    conn = _get_conn()
    try:
        _require_schema(conn)
        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT station_id, name, address, city, latitude, longitude, operator_name, status
            FROM Station
            WHERE station_id = %s
            """,
            (station_id,),
        )
        station = cur.fetchone()
        if not station:
            raise ApiError(404, "Not found", f"Station not found: {station_id}")

        cur.execute(
            """
            SELECT charger_id, provider_name, status, cap, kwh_price, station_id
            FROM Charger
            WHERE station_id = %s
            ORDER BY charger_id
            """,
            (station_id,),
        )
        chargers = cur.fetchall()
        return _station_item_from_rows(station, chargers)
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/bookings/{pointid}")
def bookings_for_point(req: Request, pointid: str):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")
        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT start_time, end_time
            FROM Booking
            WHERE charger_id=%s AND status='booked' AND end_time > %s
            ORDER BY start_time ASC
            """,
            (pointid, _now()),
        )
        rows = cur.fetchall()
        return [
            {
                "starttime": _ts(r["start_time"]),
                "endtime": _ts(r["end_time"]),
            }
            for r in rows
        ]
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/my_bookings")
def my_bookings(req: Request, user_id: Optional[int] = None):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        uid = int(user_id or 1)
        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT b.booking_id, b.station_id, b.charger_id, b.start_time, b.end_time, s.name AS station_name, s.address AS station_address
            FROM Booking b
            LEFT JOIN Station s ON s.station_id = b.station_id
            WHERE b.user_id=%s AND b.status='booked' AND b.end_time > %s
            ORDER BY b.start_time ASC
            """,
            (uid, _now()),
        )
        rows = cur.fetchall()
        return [
            {
                "bookingId": int(r["booking_id"]),
                "stationId": _as_str(r.get("station_id")),
                "chargerId": _as_str(r.get("charger_id")),
                "stationName": _as_str(r.get("station_name")),
                "stationAddress": _as_str(r.get("station_address")),
                "starttime": _ts(r["start_time"]),
                "endtime": _ts(r["end_time"]),
            }
            for r in rows
        ]
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/bookings")
async def create_booking(req: Request, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        user_id = _parse_user_id(body)
        station_id_raw = body.get("station_id", body.get("stationId"))
        pointid = _as_str(body.get("pointid") or body.get("charger_id") or body.get("pointId")).strip()
        if station_id_raw is None or not pointid:
            raise ApiError(400, "Bad request", "Missing station_id or pointid")
        station_id = int(station_id_raw)

        start_dt = _parse_dt(body.get("starttime"))
        end_dt = _parse_dt(body.get("endtime"))
        if end_dt <= start_dt:
            raise ApiError(400, "Bad request", "endtime must be after starttime")
        if start_dt < _now():
            raise ApiError(400, "Bad request", "starttime must be in the future")
        if (end_dt - start_dt) > timedelta(minutes=MAX_RESERVE_MINUTES):
            raise ApiError(400, "Bad request", f"Booking max is {MAX_RESERVE_MINUTES} minutes")

        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor()
        # Block overlap with current busy window (charging/reserved)
        cur.execute(
            "SELECT status, reservation_end_time FROM Charger WHERE charger_id=%s",
            (pointid,),
        )
        row = cur.fetchone()
        if row:
            status_now = _as_str(row[0])
            res_end = row[1]
            if status_now in {"charging", "reserved"} and res_end is not None:
                if not (res_end <= start_dt or res_end <= _now()):
                    if start_dt < res_end:
                        raise ApiError(409, "Conflict", "Charger is busy in this time window")

        cur.execute(
            """
            SELECT COUNT(*)
            FROM Booking
            WHERE charger_id=%s AND status='booked'
              AND NOT (end_time <= %s OR start_time >= %s)
            """,
            (pointid, start_dt, end_dt),
        )
        if int(cur.fetchone()[0]) > 0:
            raise ApiError(409, "Conflict", "Overlapping booking exists")

        cur.execute(
            """
            INSERT INTO Booking (user_id, station_id, charger_id, start_time, end_time, status)
            VALUES (%s, %s, %s, %s, %s, 'booked')
            """,
            (user_id, station_id, pointid, start_dt, end_dt),
        )
        booking_id = int(cur.lastrowid)
        conn.commit()
        return {"bookingId": booking_id}
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/next_booking/{pointid}")
def next_booking(req: Request, pointid: str):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")
        row = _get_next_booking(conn, pointid)
        if not row:
            return {}
        return {
            "starttime": _ts(row.get("start_time")),
            "endtime": _ts(row.get("end_time")),
        }
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/active_booking")
def active_booking(req: Request, user_id: Optional[int] = None, pointid: Optional[str] = None):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        uid = int(user_id or 1)
        pid = _as_str(pointid).strip()
        if not pid:
            raise ApiError(400, "Bad request", "Missing pointid")
        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT booking_id, start_time, end_time
            FROM Booking
            WHERE user_id=%s AND charger_id=%s AND status='booked'
              AND start_time <= %s AND end_time > %s
            ORDER BY start_time DESC
            LIMIT 1
            """,
            (uid, pid, _now(), _now()),
        )
        row = cur.fetchone()
        if not row:
            return {}
        return {
            "bookingId": int(row["booking_id"]),
            "starttime": _ts(row["start_time"]),
            "endtime": _ts(row["end_time"]),
        }
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/cancel_booking")
async def cancel_booking(req: Request, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)
        _require_booking_table(conn)
        booking_id = body.get("booking_id", body.get("bookingId"))
        if booking_id is None:
            raise ApiError(400, "Bad request", "Missing booking_id")
        bid = int(booking_id)

        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT booking_id, charger_id, end_time, status
            FROM Booking
            WHERE booking_id=%s
            """,
            (bid,),
        )
        row = cur.fetchone()
        if not row:
            raise ApiError(404, "Not found", f"Booking not found: {bid}")
        if _as_str(row.get("status")) != "booked":
            return {"bookingId": bid, "status": _as_str(row.get("status"))}

        cur2 = conn.cursor()
        cur2.execute(
            "UPDATE Booking SET status='cancelled' WHERE booking_id=%s",
            (bid,),
        )

        # If charger was reserved for this booking, free it.
        pointid = _as_str(row.get("charger_id"))
        end_t = row.get("end_time")
        cur2.execute(
            """
            UPDATE Charger
            SET status='available', reservation_end_time=NULL
            WHERE charger_id=%s AND status='reserved' AND reservation_end_time=%s
            """,
            (pointid, end_t),
        )
        conn.commit()
        return {"bookingId": bid, "status": "cancelled"}
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/transactions")
def get_transactions(req: Request, user_id: Optional[int] = None, from_s: Optional[str] = None, to_s: Optional[str] = None):
    conn = _get_conn()
    try:
        _require_schema(conn)
        uid = int(user_id or 1)

        date_filter = ""
        params: List[Any] = [uid]
        if from_s and to_s:
            start, end = _range_from_to(from_s, to_s)
            date_filter = "AND h.started_at >= %s AND h.started_at < %s"
            params.extend([start, end])

        cur = conn.cursor(dictionary=True)
        cur.execute(
            f"""
            SELECT
                h.history_id,
                h.started_at,
                h.ended_at,
                h.duration_minutes,
                h.station_name,
                h.charger_label,
                h.energy_kwh,
                h.price_per_kwh,
                h.total_cost,
                h.result_status,
                h.payment_status,
                t.payment_method
            FROM History h
            LEFT JOIN Transaction t ON t.transaction_id = h.transaction_id
            WHERE h.user_id = %s
            {date_filter}
            ORDER BY h.started_at DESC
            """,
            tuple(params),
        )
        rows = cur.fetchall()

        items = []
        for r in rows:
            result_status = _as_str(r.get("result_status"))
            payment_status = _as_str(r.get("payment_status"))
            payment_method = _as_str(r.get("payment_method")) or "Card"
            charger_label = _as_str(r.get("charger_label"))
            station_name = _as_str(r.get("station_name"))
            energy_kwh = float(r.get("energy_kwh") or 0)
            total_cost = float(r.get("total_cost") or 0)
            duration_minutes = int(r.get("duration_minutes") or 0)
            started_at = r.get("started_at")
            ended_at = r.get("ended_at") or r.get("started_at")
            if started_at and ended_at:
                duration_seconds = int((ended_at - started_at).total_seconds())
                if duration_seconds < 0:
                    duration_seconds = 0
            else:
                duration_seconds = 0

            kind = "refund" if payment_status == "refunded" or result_status == "cancelled" else "charge"
            if payment_status == "failed":
                status = "failed"
            elif payment_status in {"preauthorized", "pending"}:
                status = "pending"
            else:
                status = "success"

            title_prefix = "Refund" if kind == "refund" else "Charge"
            subtitle = (
                f"{energy_kwh:.1f} kWh • {payment_method}"
                if kind == "charge"
                else f"Cancelled session • {payment_method}"
            )
            amount_eur = f"{'+' if kind == 'refund' else ''}€{total_cost:.2f}"

            items.append(
                {
                    "kind": kind,
                    "status": status,
                    "date": _ts(r.get("ended_at") or r.get("started_at")),
                    "title": f"{title_prefix} — {charger_label}",
                    "subtitle": subtitle,
                    "amountEur": amount_eur,
                    "stationName": station_name,
                    "totalKwh": energy_kwh,
                    "costEur": total_cost,
                    "durationMinutes": duration_minutes,
                    "durationSeconds": duration_seconds,
                    "energySeries": [],
                }
            )

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/complete_session")
async def complete_session(req: Request, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)
        user_id = _parse_user_id(body)

        station_id_raw = body.get("station_id", body.get("stationId"))
        if station_id_raw is None:
            raise ApiError(400, "Bad request", "Missing station_id")
        try:
            station_id = int(station_id_raw)
        except Exception:
            raise ApiError(400, "Bad request", f"Invalid station_id: {station_id_raw}")

        pointid = _as_str(body.get("pointid") or body.get("charger_id") or body.get("pointId")).strip()
        if not pointid:
            raise ApiError(400, "Bad request", "Missing pointid")

        start_dt = _parse_dt(body.get("starttime"))
        end_dt = _parse_dt(body.get("endtime"))
        if end_dt <= start_dt:
            raise ApiError(400, "Bad request", "endtime must be after starttime")

        totalkwh = float(body.get("totalkwh", 0))
        kwhprice = float(body.get("kwhprice", 0))
        amount = float(body.get("amount", 0))
        startsoc = int(body.get("startsoc", 0))
        endsoc = int(body.get("endsoc", 0))

        status = _as_str(body.get("status") or "completed")
        payment_method = _as_str(body.get("payment_method") or "Card")
        payment_status = _as_str(body.get("payment_status") or "charged")
        stop_reason = _as_str(body.get("stop_reason") or "")

        duration_minutes = int((end_dt - start_dt).total_seconds() // 60)

        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT station_id, name
            FROM Station
            WHERE station_id = %s
            """,
            (station_id,),
        )
        station = cur.fetchone()
        if not station:
            raise ApiError(404, "Not found", f"Station not found: {station_id}")

        row = _get_point_row(conn, pointid)
        if not row:
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO Transaction (user_id, session_id, payment_method, amount, type, status, provider_reference)
            VALUES (%s, NULL, %s, %s, %s, %s, %s)
            """,
            (user_id, payment_method, amount, "charge", payment_status, "frontend"),
        )
        tx_id = int(cur.lastrowid)

        cur.execute(
            """
            INSERT INTO ChargingSession
            (user_id, charger_id, station_id, start_time, end_time, duration_minutes, energy_kwh, start_soc, end_soc,
             price_per_kwh, estimated_cost, final_cost, currency, transaction_id, status)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                user_id,
                pointid,
                station_id,
                start_dt,
                end_dt,
                duration_minutes,
                totalkwh,
                startsoc,
                endsoc,
                kwhprice,
                amount,
                amount,
                "EUR",
                tx_id,
                status,
            ),
        )
        session_id = int(cur.lastrowid)

        cur.execute(
            "UPDATE Transaction SET session_id=%s WHERE transaction_id=%s",
            (session_id, tx_id),
        )

        cur.execute(
            """
            INSERT INTO History
            (user_id, session_id, started_at, ended_at, duration_minutes, station_name, charger_label,
             energy_kwh, price_per_kwh, total_cost, result_status, stop_reason, transaction_id, payment_status)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                user_id,
                session_id,
                start_dt,
                end_dt,
                duration_minutes,
                _as_str(station.get("name")),
                pointid,
                totalkwh,
                kwhprice,
                amount,
                status,
                stop_reason or None,
                tx_id,
                payment_status,
            ),
        )

        # Update charger status based on active booking window (if any)
        old_status = _as_str(row.get("status"))
        active_booking = _get_active_booking(conn, pointid)
        if active_booking and active_booking.get("end_time") is not None:
            end_t = active_booking.get("end_time")
            cur.execute(
                "UPDATE Charger SET status='reserved', reservation_end_time=%s WHERE charger_id=%s",
                (end_t, pointid),
            )
            if old_status != "reserved":
                _log_transition(conn, pointid, old_status, "reserved", _now())
        else:
            cur.execute(
                "UPDATE Charger SET status=%s, reservation_end_time=NULL WHERE charger_id=%s",
                ("available", pointid),
            )
            if old_status != "available":
                _log_transition(conn, pointid, old_status, "available", _now())

        conn.commit()
        return {"sessionId": session_id, "transactionId": tx_id}
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/ratings")
async def submit_rating(req: Request, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)
        user_id = _parse_user_id(body)

        station_id_raw = body.get("station_id", body.get("stationId"))
        if station_id_raw is None:
            raise ApiError(400, "Bad request", "Missing station_id")
        station_id = int(station_id_raw)

        pointid = _as_str(body.get("pointid") or body.get("charger_id") or body.get("pointId"))
        rating = int(body.get("rating", 0))
        if rating < 1 or rating > 5:
            raise ApiError(400, "Bad request", "rating must be 1..5")
        comment = _as_str(body.get("comment") or "")

        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO Rating (user_id, station_id, charger_id, rating, comment, created_at)
            VALUES (%s, %s, %s, %s, %s, %s)
            """,
            (user_id, station_id, pointid or None, rating, comment or None, _now()),
        )
        conn.commit()
        return JSONResponse(status_code=200, content={})
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/point/{pointid}")
def get_point(req: Request, pointid: str):
    conn = _get_conn()
    try:
        _require_schema(conn)
        row = _get_point_row(conn, pointid)
        if not row:
            raise ApiError(404, "Not found", f"Point not found: {pointid}")
        return _point_to_point_item(row)
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/reserve/{pointid}")
def reserve_default(req: Request, pointid: str):
    return _reserve(req, pointid, None)


@app.post("/api/reserve/{pointid}/{minutes}")
def reserve_minutes(req: Request, pointid: str, minutes: int):
    return _reserve(req, pointid, minutes)


def _reserve(req: Request, pointid: str, minutes: Optional[int]):
    conn = _get_conn()
    try:
        _require_schema(conn)
        mins = 30 if minutes is None else int(minutes)
        if mins <= 0:
            raise ApiError(400, "Bad request", "minutes must be > 0")
        mins = min(MAX_RESERVE_MINUTES, mins)

        row = _get_point_row(conn, pointid)
        if not row:
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        current_status = _as_str(row.get("status"))
        if current_status != "available":
            return {"pointid": _as_str(pointid), "status": current_status, "reservationendtime": "1970-01-01 00:00"}

        end_time = _now() + timedelta(minutes=mins)
        cur = conn.cursor()
        cur.execute(
            "UPDATE Charger SET status='reserved', reservation_end_time=%s WHERE charger_id=%s",
            (end_time, pointid),
        )
        _log_transition(conn, pointid, "available", "reserved", _now())
        conn.commit()
        return {"pointid": _as_str(pointid), "status": "reserved", "reservationendtime": _ts(end_time)}
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/updpoint/{pointid}")
async def updpoint(req: Request, pointid: str, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)
        row = _get_point_row(conn, pointid)
        if not row:
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        new_status = body.get("status", None)
        new_price = body.get("kwhprice", None)

        if new_status is None and new_price is None:
            raise ApiError(400, "Bad request", "At least one of status or kwhprice must be provided")

        cur = conn.cursor()
        old_status = _as_str(row.get("status"))

        sets: List[str] = []
        params: List[Any] = []

        if new_status is not None:
            ns = _validate_status(new_status)
            sets.append("status=%s")
            params.append(ns)
            if ns in {"available", "offline", "malfunction"}:
                sets.append("reservation_end_time=NULL")
            if ns == "charging":
                # If there's an active booking window, reserve until its end; otherwise, reserve for max minutes.
                active_booking = _get_active_booking(conn, pointid)
                if active_booking and active_booking.get("end_time") is not None:
                    sets.append("reservation_end_time=%s")
                    params.append(active_booking.get("end_time"))
                else:
                    sets.append("reservation_end_time=%s")
                    params.append(_now() + timedelta(minutes=MAX_RESERVE_MINUTES))

        if new_price is not None:
            try:
                new_price_f = float(new_price)
            except Exception:
                raise ApiError(400, "Bad request", f"Invalid kwhprice: {new_price}")
            sets.append("kwh_price=%s")
            params.append(new_price_f)

        params.append(pointid)
        cur.execute(f"UPDATE Charger SET {', '.join(sets)} WHERE charger_id=%s", tuple(params))

        if new_status is not None:
            ns2 = _validate_status(new_status)
            if ns2 != old_status:
                _log_transition(conn, pointid, old_status, ns2, _now())

        conn.commit()

        row2 = _get_point_row(conn, pointid)
        return {
            "pointid": _as_str(pointid),
            "status": _as_str(row2.get("status")) if row2 else (ns if new_status is not None else old_status),
            "kwhprice": float(row2.get("kwh_price")) if row2 and row2.get("kwh_price") is not None else (float(new_price) if new_price is not None else None),
        }
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.post("/api/newsession")
async def newsession(req: Request, body: Dict[str, Any] = Body(...)):
    conn = _get_conn()
    try:
        _require_schema(conn)

        pid = body.get("id", None)
        if pid is None:
            pid = body.get("pointid", None)
        pointid = _as_str(pid).strip()
        if not pointid:
            raise ApiError(400, "Bad request", "Missing id (point id)")

        def req_field(name: str):
            if name not in body:
                raise ApiError(400, "Bad request", f"Missing field: {name}")
            return body[name]

        start_dt = _parse_dt(req_field("starttime"))
        end_dt = _parse_dt(req_field("endtime"))
        startsoc = int(req_field("startsoc"))
        endsoc = int(req_field("endsoc"))
        totalkwh = float(req_field("totalkwh"))
        kwhprice = float(req_field("kwhprice"))
        amount = float(req_field("amount"))

        if end_dt <= start_dt:
            raise ApiError(400, "Bad request", "endtime must be after starttime")

        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO ChargingEvent (pointid, starttime, endtime, startsoc, endsoc, totalkwh, kwhprice, amount)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (pointid, start_dt, end_dt, startsoc, endsoc, totalkwh, kwhprice, amount),
        )
        conn.commit()
        return JSONResponse(status_code=200, content={})
    except ApiError:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/sessions/{pointid}/{from_s}/{to_s}")
def sessions(req: Request, pointid: str, from_s: str, to_s: str, format: str = "json"):
    conn = _get_conn()
    try:
        _require_schema(conn)
        start, end = _range_from_to(from_s, to_s)

        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT starttime, endtime, startsoc, endsoc, totalkwh, kwhprice, amount
            FROM ChargingEvent
            WHERE pointid=%s AND starttime >= %s AND starttime < %s
            ORDER BY starttime DESC
            """,
            (pointid, start, end),
        )
        rows = cur.fetchall()
        items = [
            {
                "starttime": _ts(r["starttime"]),
                "endtime": _ts(r["endtime"]),
                "startsoc": int(r["startsoc"]),
                "endsoc": int(r["endsoc"]),
                "totalkwh": float(r["totalkwh"]),
                "kwhprice": float(r["kwhprice"]),
                "amount": float(r["amount"]),
            }
            for r in rows
        ]

        if not items:
            return JSONResponse(status_code=204, content=None)

        if format.lower() == "csv":
            fieldnames = ["starttime", "endtime", "startsoc", "endsoc", "totalkwh", "kwhprice", "amount"]
            return _csv_response(items, fieldnames)

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/pointstatus/{pointid}/{from_s}/{to_s}")
def pointstatus(req: Request, pointid: str, from_s: str, to_s: str, format: str = "json"):
    conn = _get_conn()
    try:
        _require_schema(conn)
        start, end = _range_from_to(from_s, to_s)

        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor(dictionary=True)
        cur.execute(
            """
            SELECT timeref, old_state, new_state
            FROM PointStatusTransition
            WHERE pointid=%s AND timeref >= %s AND timeref < %s
            ORDER BY timeref DESC
            """,
            (pointid, start, end),
        )
        rows = cur.fetchall()
        items = [
            {
                "timeref": _ts(r["timeref"]),
                "old_state": _as_str(r["old_state"]),
                "new_state": _as_str(r["new_state"]),
            }
            for r in rows
        ]

        if not items:
            return JSONResponse(status_code=204, content=None)

        if format.lower() == "csv":
            fieldnames = ["timeref", "old_state", "new_state"]
            return _csv_response(items, fieldnames)

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()
