import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Callable, Dict, List, Tuple

import pytest
import requests


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _resetpoints_path() -> Path:
    return _repo_root() / "database" / "resetpoints.json"


def load_resetpoints() -> List[Dict]:
    path = _resetpoints_path()
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, list):
        raise RuntimeError("resetpoints.json must contain a list")
    return data


def find_available_point_id() -> str:
    for item in load_resetpoints():
        if isinstance(item, dict) and item.get("status") == "available" and item.get("pointid"):
            return str(item["pointid"])
    raise RuntimeError("No available pointid found in resetpoints.json")


@pytest.fixture(scope="session")
def base_url() -> str:
    return os.getenv("WATTUP_API_BASE", "http://localhost:9876/api").rstrip("/")


@pytest.fixture(scope="session")
def cli_path() -> Path:
    return _repo_root() / "cli-client" / "se2552.py"


@pytest.fixture(autouse=True)
def resetpoints(base_url: str) -> None:
    resp = requests.post(f"{base_url}/admin/resetpoints", timeout=60)
    if resp.status_code != 200:
        raise RuntimeError(
            f"resetpoints failed: {resp.status_code} {resp.text}\n"
            "Ensure DB is loaded and backend is running."
        )


@pytest.fixture(scope="session")
def point_id() -> str:
    return find_available_point_id()


@pytest.fixture(scope="session")
def run_cli(cli_path: Path, base_url: str) -> Callable[[List[str]], Tuple[int, str, str]]:
    def _runner(args: List[str]) -> Tuple[int, str, str]:
        env = os.environ.copy()
        env["WATTUP_API_BASE"] = base_url
        proc = subprocess.run(
            [sys.executable, str(cli_path), *args],
            capture_output=True,
            text=True,
            env=env,
        )
        return proc.returncode, proc.stdout, proc.stderr

    return _runner
