import argparse
import csv
import io
import json
import os
import sys
from typing import Any, Dict, List, Optional, Tuple

import requests

ALLOWED_POINT_STATUSES = {"available", "reserved", "charging", "offline", "malfunction"}


def base_url() -> str:
    return os.getenv("WATTUP_API_BASE", "http://localhost:9876/api").rstrip("/")


def eprint(*args: Any) -> None:
    print(*args, file=sys.stderr)


def die(msg: str, code: int = 1) -> None:
    eprint(msg)
    sys.exit(code)


def is_json_response(resp: requests.Response) -> bool:
    ct = (resp.headers.get("content-type") or "").lower()
    return "application/json" in ct or ct.startswith("application/json")


def parse_json_safe(resp: requests.Response) -> Any:
    try:
        return resp.json()
    except Exception:
        return None


def flatten_dict(d: Dict[str, Any]) -> List[Tuple[str, str]]:
    out: List[Tuple[str, str]] = []
    for k in sorted(d.keys()):
        v = d[k]
        if isinstance(v, (dict, list)):
            out.append((k, json.dumps(v, ensure_ascii=False)))
        else:
            out.append((k, "" if v is None else str(v)))
    return out


def print_csv_rows(rows: List[Dict[str, Any]], fieldnames: List[str]) -> None:
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=fieldnames, extrasaction="ignore", lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow({k: "" if r.get(k) is None else str(r.get(k)) for k in fieldnames})
    sys.stdout.write(buf.getvalue())


def json_to_csv(data: Any) -> None:
    if data is None:
        return

    if isinstance(data, dict):
        pairs = flatten_dict(data)
        rows = [{"key": k, "value": v} for k, v in pairs]
        print_csv_rows(rows, ["key", "value"])
        return

    if isinstance(data, list):
        if not data:
            return
        if all(isinstance(x, dict) for x in data):
            keys = sorted({k for row in data for k in row.keys()})
            print_csv_rows(data, keys)
            return
        rows = [{"value": json.dumps(x, ensure_ascii=False) if isinstance(x, (dict, list)) else str(x)} for x in data]
        print_csv_rows(rows, ["value"])
        return

    print_csv_rows([{"value": str(data)}], ["value"])


def looks_like_csv(text: str) -> bool:
    t = (text or "").lstrip()
    if not t:
        return False
    first_line = t.splitlines()[0]
    return "," in first_line and any(h in first_line for h in ("pointid", "providerName", "timeref", "starttime", "key"))


def handle_response(resp: requests.Response, out_format: str) -> None:
    if resp.status_code == 204:
        return

    if resp.status_code >= 400:
        if is_json_response(resp):
            sys.stdout.write(json.dumps(resp.json(), ensure_ascii=False))
            sys.stdout.write("\n")
        else:
            sys.stdout.write(resp.text)
            if not resp.text.endswith("\n"):
                sys.stdout.write("\n")
        sys.exit(1)

    fmt = (out_format or "csv").lower()

    if fmt == "csv":
        ct = (resp.headers.get("content-type") or "").lower()
        if "text/csv" in ct or looks_like_csv(resp.text):
            sys.stdout.write(resp.text)
            if resp.text and not resp.text.endswith("\n"):
                sys.stdout.write("\n")
            return

        if is_json_response(resp):
            data = parse_json_safe(resp)
            json_to_csv(data)
            return

        sys.stdout.write(resp.text)
        if resp.text and not resp.text.endswith("\n"):
            sys.stdout.write("\n")
        return

    if fmt == "json":
        if is_json_response(resp):
            sys.stdout.write(json.dumps(resp.json(), ensure_ascii=False))
            sys.stdout.write("\n")
            return
        sys.stdout.write(resp.text)
        if resp.text and not resp.text.endswith("\n"):
            sys.stdout.write("\n")
        return

    die("Invalid --format. Use csv or json.", 2)


def get(url: str, params: Optional[Dict[str, Any]] = None) -> requests.Response:
    return requests.get(url, params=params, timeout=30)


def post(url: str, json_body: Optional[Dict[str, Any]] = None, files: Any = None) -> requests.Response:
    return requests.post(url, json=json_body, files=files, timeout=60)


def validate_status(s: str) -> str:
    ss = str(s).strip()
    if ss not in ALLOWED_POINT_STATUSES:
        die(f"Invalid status: {ss}. Allowed: {sorted(ALLOWED_POINT_STATUSES)}", 2)
    return ss


def cmd_healthcheck(args: argparse.Namespace) -> None:
    url = f"{base_url()}/admin/healthcheck"
    resp = get(url)
    handle_response(resp, args.format)


def cmd_resetpoints(args: argparse.Namespace) -> None:
    url = f"{base_url()}/admin/resetpoints"
    resp = post(url)
    handle_response(resp, args.format)


