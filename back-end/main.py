from __future__ import annotations

import csv
import io
import json
import os
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional, Tuple

import mysql.connector
from fastapi import Body, FastAPI, File, Request, UploadFile
from fastapi.responses import JSONResponse, PlainTextResponse

PROVIDER_NAME = os.getenv("PROVIDER_NAME", "bestPowerGR")
RESET_POINTS_JSON_PATH = os.getenv(
    "RESET_POINTS_JSON_PATH", "resetpoints.json")
MAX_RESERVE_MINUTES = int(os.getenv("MAX_RESERVE_MINUTES", "60"))

DB_HOST = os.getenv("DB_HOST", "127.0.0.1")
DB_PORT = int(os.getenv("DB_PORT", "3306"))
DB_USER = os.getenv("DB_USER", "root")
DB_PASSWORD = os.getenv("DB_PASSWORD", "")
DB_NAME = os.getenv("DB_NAME", "ev_charging_db")

TS_FMT = "%Y-%m-%d %H:%M"

app = FastAPI()


class ApiError(Exception):
    def __init__(self, status_code: int, error: str, debuginfo: str = ""):
        self.status_code = status_code
        self.error = error
        self.debuginfo = debuginfo
        super().__init__(error)


def _now() -> datetime:
    return datetime.now()


def _ts(dt: datetime) -> str:
    return dt.strftime(TS_FMT)


def _parse_yyyymmdd(s: str) -> datetime:
    if len(s) != 8 or not s.isdigit():
        raise ApiError(400, "Bad request",
                       f"Invalid date format: {s} (expected YYYYMMDD)")
    return datetime.strptime(s, "%Y%m%d")


def _range_from_to(from_s: str, to_s: str) -> Tuple[datetime, datetime]:
    start = _parse_yyyymmdd(from_s)
    end = _parse_yyyymmdd(to_s) + timedelta(days=1)
    if end <= start:
        raise ApiError(400, "Bad request",
                       "Invalid date range: to must be >= from")
    return start, end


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


@app.exception_handler(Exception)
async def _handle_unexpected(req: Request, exc: Exception):
    return JSONResponse(
        status_code=500,
        content=_error_log(req, 500, "Internal server error", repr(exc)),
    )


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


def _ensure_schema(conn) -> None:
    cur = conn.cursor()
    cur.execute(
        """
        CREATE TABLE IF NOT EXISTS PointStatusTransition (
            transition_id BIGINT AUTO_INCREMENT PRIMARY KEY,
            pointid VARCHAR(50) NOT NULL,
            timeref DATETIME NOT NULL,
            old_state VARCHAR(32) NOT NULL,
            new_state VARCHAR(32) NOT NULL,
            INDEX idx_pointid_time (pointid, timeref)
        )
        """
    )
    cur.execute(
        """
        CREATE TABLE IF NOT EXISTS ChargingEvent (
            event_id BIGINT AUTO_INCREMENT PRIMARY KEY,
            pointid VARCHAR(50) NOT NULL,
            starttime DATETIME NOT NULL,
            endtime DATETIME NOT NULL,
            startsoc INT NOT NULL,
            endsoc INT NOT NULL,
            totalkwh DECIMAL(12,3) NOT NULL,
            kwhprice DECIMAL(12,3) NOT NULL,
            amount DECIMAL(12,2) NOT NULL,
            INDEX idx_pointid_start (pointid, starttime)
        )
        """
    )
    conn.commit()


def _table_exists(conn, name: str) -> bool:
    cur = conn.cursor()
    cur.execute(
        "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=%s AND table_name=%s",
        (DB_NAME, name),
    )
    return int(cur.fetchone()[0]) > 0


def _fetchall_dict(cur) -> List[Dict[str, Any]]:
    cols = [c[0] for c in cur.description]
    rows = cur.fetchall()
    return [dict(zip(cols, row)) for row in rows]


def _as_str(x: Any) -> str:
    if x is None:
        return ""
    return str(x)


def _csv_response(rows: List[Dict[str, Any]], fieldnames: List[str]) -> PlainTextResponse:
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=fieldnames,
                       extrasaction="ignore", delimiter=",", lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow({k: r.get(k, "") for k in fieldnames})
    return PlainTextResponse(content=buf.getvalue(), media_type="text/csv")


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
    row = cur.fetchone()
    return row


