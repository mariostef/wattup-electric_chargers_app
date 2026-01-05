# main.py (Case A: main.py + errors.py + db.py στο ίδιο folder)

from typing import Optional
from datetime import datetime
from fastapi import FastAPI
from fastapi.responses import JSONResponse

from errors import error_log
from db import get_conn

app = FastAPI()


def map_status(db_status: Optional[str]) -> str:
    """
    Map δικό σας Charger.status -> Part 2 status enum:
    available, charging, reserved, malfunction, offline
    """
    if not db_status:
        return "offline"
    s = db_status.strip().lower()

    if s == "available":
        return "available"
    if s in ("busy", "charging", "in_use", "inuse"):
        return "charging"
    if s in ("reserved",):
        return "reserved"
    if s in ("maintenance", "outoforder", "under_repair", "broken", "malfunction"):
        return "malfunction"
    if s in ("offline", "unknown"):
        return "offline"

    return "offline"


@app.get("/api/admin/healthcheck")
def healthcheck():
    call = "/api/admin/healthcheck"
    try:
        conn = get_conn()
        cur = conn.cursor()

        # DB ping
        cur.execute("SELECT 1;")
        cur.fetchone()

        # Counts με βάση ΤΟΥΣ ΔΙΚΟΥΣ ΣΑΣ πίνακες
        cur.execute("SELECT COUNT(*) FROM Charger;")
        npoints = int(cur.fetchone()[0])

        cur.execute("SELECT COUNT(*) FROM ChargingSession;")
        nsessions = int(cur.fetchone()[0])

        cur.execute("SELECT COUNT(*) FROM PointStatusLog;")
        npointstatus = int(cur.fetchone()[0])

        cur.close()
        conn.close()

        return {
            "status": "OK",
            "dbconnection": "OK",
            "npoints": npoints,
            "nsessions": nsessions,
            "npointstatus": npointstatus
        }

    except Exception as e:
        return JSONResponse(
            status_code=500,
            content=error_log(
                call=call,
                return_code=500,
                error="Database connection failed",
                debuginfo=str(e),
                originator="server"
            )
        )


@app.get("/api/test404")
def test404():
    return JSONResponse(
        status_code=404,
        content=error_log(
            call="/api/test404",
            return_code=404,
            error="Not found (test)",
            debuginfo="",
            originator="server"
        )
    )


@app.get("/api/points")
def get_points(status: Optional[str] = None, format: Optional[str] = "json"):
    call = "/api/points"
    try:
        conn = get_conn()
        cur = conn.cursor(dictionary=True)

        # Φέρνουμε τα βασικά πεδία από Charger
        cur.execute(
            "SELECT charger_id, lat, lon, status, cap, kwh_price FROM Charger;")
        rows = cur.fetchall()

        cur.close()
        conn.close()

        # Map statuses + optional filter
        out = []
        for r in rows:
            mapped = map_status(r.get("status"))
            if status and mapped != status:
                continue

            out.append({
                "pointid": r["charger_id"],
                "lat": float(r["lat"]) if r["lat"] is not None else None,
                "lon": float(r["lon"]) if r["lon"] is not None else None,
                "status": mapped,
                "cap": int(r["cap"]) if r["cap"] is not None else None,
                "kwhprice": float(r["kwh_price"]) if r["kwh_price"] is not None else None
            })

        fmt = (format or "json").lower()

        if fmt == "csv":
            # CSV output
            header = "pointid,lat,lon,status,cap,kwhprice\n"
            lines = [header]

            def csv_cell(v):
                return "" if v is None else str(v)

            for p in out:
                lines.append(
                    f"{csv_cell(p['pointid'])},"
                    f"{csv_cell(p['lat'])},"
                    f"{csv_cell(p['lon'])},"
                    f"{csv_cell(p['status'])},"
                    f"{csv_cell(p['cap'])},"
                    f"{csv_cell(p['kwhprice'])}\n"
                )

            return JSONResponse(
                status_code=200,
                content="".join(lines),
                media_type="text/csv"
            )

        # default JSON
        return {
            "npoints": len(out),
            "points": out
        }

    except Exception as e:
        return JSONResponse(
            status_code=500,
            content=error_log(
                call=call,
                return_code=500,
                error="Failed to fetch points",
                debuginfo=str(e),
                originator="server"
            )
        )


