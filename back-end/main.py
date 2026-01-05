from fastapi import FastAPI
from fastapi.responses import JSONResponse

from errors import error_log
from db import get_conn

app = FastAPI()


@app.get("/api/admin/healthcheck")
def healthcheck():
    call = "/api/admin/healthcheck"
    try:
        conn = get_conn()
        cur = conn.cursor()

        # Ping DB
        cur.execute("SELECT 1;")
        cur.fetchone()

        # Counts
        cur.execute("SELECT COUNT(*) FROM charge_points;")
        npoints = int(cur.fetchone()[0])

        cur.execute("SELECT COUNT(*) FROM sessions;")
        nsessions = int(cur.fetchone()[0])

        cur.execute("SELECT COUNT(*) FROM point_status_log;")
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
        content=error_log(call="/api/test404", return_code=404,
                          error="Not found (test)")
    )
