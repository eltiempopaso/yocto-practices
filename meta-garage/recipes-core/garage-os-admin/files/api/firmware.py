import re
import shutil
import uuid
from pathlib import Path
from urllib.parse import unquote

from services import firmware_manager as manager

FIRMWARE_DIR = Path("/data/.firmwares")
MAX_UPLOAD_SIZE = 1024 * 1024 * 1024

_uploaded_package = None


def upload(handler):
    global _uploaded_package

    length = handler.headers.get("Content-Length")

    if not length or not length.isdigit():
        return 411, {"error": "Content-Length required"}

    size = int(length)

    if size <= 0 or size > MAX_UPLOAD_SIZE:
        return 413, {"error": "Invalid firmware size"}

    filename = Path(
        unquote(handler.headers.get("X-Filename", ""))
    ).name

    if not filename or filename.startswith("."):
        return 400, {"error": "Invalid filename"}

    if FIRMWARE_DIR.exists():
        shutil.rmtree(FIRMWARE_DIR)

    FIRMWARE_DIR.mkdir(parents=True, exist_ok=True)

    temporary = FIRMWARE_DIR / f".upload-{uuid.uuid4().hex}.tmp"
    destination = FIRMWARE_DIR / filename

    _uploaded_package = None

    try:
        remaining = size

        with temporary.open("wb") as output:
            while remaining:
                chunk = handler.rfile.read(
                    min(1024 * 1024, remaining)
                )

                if not chunk:
                    raise ValueError("Incomplete upload")

                output.write(chunk)
                remaining -= len(chunk)

        temporary.replace(destination)
        _uploaded_package = destination

        return 200, {
            "success": True,
            "filename": filename,
        }

    except Exception as exc:
        return 400, {"error": str(exc)}

    finally:
        temporary.unlink(missing_ok=True)


def get_status():
    return manager.get_status()


def get_upgrade_status():
    status = manager.get_upgrade_status()

    status["available"] = (
        _uploaded_package is not None
        and _uploaded_package.is_file()
    )

    status["available_version"] = None

    return status


def start_upgrade():
    if _uploaded_package is None or not _uploaded_package.is_file():
        return 400, {"error": "No firmware package uploaded"}

    try:
        manager.start_upgrade()
        return 202, {
            "success": True,
            "message": "Upgrade started",
        }

    except Exception as exc:
        return 400, {"error": str(exc)}