@app.get("/api/pointstatus/{pointid}/{date_from}/{date_to}")
def get_point_status(pointid: str, date_from: str, date_to: str, format: Optional[str] = "json"):
    call = f"/api/pointstatus/{pointid}/{date_from}/{date_to}"
    try:
        # Parse dates: YYYYMMDD
        try:
            dt_from = datetime.strptime(date_from, "%Y%m%d")
            dt_to = datetime.strptime(date_to, "%Y%m%d")
        except ValueError:
            return JSONResponse(
                status_code=400,
                content=error_log(
                    call=call,
                    return_code=400,
                    error="Bad date format. Use YYYYMMDD.",
                    debuginfo=f"from={date_from}, to={date_to}",
                    originator="server"
                )
            )

        if dt_to < dt_from:
            return JSONResponse(
                status_code=400,
                content=error_log(
                    call=call,
                    return_code=400,
                    error="Bad date range (to < from).",
                    debuginfo=f"from={date_from}, to={date_to}",
                    originator="server"
                )
            )

        # inclusive end of day
        dt_from_s = dt_from.strftime("%Y-%m-%d 00:00:00")
        dt_to_s = dt_to.strftime("%Y-%m-%d 23:59:59")

        conn = get_conn()
        cur = conn.cursor(dictionary=True)

        # Check point exists
        cur.execute(
            "SELECT 1 FROM Charger WHERE charger_id=%s LIMIT 1;", (pointid,))
        if cur.fetchone() is None:
            cur.close()
            conn.close()
            return JSONResponse(
                status_code=404,
                content=error_log(
                    call=call,
                    return_code=404,
                    error="Point not found",
                    debuginfo=f"pointid={pointid}",
                    originator="server"
                )
            )

        # Fetch transitions
        cur.execute(
            """
            SELECT timeref, old_status, new_status
            FROM PointStatusLog
            WHERE charger_id=%s AND timeref >= %s AND timeref <= %s
            ORDER BY timeref ASC;
            """,
            (pointid, dt_from_s, dt_to_s)
        )
        rows = cur.fetchall()

        cur.close()
        conn.close()

        out = []
        for r in rows:
            out.append({
                "timestamp": r["timeref"].strftime("%Y-%m-%d %H:%M:%S") if r["timeref"] else None,
                "oldstatus": map_status(r.get("old_status")),
                "newstatus": map_status(r.get("new_status"))
            })

        fmt = (format or "json").lower()
        if fmt == "csv":
            header = "pointid,timestamp,oldstatus,newstatus\n"
            lines = [header]

            def csv_cell(v):
                return "" if v is None else str(v)

            for item in out:
                lines.append(
                    f"{csv_cell(pointid)},"
                    f"{csv_cell(item['timestamp'])},"
                    f"{csv_cell(item['oldstatus'])},"
                    f"{csv_cell(item['newstatus'])}\n"
                )

            return JSONResponse(status_code=200, content="".join(lines), media_type="text/csv")

        return {
            "pointid": pointid,
            "from": date_from,
            "to": date_to,
            "ntransitions": len(out),
            "transitions": out
        }

    except Exception as e:
        return JSONResponse(
            status_code=500,
            content=error_log(
                call=call,
                return_code=500,
                error="Failed to fetch point status",
                debuginfo=str(e),
                originator="server"
            )
        )


def _reserve_impl(pointid: str, minutes: int):
    call = f"/api/reserve/{pointid}/{minutes}"

    # Basic validation (Part 2 rules: default 30, cap 60)
    if minutes <= 0:
        return JSONResponse(
            status_code=400,
            content=error_log(
                call=call,
                return_code=400,
                error="Minutes must be positive",
                debuginfo=f"minutes={minutes}",
                originator="server"
            )
        )

    if minutes > 60:
        return JSONResponse(
            status_code=400,
            content=error_log(
                call=call,
                return_code=400,
                error="Minutes cannot exceed 60",
                debuginfo=f"minutes={minutes}",
                originator="server"
            )
        )

    try:
        conn = get_conn()
        cur = conn.cursor(dictionary=True)

        # Lock the row for update (avoid race conditions)
        cur.execute(
            "SELECT charger_id, status, reservation_end_time FROM Charger WHERE charger_id=%s FOR UPDATE;",
            (pointid,)
        )
        row = cur.fetchone()
        if row is None:
            cur.close()
            conn.close()
            return JSONResponse(
                status_code=404,
                content=error_log(
                    call=call,
                    return_code=404,
                    error="Point not found",
                    debuginfo=f"pointid={pointid}",
                    originator="server"
                )
            )

        old_db_status = row.get("status")
        old_status = map_status(old_db_status)
        res_end = row.get("reservation_end_time")

        # If it's already reserved and reservation hasn't expired, reject
        if res_end is not None:
            # Compare in DB time to avoid timezone mess: if reservation_end_time > NOW()
            cur.execute(
                "SELECT CASE WHEN %s > NOW() THEN 1 ELSE 0 END AS active;",
                (res_end,)
            )
            active = int(cur.fetchone()["active"])
            if active == 1:
                cur.close()
                conn.close()
                return JSONResponse(
                    status_code=400,
                    content=error_log(
                        call=call,
                        return_code=400,
                        error="Point is already reserved",
                        debuginfo=f"reservation_end_time={res_end}",
                        originator="server"
                    )
                )

        # Must be available to reserve
        if old_status != "available":
            cur.close()
            conn.close()
            return JSONResponse(
                status_code=400,
                content=error_log(
                    call=call,
                    return_code=400,
                    error="Point is not available for reservation",
                    debuginfo=f"current_status={old_status}",
                    originator="server"
                )
            )

        # Update charger: set reserved + reservation end time
        cur.execute(
            """
            UPDATE Charger
            SET status='reserved',
                reservation_end_time = DATE_ADD(NOW(), INTERVAL %s MINUTE)
            WHERE charger_id=%s;
            """,
            (minutes, pointid)
        )

        # Insert transition log (store Part2 statuses)
        cur.execute(
            """
            INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status)
            VALUES (%s, NOW(), %s, %s);
            """,
            (pointid, old_status, "reserved")
        )

        # Fetch new reservation_end_time to return
        cur.execute(
            "SELECT reservation_end_time FROM Charger WHERE charger_id=%s;", (pointid,))
        new_row = cur.fetchone()
        new_end = new_row["reservation_end_time"] if new_row else None

        conn.commit()
        cur.close()
        conn.close()

        return {
            "pointid": pointid,
            "status": "reserved",
            "minutes": minutes,
            "reservationendtime": new_end.strftime("%Y-%m-%d %H:%M:%S") if new_end else None
        }

    except Exception as e:
        return JSONResponse(
            status_code=500,
            content=error_log(
                call=call,
                return_code=500,
                error="Failed to reserve point",
                debuginfo=str(e),
                originator="server"
            )
        )


