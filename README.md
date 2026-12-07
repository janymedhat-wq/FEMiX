# FEMIX
Finite Element Modeling & Integrated eXecution. Full spec: the project README.

## Status
- Solver (Python, verified): 1D bar; 2D CST plane stress / plane strain, von Mises,
  reactions, equilibrium diagnostics, CSV + VTK export, JSON model import.
- API (FastAPI, services/api): validate, solve, export, and two model templates
  (cantilever plate, plate in tension).
- Web (Next.js): a Workspace home with a Library (templates, materials, elements,
  loads and supports) plus Import -> Run -> Results -> Export against the API.
  Library items say honestly whether they are live, engine-only or planned.
  Nothing in the UI is hardcoded result data. The workspace is in memory only:
  a page refresh clears it.

## First-time setup
    pnpm install
    pip install fastapi uvicorn      # API dependencies (once)

## Daily commands
    pnpm dev         # web on http://localhost:3000 and API on http://127.0.0.1:8000
    pnpm test        # solver tests + API tests (via turbo)
    pnpm typecheck

If the API packages are missing, `pnpm dev` still starts the web app and prints how to
install them. API URL for the web proxy: env FEMIX_API_URL (default http://127.0.0.1:8000).

Docs: docs/theory (formulations), docs/validation (benchmarks with measured errors).
