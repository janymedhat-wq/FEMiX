"""Monorepo convenience: if femix-core is not pip-installed, use the sibling copy."""
import os
import sys
from pathlib import Path

try:
    import femix  # noqa: F401
except ModuleNotFoundError:
    core = Path(__file__).resolve().parents[3] / "packages" / "femix-core"
    if not (core / "femix").is_dir():
        raise
    sys.path.insert(0, str(core))
    # uvicorn's reloader starts a subprocess: let it find femix too
    os.environ["PYTHONPATH"] = os.pathsep.join(
        p for p in (str(core), os.environ.get("PYTHONPATH")) if p
    )
