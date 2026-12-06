"""Start the API for `pnpm dev`.

Runs uvicorn as a child process (python -m uvicorn). Calling uvicorn.run(reload=True)
from this file breaks on Windows: the reloader re-imports the main script in a spawned
process. This launcher never lets the API take the web app down with it: if the
dependencies are missing or the API exits, it explains why and exits 0.
"""
import importlib.util
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def main() -> int:
    sys.path.insert(0, HERE)
    missing = [m for m in ("fastapi", "uvicorn") if importlib.util.find_spec(m) is None]
    if missing:
        print(f"\n[femix-api] Missing Python packages: {', '.join(missing)}. The API was NOT started.")
        print("[femix-api] Install them once with:   pip install fastapi uvicorn")
        print("[femix-api] then restart `pnpm dev`. The web app keeps running without the API.\n")
        return 0

    import femix_api  # noqa: F401  (adds the monorepo femix-core to PYTHONPATH if needed)

    port = os.environ.get("FEMIX_API_PORT", "8000")
    cmd = [
        sys.executable, "-m", "uvicorn", "femix_api.main:app",
        "--host", "127.0.0.1", "--port", port,
        "--reload", "--reload-dir", os.path.join(HERE, "femix_api"),
    ]
    proc = subprocess.Popen(cmd, cwd=HERE, env=os.environ.copy())
    try:
        code = proc.wait()
    except KeyboardInterrupt:                      # Ctrl+C / turbo shutting down
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
        return 0
    if code != 0:
        print(f"\n[femix-api] uvicorn exited with code {code} (is port {port} already in use?).")
        print("[femix-api] The web app keeps running without the API. Set FEMIX_API_PORT to use another port.\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