def cmd_addpoints(args: argparse.Namespace) -> None:
    src = args.source
    if not os.path.exists(src):
        die(f"File not found: {src}", 2)

    url = f"{base_url()}/admin/addpoints"
    with open(src, "rb") as f:
        files = {"file": (os.path.basename(src), f, "text/csv")}
        resp = post(url, files=files)
        handle_response(resp, args.format)


def cmd_points(args: argparse.Namespace) -> None:
    url = f"{base_url()}/points"
    params: Dict[str, Any] = {}
    if args.status:
        params["status"] = validate_status(args.status)
    params["format"] = (args.format or "csv").lower()
    resp = get(url, params=params)
    handle_response(resp, args.format)


def cmd_point(args: argparse.Namespace) -> None:
    url = f"{base_url()}/point/{args.id}"
    resp = get(url)
    handle_response(resp, args.format)


def cmd_reserve(args: argparse.Namespace) -> None:
    pid = args.id
    minutes = args.minutes
    if minutes is not None and int(minutes) <= 0:
        die("--minutes must be > 0", 2)

    if minutes is None:
        url = f"{base_url()}/reserve/{pid}"
    else:
        url = f"{base_url()}/reserve/{pid}/{int(minutes)}"

    resp = post(url)
    handle_response(resp, args.format)


def cmd_updpoint(args: argparse.Namespace) -> None:
    pid = args.id
    body: Dict[str, Any] = {}

    if args.status is not None:
        body["status"] = validate_status(args.status)

    if args.price is not None:
        try:
            body["kwhprice"] = float(args.price)
        except Exception:
            die("Invalid --price (must be number)", 2)

    if not body:
        die("updpoint requires at least one of --status or --price", 2)

    url = f"{base_url()}/updpoint/{pid}"
    resp = post(url, json_body=body)
    handle_response(resp, args.format)


def cmd_newsession(args: argparse.Namespace) -> None:
    body = {
        "id": args.id,
        "starttime": args.starttime,
        "endtime": args.endtime,
        "startsoc": int(args.startsoc),
        "endsoc": int(args.endsoc),
        "totalkwh": float(args.totalkwh),
        "kwhprice": float(args.kwhprice),
        "amount": float(args.amount),
    }
    url = f"{base_url()}/newsession"
    resp = post(url, json_body=body)
    handle_response(resp, args.format)


def cmd_sessions(args: argparse.Namespace) -> None:
    url = f"{base_url()}/sessions/{args.id}/{args.date_from}/{args.date_to}"
    params = {"format": (args.format or "csv").lower()}
    resp = get(url, params=params)
    handle_response(resp, args.format)


def cmd_pointstatus(args: argparse.Namespace) -> None:
    url = f"{base_url()}/pointstatus/{args.id}/{args.date_from}/{args.date_to}"
    params = {"format": (args.format or "csv").lower()}
    resp = get(url, params=params)
    handle_response(resp, args.format)


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="se2552", add_help=True)
    p.add_argument("--format", choices=["csv", "json"], default="csv")

    sub = p.add_subparsers(dest="scope", required=True)

    sp = sub.add_parser("healthcheck")
    sp.set_defaults(func=cmd_healthcheck)

    sp = sub.add_parser("resetpoints")
    sp.set_defaults(func=cmd_resetpoints)

    sp = sub.add_parser("addpoints")
    sp.add_argument("--source", required=True)
    sp.set_defaults(func=cmd_addpoints)

    sp = sub.add_parser("points")
    sp.add_argument("--status", required=False)
    sp.set_defaults(func=cmd_points)

    sp = sub.add_parser("point")
    sp.add_argument("--id", required=True)
    sp.set_defaults(func=cmd_point)

    sp = sub.add_parser("reserve")
    sp.add_argument("--id", required=True)
    sp.add_argument("--minutes", required=False, type=int)
    sp.set_defaults(func=cmd_reserve)

    sp = sub.add_parser("updpoint")
    sp.add_argument("--id", required=True)
    sp.add_argument("--status", required=False)
    sp.add_argument("--price", required=False)
    sp.set_defaults(func=cmd_updpoint)

    sp = sub.add_parser("newsession")
    sp.add_argument("--id", required=True)
    sp.add_argument("--starttime", required=True)
    sp.add_argument("--endtime", required=True)
    sp.add_argument("--startsoc", required=True)
    sp.add_argument("--endsoc", required=True)
    sp.add_argument("--totalkwh", required=True)
    sp.add_argument("--kwhprice", required=True)
    sp.add_argument("--amount", required=True)
    sp.set_defaults(func=cmd_newsession)

    sp = sub.add_parser("sessions")
    sp.add_argument("--id", required=True)
    sp.add_argument("--from", dest="date_from", required=True)
    sp.add_argument("--to", dest="date_to", required=True)
    sp.set_defaults(func=cmd_sessions)

    sp = sub.add_parser("pointstatus")
    sp.add_argument("--id", required=True)
    sp.add_argument("--from", dest="date_from", required=True)
    sp.add_argument("--to", dest="date_to", required=True)
    sp.set_defaults(func=cmd_pointstatus)

    return p


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