# Default minutes = 30
@app.post("/api/reserve/{pointid}")
def reserve_default(pointid: str):
    return _reserve_impl(pointid, 30)


@app.post("/api/reserve/{pointid}/{minutes}")
def reserve(pointid: str, minutes: int):
    return _reserve_impl(pointid, minutes)

@app.post("/api/updpoint/{pointid}")
def updpoint(pointid: str, newstatus: str):
    """
    Manual update status.
    Δέχεται newstatus ως query param (π.χ. /api/updpoint/CHG-1001?newstatus=offline)
    Επιτρεπτές τιμές (Part2): available, charging, reserved, malfunction, offline
    """
    call = f"/api/updpoint/{pointid}"

    allowed = {"available", "charging", "reserved", "malfunction", "offline"}
    ns = (newstatus or "").strip().lower()

    if ns not in allowed:
        return JSONResponse(
            status_code=400,
            content=error_log(
                call=call,
                return_code=400,
                error="Invalid newstatus",
                debuginfo=f"newstatus={newstatus}, allowed={sorted(list(allowed))}",
                originator="server"
            )
        )

    try:
        conn = get_conn()
        cur = conn.cursor(dictionary=True)

        # Lock row
        cur.execute(
            "SELECT charger_id, status FROM Charger WHERE charger_id=%s FOR UPDATE;",
            (pointid,)
        )
        row = cur.fetchone()
        if row is None:
            cur.close()
            conn.close()
            return JSONResponse(
                status_code=404,
                content=error_log(
                    call=call,
                    return_code=404,
                    error="Point not found",
                    debuginfo=f"pointid={pointid}",
                    originator="server"
                )
            )

        old_status = map_status(row.get("status"))
        if old_status == ns:
            # No-op, αλλά το θεωρούμε OK
            cur.close()
            conn.close()
            return {
                "pointid": pointid,
                "oldstatus": old_status,
                "newstatus": ns,
                "updated": False
            }

        # Update Charger.status (γράφουμε κατευθείαν Part2 status string)
        cur.execute(
            "UPDATE Charger SET status=%s WHERE charger_id=%s;",
            (ns, pointid)
        )

        # If we set available, clear reservation_end_time (προαιρετικό αλλά καθαρό)
        if ns == "available":
            cur.execute(
                "UPDATE Charger SET reservation_end_time=NULL WHERE charger_id=%s;",
                (pointid,)
            )

        # Insert transition log
        cur.execute(
            """
            INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status)
            VALUES (%s, NOW(), %s, %s);
            """,
            (pointid, old_status, ns)
        )

        conn.commit()
        cur.close()
        conn.close()

        return {
            "pointid": pointid,
            "oldstatus": old_status,
            "newstatus": ns,
            "updated": True
        }

    except Exception as e:
        return JSONResponse(
            status_code=500,
            content=error_log(
                call=call,
                return_code=500,
                error="Failed to update point",
                debuginfo=str(e),
                originator="server"
            )
        )