def _point_to_points_item(row: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "providerName": PROVIDER_NAME,
        "pointid": _as_str(row["pointid"]),
        "lon": _as_str(row.get("lon")),
        "lat": _as_str(row.get("lat")),
        "status": _as_str(row.get("status")),
        "cap": int(row["cap"]) if row.get("cap") is not None else None,
    }


def _point_to_point_item(row: Dict[str, Any]) -> Dict[str, Any]:
    reservation_end = row.get("reservation_end_time")
    if row.get("status") != "reserved":
        reservation_end_s = _ts(_now())
    else:
        reservation_end_s = _ts(
            reservation_end) if reservation_end else _ts(_now())
    return {
        "pointid": _as_str(row["pointid"]),
        "lon": _as_str(row.get("lon")),
        "lat": _as_str(row.get("lat")),
        "status": _as_str(row.get("status")),
        "cap": int(row["cap"]) if row.get("cap") is not None else None,
        "reservationendtime": reservation_end_s,
        "kwhprice": float(row["kwh_price"]) if row.get("kwh_price") is not None else None,
    }


def _log_transition(conn, pointid: str, old_state: str, new_state: str, when: Optional[datetime] = None) -> None:
    when = when or _now()
    cur = conn.cursor()
    cur.execute(
        "INSERT INTO PointStatusTransition (pointid, timeref, old_state, new_state) VALUES (%s, %s, %s, %s)",
        (pointid, when, old_state, new_state),
    )


