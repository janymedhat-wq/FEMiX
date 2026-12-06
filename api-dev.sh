#!/usr/bin/env bash
# FEMIX api-dev.sh: fix `pnpm dev` crashing the API launcher on Windows.
#  - services/api/dev.py now starts uvicorn as a child process (python -m uvicorn).
#    The old version called uvicorn.run(reload=True), which on Windows re-ran dev.py
#    in the reloader's spawned process.
#  - If the API cannot start (missing packages, port busy) the web app keeps running.
#  - Ctrl+C shuts the API down cleanly.
# Run from the project root:  bash api-dev.sh
set -euo pipefail
cd "$(dirname "$0")"

BACKUP=".femix-backup/api-dev-$(date +%Y%m%d-%H%M%S)"

write_file() {
  local f="$1" tmp
  tmp="$(mktemp)"
  cat > "$tmp"
  mkdir -p "$(dirname "$f")"
  if [ -f "$f" ]; then
    if cmp -s "$tmp" "$f"; then
      rm -f "$tmp"; echo "  =  $f (unchanged)"; return
    fi
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp "$f" "$BACKUP/$f"
    echo "  ~  $f (updated, backup kept)"
  else
    echo "  +  $f"
  fi
  mv "$tmp" "$f"
}

echo "Applying api-dev.sh..."
write_file 'services/api/dev.py' <<'__FEMIX_EOF__'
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
__FEMIX_EOF__

echo
echo "Done. To find out what is failing, run the two halves separately first:"
echo "  pnpm --filter web dev            (web only: http://localhost:3000)"
echo "  cd services/api && python dev.py (API only: http://127.0.0.1:8000/health)"
echo "Then try the combined  pnpm dev  again."
