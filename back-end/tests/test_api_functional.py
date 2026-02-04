from datetime import datetime, timedelta

import requests


def test_healthcheck_ok(base_url: str):
    resp = requests.get(f"{base_url}/admin/healthcheck", timeout=30)
    assert resp.status_code == 200
    data = resp.json()
    assert data.get("status") == "OK"
    assert int(data.get("n_charge_points", 0)) >= 1


def test_points_list(base_url: str):
    resp = requests.get(f"{base_url}/points", timeout=30)
    assert resp.status_code == 200
    data = resp.json()
    assert isinstance(data, list)
    assert len(data) >= 1
    sample = data[0]
    assert "pointid" in sample
    assert "status" in sample


def test_point_not_found_returns_404(base_url: str):
    resp = requests.get(f"{base_url}/point/NOT_A_REAL_ID", timeout=30)
    assert resp.status_code == 404
    data = resp.json()
    assert data.get("error") == "Not found"
    assert data.get("return_code") == 404


def test_reserve_and_pointstatus(base_url: str, point_id: str):
    resp = requests.post(f"{base_url}/reserve/{point_id}", timeout=30)
    assert resp.status_code == 200
    data = resp.json()
    assert data.get("pointid") == str(point_id)
    assert data.get("status") == "reserved"
    assert "reservationendtime" in data

    today = datetime.now().strftime("%Y%m%d")
    resp = requests.get(
        f"{base_url}/pointstatus/{point_id}/{today}/{today}?format=json",
        timeout=30,
    )
    assert resp.status_code in (200, 204)
    if resp.status_code == 200:
        items = resp.json()
        assert isinstance(items, list)
        assert len(items) >= 1
        assert "new_state" in items[0]


def test_updpoint_status(base_url: str, point_id: str):
    resp = requests.post(
        f"{base_url}/updpoint/{point_id}",
        json={"status": "offline"},
        timeout=30,
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data.get("pointid") == str(point_id)
    assert data.get("status") == "offline"


def test_newsession_and_sessions(base_url: str, point_id: str):
    end = datetime.now() - timedelta(minutes=10)
    start = end - timedelta(minutes=30)

    payload = {
        "id": point_id,
        "starttime": start.strftime("%Y-%m-%d %H:%M"),
        "endtime": end.strftime("%Y-%m-%d %H:%M"),
        "startsoc": 20,
        "endsoc": 70,
        "totalkwh": 12.5,
        "kwhprice": 0.45,
        "amount": 5.62,
    }
    resp = requests.post(f"{base_url}/newsession", json=payload, timeout=30)
    assert resp.status_code == 200

    day = start.strftime("%Y%m%d")
    resp = requests.get(
        f"{base_url}/sessions/{point_id}/{day}/{day}?format=json",
        timeout=30,
    )
    assert resp.status_code in (200, 204)
    if resp.status_code == 200:
        items = resp.json()
        assert isinstance(items, list)
        assert len(items) >= 1
        assert "starttime" in items[0]
        assert "endtime" in items[0]
