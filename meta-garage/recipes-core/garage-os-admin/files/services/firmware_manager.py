#!/usr/bin/env python3

import subprocess
import threading
from pathlib import Path

VERSION_FILE = Path("/etc/os-version")
UPGRADE_SCRIPT = Path("/usr/bin/upgradeFw.sh")
UPGRADE_LOG = Path("/data/.firmware-upgrade.log")

_state = {
    "running": False,
    "result": None,
    "message": "",
    "version": None,
}

_lock = threading.Lock()


def current_version():
    try:
        return VERSION_FILE.read_text().strip()
    except OSError:
        return "unknown"


def active_slot():
    try:
        for line in Path("/proc/mounts").read_text().splitlines():
            fields = line.split()

            if len(fields) >= 2 and fields[1] == "/":
                if fields[0].endswith("p2"):
                    return "A"
                if fields[0].endswith("p3"):
                    return "B"
    except OSError:
        pass

    return "unknown"


def get_status():
    return {
        "product": "Garage OS",
        "version": current_version(),
        "slot": active_slot(),
        "machine": "raspberrypi3-64",
    }


def run_upgrade():
    try:
        with UPGRADE_LOG.open("w") as log:
            result = subprocess.run(
                [str(UPGRADE_SCRIPT)],
                stdout=log,
                stderr=subprocess.STDOUT,
                check=False,
            )

        with _lock:
            _state["result"] = (
                "success" if result.returncode == 0 else "error"
            )
            _state["message"] = (
                "Upgrade completed"
                if result.returncode == 0
                else f"Upgrade failed (exit code {result.returncode})"
            )

    except Exception as exc:
        with _lock:
            _state["result"] = "error"
            _state["message"] = str(exc)

    finally:
        with _lock:
            _state["running"] = False


def start_upgrade():
    with _lock:
        if _state["running"]:
            raise RuntimeError("An upgrade is already running")

        _state.update({
            "running": True,
            "result": None,
            "message": "Upgrade started",
            "version": None,
        })

        threading.Thread(
            target=run_upgrade,
            daemon=True,
        ).start()


def get_upgrade_status():
    with _lock:
        return dict(_state)
