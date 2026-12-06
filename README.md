# FEMIX
Finite Element Modeling & Integrated eXecution. Full spec: the project README.

## Status
- Phase 1 done: 1D bar solver, verified against closed-form solutions.
- Phase 2 in progress: 2D CST (plane stress / plane strain), von Mises, reactions,
  equilibrium diagnostics, CSV + VTK export, JSON model import, structured mesh.
- Web: platform shell + navigation; pages are honest about what is wired
  (solver engine ready, API/UI pending). No result values are fabricated.

## Commands
    pnpm install
    pnpm test        # Python solver tests via turbo
    pnpm dev         # web app on http://localhost:3000
    pnpm typecheck

Docs: docs/theory (formulations), docs/validation (benchmarks with measured errors).