@app.get("/api/admin/healthcheck")
def admin_healthcheck(req: Request):
    conn = _get_conn()
    try:
        _ensure_schema(conn)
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
        _ensure_schema(conn)
        if not os.path.exists(RESET_POINTS_JSON_PATH):
            raise ApiError(
                400, "Bad request", f"Reset points json not found: {RESET_POINTS_JSON_PATH}")

        with open(RESET_POINTS_JSON_PATH, "r", encoding="utf-8") as f:
            data = json.load(f)

        if not isinstance(data, list):
            raise ApiError(400, "Bad request",
                           "resetpoints.json must contain a JSON array")

        cur = conn.cursor()
        cur.execute("DELETE FROM PointStatusTransition")
        cur.execute("DELETE FROM Charger")

        for item in data:
            if not isinstance(item, dict):
                raise ApiError(400, "Bad request",
                               "Invalid JSON item (expected object)")

            pointid = _as_str(item.get("pointid"))
            lon = item.get("lon")
            lat = item.get("lat")
            status = _as_str(item.get("status"))
            cap = item.get("cap")

            if not pointid:
                raise ApiError(400, "Bad request",
                               "Missing pointid in resetpoints.json")

            cur.execute(
                """
                INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id)
                VALUES (%s, %s, %s, %s, %s, %s, NULL, NULL, NULL)
                """,
                (pointid, PROVIDER_NAME, lon, lat, status, cap),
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


@app.post("/api/admin/addpoints")
async def admin_addpoints(req: Request, file: UploadFile = File(...)):
    conn = _get_conn()
    try:
        _ensure_schema(conn)
        if file.content_type not in ("text/csv", "application/vnd.ms-excel", "application/csv"):
            raise ApiError(
                400, "Bad request", f"Invalid content_type: {file.content_type} (expected text/csv)")

        raw = await file.read()
        text = raw.decode("utf-8", errors="replace")
        reader = csv.DictReader(io.StringIO(text), delimiter=",")

        required = {"pointid", "lon", "lat", "status", "cap"}
        if not reader.fieldnames or not required.issubset(set(reader.fieldnames)):
            raise ApiError(400, "Bad request",
                           f"CSV must include columns: {sorted(required)}")

        cur = conn.cursor()
        for row in reader:
            pointid = _as_str(row.get("pointid")).strip()
            if not pointid:
                raise ApiError(400, "Bad request", "CSV row missing pointid")
            lon = row.get("lon")
            lat = row.get("lat")
            status = _as_str(row.get("status")).strip()
            cap = row.get("cap")
            cap_i = int(float(cap)) if cap not in (None, "") else None

            cur.execute(
                """
                INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id)
                VALUES (%s, %s, %s, %s, %s, %s, NULL, NULL, NULL)
                ON DUPLICATE KEY UPDATE
                    provider_name=VALUES(provider_name),
                    lon=VALUES(lon),
                    lat=VALUES(lat),
                    status=VALUES(status),
                    cap=VALUES(cap)
                """,
                (pointid, PROVIDER_NAME, lon, lat, status, cap_i),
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
def get_points(req: Request, status: Optional[str] = None, format: str = "json"):
    conn = _get_conn()
    try:
        _ensure_schema(conn)
        cur = conn.cursor(dictionary=True)
        if status:
            cur.execute(
                """
                SELECT charger_id AS pointid, lon, lat, status, cap
                FROM Charger
                WHERE status = %s
                ORDER BY charger_id
                """,
                (status,),
            )
        else:
            cur.execute(
                """
                SELECT charger_id AS pointid, lon, lat, status, cap
                FROM Charger
                ORDER BY charger_id
                """
            )
        rows = cur.fetchall()
        items = [_point_to_points_item(r) for r in rows]

        if format.lower() == "csv":
            fieldnames = ["providerName", "pointid",
                          "lon", "lat", "status", "cap"]
            return _csv_response(items, fieldnames)

        return items
    except ApiError:
        raise
    except Exception as e:
        raise ApiError(500, "Internal server error", repr(e))
    finally:
        conn.close()


@app.get("/api/point/{pointid}")
def get_point(req: Request, pointid: str):
    conn = _get_conn()
    try:
        _ensure_schema(conn)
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
        _ensure_schema(conn)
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
        _ensure_schema(conn)
        row = _get_point_row(conn, pointid)
        if not row:
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        new_status = body.get("status", None)
        new_price = body.get("kwhprice", None)

        if new_status is None and new_price is None:
            raise ApiError(
                400, "Bad request", "At least one of status or kwhprice must be provided")

        cur = conn.cursor()
        old_status = _as_str(row.get("status"))

        sets = []
        params: List[Any] = []

        if new_status is not None:
            sets.append("status=%s")
            params.append(_as_str(new_status))

        if new_price is not None:
            try:
                new_price_f = float(new_price)
            except Exception:
                raise ApiError(400, "Bad request",
                               f"Invalid kwhprice: {new_price}")
            sets.append("kwh_price=%s")
            params.append(new_price_f)

        params.append(pointid)
        cur.execute(
            f"UPDATE Charger SET {', '.join(sets)} WHERE charger_id=%s", tuple(params))

        if new_status is not None:
            ns = _as_str(new_status)
            if ns != old_status:
                _log_transition(conn, pointid, old_status, ns, _now())

        conn.commit()

        row2 = _get_point_row(conn, pointid)
        return {
            "pointid": _as_str(pointid),
            "status": _as_str(row2.get("status")) if row2 else _as_str(new_status) if new_status is not None else old_status,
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
        _ensure_schema(conn)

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

        start_s = req_field("starttime")
        end_s = req_field("endtime")
        startsoc = int(req_field("startsoc"))
        endsoc = int(req_field("endsoc"))
        totalkwh = float(req_field("totalkwh"))
        kwhprice = float(req_field("kwhprice"))
        amount = float(req_field("amount"))

        try:
            start_dt = datetime.strptime(_as_str(start_s), TS_FMT)
            end_dt = datetime.strptime(_as_str(end_s), TS_FMT)
        except Exception:
            raise ApiError(
                400, "Bad request", "starttime/endtime must be in 'YYYY-MM-DD HH:MM' format")

        if end_dt <= start_dt:
            raise ApiError(400, "Bad request",
                           "endtime must be after starttime")

        if not _get_point_row(conn, pointid):
            raise ApiError(404, "Not found", f"Point not found: {pointid}")

        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO ChargingEvent (pointid, starttime, endtime, startsoc, endsoc, totalkwh, kwhprice, amount)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (pointid, start_dt, end_dt, startsoc,
             endsoc, totalkwh, kwhprice, amount),
        )
        conn.commit()
        return JSONResponse(status_code=200, content=None)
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
        _ensure_schema(conn)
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
            fieldnames = ["starttime", "endtime", "startsoc",
                          "endsoc", "totalkwh", "kwhprice", "amount"]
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
        _ensure_schema(conn)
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
