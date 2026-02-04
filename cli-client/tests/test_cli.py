import json
from datetime import datetime, timedelta


def test_cli_healthcheck(run_cli):
    code, out, _ = run_cli(["healthcheck"])
    assert code == 0
    assert "status" in out
    assert "OK" in out


def test_cli_points_json(run_cli):
    code, out, _ = run_cli(["--format", "json", "points"])
    assert code == 0
    data = json.loads(out)
    assert isinstance(data, list)
    assert len(data) >= 1


def test_cli_point_json(run_cli, point_id):
    code, out, _ = run_cli(["--format", "json", "point", "--id", point_id])
    assert code == 0
    data = json.loads(out)
    assert data.get("pointid") == str(point_id)


def test_cli_reserve(run_cli, point_id):
    code, out, _ = run_cli(["--format", "json", "reserve", "--id", point_id])
    assert code == 0
    data = json.loads(out)
    assert data.get("pointid") == str(point_id)
    assert data.get("status") == "reserved"


def test_cli_newsession_and_sessions(run_cli, point_id):
    end = datetime.now() - timedelta(minutes=5)
    start = end - timedelta(minutes=20)

    args = [
        "newsession",
        "--id",
        point_id,
        "--starttime",
        start.strftime("%Y-%m-%d %H:%M"),
        "--endtime",
        end.strftime("%Y-%m-%d %H:%M"),
        "--startsoc",
        "10",
        "--endsoc",
        "80",
        "--totalkwh",
        "8.5",
        "--kwhprice",
        "0.45",
        "--amount",
        "3.83",
    ]
    code, out, _ = run_cli(args)
    assert code == 0
    out_s = out.strip()
    # CSV output for empty JSON dict becomes header-only "key,value"
    assert out_s in ("", "{}", "key,value")

    day = start.strftime("%Y%m%d")
    code, out, _ = run_cli(["--format", "json", "sessions", "--id", point_id, "--from", day, "--to", day])
    assert code in (0, 1)
    if code == 0 and out.strip():
        data = json.loads(out)
        assert isinstance(data, list)


def test_cli_invalid_status(run_cli, point_id):
    code, _, err = run_cli(["updpoint", "--id", point_id, "--status", "not_a_status"])
    assert code != 0
    assert "Invalid status" in err
