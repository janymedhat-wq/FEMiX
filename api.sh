#!/usr/bin/env bash
# FEMIX api.sh: solver API + working Import -> Run -> Results -> Export.
#  - services/api: FastAPI service around femix-core (validate, solve, export, example generator)
#  - web: typed API client, analysis workspace, 2D contour viewport (colored by von Mises
#    or sx/sy/txy/sz), reactions table, diagnostics, CSV/VTK downloads
#  - includes the icons fix (explicit icon sizes) from icons.sh, so it is safe either way
# Run from the project root:  bash api.sh
# Only writes files (plus clearing the regenerable apps/web/.next cache).
# Changed files are backed up to .femix-backup/.
set -euo pipefail
cd "$(dirname "$0")"

BACKUP=".femix-backup/api-$(date +%Y%m%d-%H%M%S)"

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

echo "Applying api.sh..."
write_file 'README.md' <<'__FEMIX_EOF__'
# FEMIX
Finite Element Modeling & Integrated eXecution. Full spec: the project README.

## Status
- Solver (Python, verified): 1D bar; 2D CST plane stress / plane strain, von Mises,
  reactions, equilibrium diagnostics, CSV + VTK export, JSON model import.
- API (FastAPI, services/api): validate, solve, export, cantilever example generator.
- Web (Next.js): Import -> Run -> Results -> Export work end to end against the API.
  Other screens say honestly what is not wired yet. Nothing in the UI is hardcoded
  result data. The workspace is in memory only: a page refresh clears it.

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
__FEMIX_EOF__
write_file 'apps/web/app/export/page.tsx' <<'__FEMIX_EOF__'
"use client";

import { useState } from "react";
import type { ExportFormat } from "@femix/shared-types";
import { EmptyState } from "@/components/analysis/EmptyState";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";
import { PageHeader } from "@/components/layout/PageHeader";
import { api, ApiRequestError } from "@/lib/api";

const FILES: { fmt: ExportFormat; title: string; desc: string }[] = [
  { fmt: "nodal_csv", title: "Nodal results (CSV)", desc: "Coordinates and displacements per node, units in the column names." },
  { fmt: "elements_csv", title: "Element results (CSV)", desc: "Connectivity, stress components, sigma_z, von Mises and strain per element." },
  { fmt: "reactions_csv", title: "Reactions (CSV)", desc: "Support reaction per constrained DOF." },
  { fmt: "vtk", title: "VTK (legacy ASCII)", desc: "Displacement and stress fields. Opens in ParaView." },
];

export default function ExportPage() {
  const { model } = useAnalysis();
  const [busy, setBusy] = useState<ExportFormat | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function download(fmt: ExportFormat) {
    if (!model) return;
    setBusy(fmt);
    setError(null);
    try {
      const { filename, text } = await api.exportFile(model, fmt);
      const url = URL.createObjectURL(new Blob([text], { type: "text/plain" }));
      const a = document.createElement("a");
      a.href = url;
      a.download = filename;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch (e) {
      setError(e instanceof ApiRequestError ? e.message : "Export failed.");
    } finally {
      setBusy(null);
    }
  }

  return (
    <div className="mx-auto max-w-4xl px-8 py-8">
      <PageHeader href="/export" title="Export" />
      {!model ? (
        <EmptyState
          message="Nothing to export yet. Load or generate a model first."
          links={[{ href: "/run", label: "Go to Run Analysis" }]}
        />
      ) : (
        <div className="mt-6 space-y-3">
          <p className="text-sm text-slate-500">
            Each download re-solves the current model on the API, so the file always matches the model.
          </p>
          {FILES.map((f) => (
            <div key={f.fmt} className="flex items-center justify-between gap-4 rounded-xl border border-slate-200 p-4">
              <div>
                <p className="text-sm font-medium">{f.title}</p>
                <p className="text-xs text-slate-500">{f.desc}</p>
              </div>
              <button
                onClick={() => void download(f.fmt)}
                disabled={busy !== null}
                className="shrink-0 rounded-lg bg-slate-900 px-4 py-2 text-sm text-white disabled:opacity-50"
              >
                {busy === f.fmt ? "Preparing..." : "Download"}
              </button>
            </div>
          ))}
          {error && <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
        </div>
      )}
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/globals.css' <<'__FEMIX_EOF__'
@import "tailwindcss";

/* Explicit scan roots (relative to this file) so utilities are generated
   regardless of the working directory or .gitignore. */
@source "../app";
@source "../components";
@source "../lib";

:root {
  --background: #ffffff;
  --foreground: #0f172a;
}

body {
  background: var(--background);
  color: var(--foreground);
  font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}
__FEMIX_EOF__
write_file 'apps/web/app/import/page.tsx' <<'__FEMIX_EOF__'
import { ImportPanel } from "@/components/analysis/ImportPanel";
import { ModelSummary } from "@/components/analysis/ModelSummary";
import { PageHeader } from "@/components/layout/PageHeader";

export default function ImportPage() {
  return (
    <div className="mx-auto max-w-4xl px-8 py-8">
      <PageHeader href="/import" title="Import" />
      <div className="mt-6 space-y-5">
        <ImportPanel />
        <ModelSummary />
        <p className="text-xs text-slate-400">
          Only the FEMIX JSON format is supported. Gmsh and CSV mesh import are not implemented yet.
        </p>
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/mesh/page.tsx' <<'__FEMIX_EOF__'
"use client";

import { EmptyState } from "@/components/analysis/EmptyState";
import { ModelSummary } from "@/components/analysis/ModelSummary";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";
import { PageHeader } from "@/components/layout/PageHeader";

export default function MeshPage() {
  const { model } = useAnalysis();
  return (
    <div className="mx-auto max-w-5xl px-8 py-8">
      <PageHeader href="/mesh" title="Mesh" />
      <div className="mt-6 space-y-5">
        {model ? (
          <ModelSummary />
        ) : (
          <EmptyState
            message="No mesh loaded. Generate the cantilever example or import a model."
            links={[
              { href: "/run", label: "Generate example" },
              { href: "/import", label: "Import a model" },
            ]}
          />
        )}
        <p className="rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-800 ring-1 ring-inset ring-amber-200">
          CST is too stiff in bending: one element through the depth of a cantilever gives about 77% error.
          Refine the mesh and compare results.
        </p>
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/results/page.tsx' <<'__FEMIX_EOF__'
"use client";

import { useMemo, useState } from "react";
import { EmptyState } from "@/components/analysis/EmptyState";
import { MeshViewport } from "@/components/analysis/MeshViewport";
import { ReactionsTable } from "@/components/analysis/ReactionsTable";
import { ResultCards } from "@/components/analysis/ResultCards";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";
import { PageHeader } from "@/components/layout/PageHeader";
import { fmtSci } from "@/lib/format";
import { elementField, equilibrium, minAngleDeg, STRESS_FIELDS } from "@/lib/results";
import type { StressFieldKey } from "@/lib/results";

export default function ResultsPage() {
  const { model, run } = useAnalysis();
  const [field, setField] = useState<StressFieldKey>("von_mises");
  const values = useMemo(() => (run ? elementField(run.result, field) : null), [run, field]);

  if (!model || !run) {
    return (
      <div className="mx-auto max-w-5xl px-8 py-8">
        <PageHeader href="/results" title="Results" />
        <EmptyState
          message="No results yet. Results appear here after you run an analysis; nothing is shown until the solver has produced it."
          links={[{ href: "/run", label: "Go to Run Analysis" }]}
        />
      </div>
    );
  }

  const label = STRESS_FIELDS.find((f) => f.key === field)?.label ?? field;
  const eq = equilibrium(run.result);
  const angle = minAngleDeg(run.result);
  const d = run.result.diagnostics as Record<string, unknown>;
  const diag: [string, string][] = [
    ["Solver", `${run.solver.name} ${run.solver.version}`],
    ["Formulation", run.result.condition.replace("_", " ")],
    ["DOFs (free / constrained)", `${String(d["n_free"])} / ${String(d["n_constrained"])}`],
    ["Linear solve residual", typeof d["relative_residual"] === "number" ? fmtSci(d["relative_residual"]) : "n/a"],
    ["Force equilibrium (relative)", eq ? fmtSci(eq.force_relative) : "n/a"],
    ["Moment equilibrium (relative)", eq ? fmtSci(eq.moment_relative) : "n/a"],
    ["Min element angle", angle === null ? "n/a" : `${angle.toFixed(1)}\u00b0`],
  ];

  return (
    <div className="mx-auto max-w-6xl px-8 py-8">
      <PageHeader href="/results" title="Results" />
      <div className="mt-6 space-y-5">
        <ResultCards run={run} />

        <section className="rounded-xl border border-slate-200 p-5">
          <div className="flex flex-wrap items-center gap-2">
            {STRESS_FIELDS.map((f) => (
              <button
                key={f.key}
                onClick={() => setField(f.key)}
                aria-pressed={f.key === field}
                className={`rounded-lg px-3 py-1.5 text-sm ${
                  f.key === field ? "bg-slate-900 text-white" : "border border-slate-300 hover:bg-slate-50"
                }`}
              >
                {f.label}
              </button>
            ))}
          </div>
          <div className="mt-4">
            {values ? (
              <MeshViewport nodes={model.nodes} elements={model.elements} values={values} label={`${label} (Pa)`} />
            ) : (
              <p className="text-sm text-slate-500">This field is not available in the result.</p>
            )}
          </div>
        </section>

        <div className="grid gap-5 md:grid-cols-2">
          <ReactionsTable result={run.result} />
          <section className="rounded-xl border border-slate-200 p-5">
            <h2 className="text-sm font-semibold">Diagnostics</h2>
            <dl className="mt-3 space-y-2 text-sm">
              {diag.map(([k, v]) => (
                <div key={k} className="flex justify-between gap-4">
                  <dt className="text-slate-500">{k}</dt>
                  <dd className="tabular-nums text-slate-800">{v}</dd>
                </div>
              ))}
            </dl>
            <p className="mt-4 text-xs text-slate-400">
              Linear elastic, small displacement, static. CST stresses are discontinuous between elements and
              bending is under-predicted on coarse meshes: refine and compare.
            </p>
          </section>
        </div>
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/run/page.tsx' <<'__FEMIX_EOF__'
"use client";

import Link from "next/link";
import { EmptyState } from "@/components/analysis/EmptyState";
import { GenerateForm } from "@/components/analysis/GenerateForm";
import { ModelSummary } from "@/components/analysis/ModelSummary";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";
import { PageHeader } from "@/components/layout/PageHeader";
import { fmtSeconds } from "@/lib/format";

export default function RunPage() {
  const { model, solving, solve, run, error } = useAnalysis();
  return (
    <div className="mx-auto max-w-5xl px-8 py-8">
      <PageHeader href="/run" title="Run Analysis" />
      <div className="mt-6 space-y-5">
        <GenerateForm />
        {model ? (
          <>
            <ModelSummary />
            <div className="flex flex-wrap items-center gap-4">
              <button
                onClick={() => void solve()}
                disabled={solving}
                className="rounded-lg bg-slate-900 px-5 py-2.5 text-sm font-medium text-white disabled:opacity-50"
              >
                {solving ? "Solving..." : "Run Analysis"}
              </button>
              {run && !solving && (
                <p className="text-sm text-slate-600">
                  Solved in {fmtSeconds(run.timing.solve_s)}.{" "}
                  <Link href="/results" className="font-medium text-blue-600 underline">
                    View results
                  </Link>
                </p>
              )}
            </div>
            {error && <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
          </>
        ) : (
          <EmptyState
            message="No model yet. Generate the cantilever example above, or import a FEMIX model file."
            links={[{ href: "/import", label: "Import a model" }]}
          />
        )}
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/AnalysisProvider.tsx' <<'__FEMIX_EOF__'
"use client";

import { createContext, useCallback, useContext, useMemo, useState } from "react";
import type { ModelStats, PlaneModelDoc, SolveResponse } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";

export type ModelSource = "example" | "import";

interface State {
  model: PlaneModelDoc | null;
  stats: ModelStats | null;
  source: ModelSource | null;
  label: string | null;
  run: SolveResponse | null;
  solving: boolean;
  error: string | null;
}

interface AnalysisApi extends State {
  setModel: (model: PlaneModelDoc, stats: ModelStats, source: ModelSource, label: string) => void;
  /** Solve the current model. Resolves true on success. */
  solve: () => Promise<boolean>;
}

const EMPTY: State = {
  model: null,
  stats: null,
  source: null,
  label: null,
  run: null,
  solving: false,
  error: null,
};

const Ctx = createContext<AnalysisApi | null>(null);

/**
 * In-memory workspace: the current model and its latest run.
 * Nothing is persisted yet (projects and storage arrive with the database), so a
 * page refresh clears it. Results always come from the API, never from this file.
 */
export function AnalysisProvider({ children }: { children: React.ReactNode }) {
  const [state, setState] = useState<State>(EMPTY);

  const setModel = useCallback<AnalysisApi["setModel"]>((model, stats, source, label) => {
    // a new model invalidates any previous run
    setState({ ...EMPTY, model, stats, source, label });
  }, []);

  const model = state.model;
  const solve = useCallback(async () => {
    if (!model) return false;
    setState((s) => ({ ...s, solving: true, error: null }));
    try {
      const run = await api.solvePlane(model);
      setState((s) => ({ ...s, run, solving: false }));
      return true;
    } catch (e) {
      const message = e instanceof ApiRequestError ? e.message : "Unexpected error while solving.";
      setState((s) => ({ ...s, run: null, solving: false, error: message }));
      return false;
    }
  }, [model]);

  const value = useMemo<AnalysisApi>(() => ({ ...state, setModel, solve }), [state, setModel, solve]);
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useAnalysis(): AnalysisApi {
  const v = useContext(Ctx);
  if (!v) throw new Error("useAnalysis must be used inside <AnalysisProvider>");
  return v;
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/EmptyState.tsx' <<'__FEMIX_EOF__'
import Link from "next/link";

export function EmptyState({ message, links }: { message: string; links: { href: string; label: string }[] }) {
  return (
    <div className="mt-6 flex min-h-56 flex-col items-center justify-center gap-3 rounded-xl border border-dashed border-slate-300 p-6 text-center text-sm text-slate-500">
      <p>{message}</p>
      <div className="flex gap-3">
        {links.map((l) => (
          <Link key={l.href} href={l.href} className="rounded-lg bg-slate-900 px-3 py-1.5 text-white">
            {l.label}
          </Link>
        ))}
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/GenerateForm.tsx' <<'__FEMIX_EOF__'
"use client";

import { useState } from "react";
import type { FormEvent } from "react";
import type { CantileverParams, PlaneCondition } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { useAnalysis } from "./AnalysisProvider";

const input =
  "mt-1 w-full rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500";
const select = "mt-1 w-full rounded-lg border border-slate-300 bg-white px-2 py-1.5 text-sm";

function toNumber(s: string): number {
  return Number(s.trim().replace(",", "."));
}

export function GenerateForm() {
  const { setModel } = useAnalysis();
  const [f, setF] = useState({
    length: "10", height: "1", thickness: "0.1", lengthUnit: "m",
    E: "200", stressUnit: "GPa", nu: "0.3",
    force: "-1000", forceUnit: "N",
    nx: "80", ny: "8", condition: "plane_stress" as PlaneCondition,
  });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = (k: keyof typeof f) => (v: string) => setF((s) => ({ ...s, [k]: v }));

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    const nums = [f.length, f.height, f.thickness, f.E, f.nu, f.force, f.nx, f.ny].map(toNumber);
    if (nums.some((n) => !Number.isFinite(n))) {
      setError("Every field must be a number.");
      return;
    }
    const [length, height, thickness, E, nu, force, nx, ny] = nums as [
      number, number, number, number, number, number, number, number,
    ];
    if (!Number.isInteger(nx) || !Number.isInteger(ny)) {
      setError("Mesh divisions must be whole numbers.");
      return;
    }
    const params: CantileverParams = {
      length: { value: length, unit: f.lengthUnit },
      height: { value: height, unit: f.lengthUnit },
      thickness: { value: thickness, unit: f.lengthUnit },
      E: { value: E, unit: f.stressUnit },
      nu,
      nx,
      ny,
      tip_force: { value: force, unit: f.forceUnit },
      condition: f.condition,
    };
    setBusy(true);
    setError(null);
    try {
      const r = await api.createCantilever(params);
      setModel(r.model, r.stats, "example", "Cantilever");
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not generate the model.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={onSubmit} className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Cantilever example</h2>
      <p className="mt-1 text-xs text-slate-500">
        Left edge clamped, vertical force shared over the right edge. CST needs fine meshes in bending.
      </p>
      <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
        <label className="text-xs text-slate-500">Length
          <input className={input} value={f.length} onChange={(e) => set("length")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Height
          <input className={input} value={f.height} onChange={(e) => set("height")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Thickness
          <input className={input} value={f.thickness} onChange={(e) => set("thickness")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Length unit
          <select className={select} value={f.lengthUnit} onChange={(e) => set("lengthUnit")(e.target.value)}>
            <option value="m">m</option>
            <option value="mm">mm</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Young&apos;s modulus E
          <input className={input} value={f.E} onChange={(e) => set("E")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Stress unit
          <select className={select} value={f.stressUnit} onChange={(e) => set("stressUnit")(e.target.value)}>
            <option value="GPa">GPa</option>
            <option value="MPa">MPa</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Poisson&apos;s ratio {"\u03bd"}
          <input className={input} value={f.nu} onChange={(e) => set("nu")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Formulation
          <select className={select} value={f.condition} onChange={(e) => set("condition")(e.target.value)}>
            <option value="plane_stress">Plane stress</option>
            <option value="plane_strain">Plane strain</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Tip force (+y up)
          <input className={input} value={f.force} onChange={(e) => set("force")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Force unit
          <select className={select} value={f.forceUnit} onChange={(e) => set("forceUnit")(e.target.value)}>
            <option value="N">N</option>
            <option value="kN">kN</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Divisions along length
          <input className={input} value={f.nx} onChange={(e) => set("nx")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Divisions through height
          <input className={input} value={f.ny} onChange={(e) => set("ny")(e.target.value)} />
        </label>
      </div>
      {error && <p className="mt-3 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
      <button
        type="submit"
        disabled={busy}
        className="mt-4 rounded-lg border border-slate-300 px-4 py-2 text-sm font-medium hover:bg-slate-50 disabled:opacity-50"
      >
        {busy ? "Generating..." : "Generate model"}
      </button>
    </form>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/ImportPanel.tsx' <<'__FEMIX_EOF__'
"use client";

import { useState } from "react";
import type { ChangeEvent } from "react";
import Link from "next/link";
import type { PlaneModelDoc, ValidateResponse } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { useAnalysis } from "./AnalysisProvider";

const MAX_BYTES = 20 * 1024 * 1024;

export function ImportPanel() {
  const { setModel, label } = useAnalysis();
  const [picked, setPicked] = useState<{ name: string; doc: unknown; res: ValidateResponse } | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loaded, setLoaded] = useState(false);

  async function onFile(e: ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setError(null);
    setPicked(null);
    setLoaded(false);
    if (file.size > MAX_BYTES) {
      setError("File is larger than 20 MB.");
      return;
    }
    let doc: unknown;
    try {
      doc = JSON.parse(await file.text());
    } catch {
      setError("That file is not valid JSON.");
      return;
    }
    try {
      setPicked({ name: file.name, doc, res: await api.validateModel(doc) });
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not validate the file.");
    }
  }

  function useModel() {
    if (!picked?.res.valid || !picked.res.stats) return;
    setModel(picked.doc as PlaneModelDoc, picked.res.stats, "import", picked.name);
    setLoaded(true);
  }

  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">FEMIX plane model (.json)</h2>
      <p className="mt-1 text-xs text-slate-500">
        Schema <code>femix.plane_model</code> v1.0, SI units only. Files in other units are rejected,
        never converted silently. The file is validated by the API before it is accepted.
      </p>
      <input
        type="file"
        accept=".json,application/json"
        onChange={onFile}
        className="mt-4 block w-full text-sm text-slate-600 file:mr-3 file:rounded-lg file:border-0 file:bg-slate-900 file:px-3 file:py-1.5 file:text-sm file:text-white"
      />
      {error && <p className="mt-3 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
      {picked && (
        <div className="mt-4 text-sm">
          {picked.res.valid && picked.res.stats ? (
            <div className="rounded-lg bg-emerald-50 px-3 py-2 text-emerald-800">
              <p className="font-medium">{picked.name} is a valid model.</p>
              <p className="mt-1 text-xs">
                {picked.res.stats.n_nodes} nodes, {picked.res.stats.n_elements} triangles,{" "}
                {picked.res.stats.condition.replace("_", " ")}.
              </p>
            </div>
          ) : (
            <div className="rounded-lg bg-red-50 px-3 py-2 text-red-800">
              <p className="font-medium">{picked.name} was rejected.</p>
              <ul className="mt-1 list-disc pl-5 text-xs">
                {picked.res.errors.map((m) => (
                  <li key={m}>{m}</li>
                ))}
              </ul>
            </div>
          )}
          {picked.res.valid && (
            <button
              onClick={useModel}
              className="mt-3 rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white"
            >
              Use this model
            </button>
          )}
        </div>
      )}
      {loaded && (
        <p className="mt-3 text-sm text-slate-600">
          Loaded {label}. Continue to{" "}
          <Link href="/run" className="font-medium text-blue-600 underline">
            Run Analysis
          </Link>
          .
        </p>
      )}
    </section>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/MeshViewport.tsx' <<'__FEMIX_EOF__'
import { colorAt, gradientCss, normalize, range } from "@/lib/colormap";
import { fmtStress } from "@/lib/format";
import { fitView } from "@/lib/geometry";

interface Props {
  nodes: number[][];
  elements: number[][];
  /** One value per element (Pa). Omit to draw the bare mesh. */
  values?: number[];
  label?: string;
}

/** Presentational 2D viewport: triangles coloured by an element field. No hooks, no state. */
export function MeshViewport({ nodes, elements, values, label }: Props) {
  const view = fitView(nodes);
  const [lo, hi] = values ? range(values) : [0, 0];
  const dense = elements.length > 4000;

  const polygons = elements.map((tri, e) => {
    const pts = tri
      .map((i) => {
        const n = nodes[i];
        const [sx, sy] = view.project(n?.[0] ?? 0, n?.[1] ?? 0);
        return `${sx.toFixed(2)},${sy.toFixed(2)}`;
      })
      .join(" ");
    const v = values?.[e];
    const fill = v === undefined ? "#e2e8f0" : colorAt(normalize(v, lo, hi));
    return (
      <polygon
        key={e}
        points={pts}
        fill={fill}
        stroke={dense && v !== undefined ? fill : "rgba(15,23,42,0.35)"}
        strokeWidth={0.4}
        strokeLinejoin="round"
      />
    );
  });

  return (
    <figure className="m-0">
      <svg
        viewBox={`0 0 ${view.width} ${view.height}`}
        role="img"
        aria-label={label ? `Mesh coloured by ${label}` : "Mesh"}
        style={{ width: "100%", height: "auto", display: "block" }}
      >
        {polygons}
      </svg>
      {values && (
        <figcaption className="mt-3">
          <div className="h-3 w-full rounded" style={{ background: gradientCss("to right") }} />
          <div className="mt-1 flex justify-between text-xs text-slate-600">
            <span>{fmtStress(lo)}</span>
            <span className="text-slate-500">{label}</span>
            <span>{fmtStress(hi)}</span>
          </div>
          <p className="mt-1 text-xs text-slate-400">
            Element values, constant per element and not averaged (CST).
          </p>
        </figcaption>
      )}
    </figure>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/ModelSummary.tsx' <<'__FEMIX_EOF__'
"use client";

import { fmtLength } from "@/lib/format";
import { useAnalysis } from "./AnalysisProvider";
import { MeshViewport } from "./MeshViewport";

export function ModelSummary() {
  const { model, stats, label, source } = useAnalysis();
  if (!model || !stats) return null;
  const [min, max] = stats.bbox_m;
  const w = (max?.[0] ?? 0) - (min?.[0] ?? 0);
  const h = (max?.[1] ?? 0) - (min?.[1] ?? 0);
  const rows: [string, string][] = [
    ["Source", `${label ?? "Model"} (${source === "import" ? "imported file" : "generated example"})`],
    ["Nodes / triangles", `${stats.n_nodes} / ${stats.n_elements}`],
    ["DOFs", String(stats.n_dof)],
    ["Extent", `${fmtLength(w)} \u00d7 ${fmtLength(h)}`],
    ["Formulation", stats.condition.replace("_", " ")],
    ["Constrained DOFs / loads", `${stats.n_supports} / ${stats.n_loads}`],
  ];
  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Current model</h2>
      <dl className="mt-3 grid grid-cols-2 gap-x-6 gap-y-2 text-sm md:grid-cols-3">
        {rows.map(([k, v]) => (
          <div key={k}>
            <dt className="text-xs uppercase text-slate-400">{k}</dt>
            <dd className="text-slate-700">{v}</dd>
          </div>
        ))}
      </dl>
      <div className="mt-4 overflow-hidden rounded-lg border border-slate-200 p-2">
        <MeshViewport nodes={model.nodes} elements={model.elements} />
      </div>
    </section>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/ReactionsTable.tsx' <<'__FEMIX_EOF__'
import type { PlaneSolverResult } from "@femix/shared-types";
import { fmtForce } from "@/lib/format";

const MAX_ROWS = 40;

export function ReactionsTable({ result }: { result: PlaneSolverResult }) {
  const rows = [...result.reactions].sort((a, b) => a.node - b.node || a.component.localeCompare(b.component));
  const sum = (c: "x" | "y") => rows.filter((r) => r.component === c).reduce((s, r) => s + r.value, 0);
  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Support reactions</h2>
      <p className="mt-1 text-xs text-slate-500">R = K u {"\u2212"} F at constrained DOFs.</p>
      <div className="mt-3 max-h-64 overflow-auto">
        <table className="w-full text-left text-sm">
          <thead className="text-xs uppercase text-slate-400">
            <tr><th className="py-1 pr-4">Node</th><th className="pr-4">Dir</th><th className="text-right">Reaction</th></tr>
          </thead>
          <tbody>
            {rows.slice(0, MAX_ROWS).map((r) => (
              <tr key={`${r.node}-${r.component}`} className="border-t border-slate-100">
                <td className="py-1 pr-4">{r.node}</td>
                <td className="pr-4">{r.component}</td>
                <td className="text-right tabular-nums">{fmtForce(r.value)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {rows.length > MAX_ROWS && (
          <p className="mt-2 text-xs text-slate-400">Showing {MAX_ROWS} of {rows.length}. Export for all.</p>
        )}
      </div>
      <p className="mt-3 border-t border-slate-200 pt-2 text-sm">
        {"\u03a3"}Rx = <b>{fmtForce(sum("x"))}</b> &nbsp; {"\u03a3"}Ry = <b>{fmtForce(sum("y"))}</b>
      </p>
    </section>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/ResultCards.tsx' <<'__FEMIX_EOF__'
import type { SolveResponse } from "@femix/shared-types";
import { fmtLength, fmtSci, fmtSeconds, fmtStress } from "@/lib/format";
import { elementField, equilibrium, maxDisplacement } from "@/lib/results";

function Card({ label, value, hint }: { label: string; value: string; hint?: string }) {
  return (
    <div className="rounded-xl border border-slate-200 p-4">
      <p className="text-xs text-slate-500">{label}</p>
      <p className="mt-1 text-xl font-semibold tracking-tight">{value}</p>
      {hint && <p className="mt-0.5 text-xs text-slate-400">{hint}</p>}
    </div>
  );
}

export function ResultCards({ run }: { run: SolveResponse }) {
  const vm = elementField(run.result, "von_mises") ?? [];
  const maxVm = vm.length ? Math.max(...vm) : 0;
  const eq = equilibrium(run.result);
  return (
    <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
      <Card label="Max displacement" value={fmtLength(maxDisplacement(run.result))} hint="nodal magnitude" />
      <Card label="Max von Mises" value={fmtStress(maxVm)} hint="raw element value" />
      <Card label="Elements" value={String(run.stats.n_elements)} hint={`${run.stats.n_dof} DOFs`} />
      <Card
        label="Solve time"
        value={fmtSeconds(run.timing.solve_s)}
        hint={eq ? `equilibrium ${fmtSci(Math.max(eq.force_relative, eq.moment_relative))}` : undefined}
      />
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/AppShell.tsx' <<'__FEMIX_EOF__'
import { AnalysisProvider } from "@/components/analysis/AnalysisProvider";
import { Sidebar } from "./Sidebar";

export function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <AnalysisProvider>
      <div className="flex min-h-screen">
        <Sidebar />
        <main className="min-w-0 flex-1">{children}</main>
      </div>
    </AnalysisProvider>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/Icon.tsx' <<'__FEMIX_EOF__'
import type { IconName } from "@/lib/nav";

const PATHS: Record<IconName, string> = {
  plus: "M12 5v14M5 12h14",
  folder: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
  cube: "M12 3l8 4.5v9L12 21l-8-4.5v-9L12 3zM12 12l8-4.5M12 12v9M12 12L4 7.5",
  upload: "M12 16V4m0 0l-4 4m4-4l4 4M4 20h16",
  download: "M12 4v12m0 0l-4-4m4 4l4-4M4 20h16",
  mesh: "M3 3h18v18H3zM3 12h18M12 3v18M3 3l18 18",
  layers: "M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5",
  load: "M12 3v13m0 0l-4-4m4 4l4-4M5 21h14",
  play: "M7 4l13 8-13 8z",
  chart: "M4 20h16M7 16v-5M12 16V6M17 16v-8",
  check: "M5 13l4 4L19 7",
  book: "M5 4h10a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3V4zM5 17a3 3 0 0 1 3-3h10",
  gear: "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19 12h2M3 12h2M12 3v2M12 19v2M5.6 5.6L7 7M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4",
};

/**
 * Icons carry explicit width/height attributes so they stay 16px even if a CSS
 * class fails to load (an SVG with no size stretches to fill its container).
 */
export function Icon({
  name,
  size = 16,
  className = "",
}: {
  name: IconName;
  size?: number;
  className?: string;
}) {
  return (
    <svg
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      className={["shrink-0", className].filter(Boolean).join(" ")}
    >
      <path d={PATHS[name]} />
    </svg>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/PageHeader.tsx' <<'__FEMIX_EOF__'
import { ALL_ITEMS } from "@/lib/nav";
import { StatusBadge } from "./StatusBadge";

export function PageHeader({ href, title }: { href: string; title: string }) {
  const item = ALL_ITEMS.find((i) => i.href === href);
  return (
    <header className="flex items-start justify-between gap-4 border-b border-slate-200 pb-5">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
        {item && <p className="mt-1 text-sm text-slate-500">{item.summary}</p>}
      </div>
      {item && <StatusBadge status={item.status} />}
    </header>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/Sidebar.tsx' <<'__FEMIX_EOF__'
"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { ALL_ITEMS, NAV, STATUS_LABEL } from "@/lib/nav";
import { Icon } from "./Icon";

/** The most specific (longest) matching href wins, so /projects/new does not also light up /projects. */
function activeHref(pathname: string): string | null {
  let best: string | null = null;
  for (const item of ALL_ITEMS) {
    const hit = pathname === item.href || pathname.startsWith(item.href + "/");
    if (hit && (best === null || item.href.length > best.length)) best = item.href;
  }
  return best;
}

export function Sidebar() {
  const pathname = usePathname();
  const active = activeHref(pathname);

  return (
    <aside className="sticky top-0 flex h-screen w-64 shrink-0 flex-col overflow-y-auto border-r border-slate-200 bg-white px-4 py-5">
      <Link href="/" className="px-2">
        <div className="text-2xl font-bold tracking-tight">
          FE<span className="text-red-500">M</span>IX
        </div>
        <p className="mt-0.5 text-xs text-slate-500">Simulate · Analyze · Engineer</p>
      </Link>

      <nav className="mt-6 flex flex-1 flex-col gap-5" aria-label="Main">
        {NAV.map((group) => (
          <div key={group.title}>
            <p className="px-2 pb-1 text-[11px] font-medium uppercase tracking-wider text-slate-400">
              {group.title}
            </p>
            <ul className="flex flex-col gap-0.5">
              {group.items.map((item) => {
                const isActive = item.href === active;
                return (
                  <li key={item.href}>
                    <Link
                      href={item.href}
                      aria-current={isActive ? "page" : undefined}
                      title={`${item.label}: ${STATUS_LABEL[item.status]}`}
                      className={`flex items-center gap-3 rounded-lg px-2.5 py-2 text-sm transition-colors ${
                        isActive
                          ? "bg-blue-50 font-medium text-blue-600"
                          : "text-slate-700 hover:bg-slate-50"
                      }`}
                    >
                      <Icon name={item.icon} />
                      <span className="flex-1">{item.label}</span>
                      <span
                        aria-hidden="true"
                        className={`h-1.5 w-1.5 rounded-full ${
                          item.status === "live"
                            ? "bg-emerald-500"
                            : item.status === "engine"
                              ? "bg-amber-400"
                              : "bg-slate-300"
                        }`}
                      />
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </nav>

      <div className="mt-6 border-t border-slate-200 px-2 pt-4 text-xs text-slate-500">
        <p className="flex flex-wrap items-center gap-x-3 gap-y-1">
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-emerald-500" /> Live</span>
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-amber-400" /> Engine only</span>
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-slate-300" /> Planned</span>
        </p>
        <p className="mt-2">v0.1.0 · research build</p>
        <p className="mt-0.5">Not certified engineering software.</p>
      </div>
    </aside>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/StatusBadge.tsx' <<'__FEMIX_EOF__'
import { STATUS_LABEL, type NavStatus } from "@/lib/nav";

export function StatusBadge({ status }: { status: NavStatus }) {
  const style =
    status === "live"
      ? "bg-emerald-50 text-emerald-700 ring-emerald-200"
      : status === "engine"
        ? "bg-amber-50 text-amber-700 ring-amber-200"
        : "bg-slate-100 text-slate-600 ring-slate-200";
  return (
    <span className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset ${style}`}>
      {STATUS_LABEL[status]}
    </span>
  );
}
__FEMIX_EOF__
write_file 'apps/web/lib/api.ts' <<'__FEMIX_EOF__'
import type {
  CantileverParams,
  CantileverResponse,
  ApiErrorBody,
  ExportFormat,
  HealthResponse,
  PlaneModelDoc,
  SolveResponse,
  ValidateResponse,
} from "@femix/shared-types";

export class ApiRequestError extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.name = "ApiRequestError";
    this.code = code;
  }
}

const UNREACHABLE =
  "Cannot reach the FEMIX API. Install it once with `pip install fastapi uvicorn`, " +
  "then restart `pnpm dev` (the API runs on port 8000).";

/** Browser code talks to the API through the Next.js rewrite at /api/femix. */
export function createClient(base: string) {
  async function send(path: string, body?: unknown): Promise<{ res: Response; text: string }> {
    let res: Response;
    try {
      res = await fetch(`${base}${path}`, {
        method: body === undefined ? "GET" : "POST",
        headers: body === undefined ? undefined : { "Content-Type": "application/json" },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
    } catch {
      throw new ApiRequestError("unreachable", UNREACHABLE);
    }
    const text = await res.text();
    if (!res.ok) {
      let parsed: ApiErrorBody | null = null;
      try {
        parsed = JSON.parse(text) as ApiErrorBody;
      } catch {
        /* not JSON: proxy error page */
      }
      throw new ApiRequestError(
        parsed?.error?.code ?? `http_${res.status}`,
        parsed?.error?.message ?? `The API did not respond correctly (HTTP ${res.status}). ${UNREACHABLE}`,
      );
    }
    return { res, text };
  }

  async function json<T>(path: string, body?: unknown): Promise<T> {
    const { text } = await send(path, body);
    return JSON.parse(text) as T;
  }

  return {
    health: () => json<HealthResponse>("/health"),
    createCantilever: (params: CantileverParams) =>
      json<CantileverResponse>("/v1/examples/cantilever", params),
    validateModel: (model: unknown) => json<ValidateResponse>("/v1/models/validate", model),
    solvePlane: (model: PlaneModelDoc) => json<SolveResponse>("/v1/solve/plane", model),
    async exportFile(model: PlaneModelDoc, fmt: ExportFormat): Promise<{ filename: string; text: string }> {
      const { res, text } = await send(`/v1/export/${fmt}`, model);
      const disposition = res.headers.get("Content-Disposition") ?? "";
      const match = /filename="?([^";]+)"?/.exec(disposition);
      return { filename: match?.[1] ?? `femix_${fmt}`, text };
    },
  };
}

export const api = createClient("/api/femix");
__FEMIX_EOF__
write_file 'apps/web/lib/colormap.ts' <<'__FEMIX_EOF__'
/** Blue -> cyan -> green -> yellow -> red, like a classic FEA contour legend. */
const STOPS: [number, [number, number, number]][] = [
  [0.0, [37, 52, 255]],
  [0.25, [0, 200, 255]],
  [0.5, [60, 220, 90]],
  [0.75, [255, 230, 40]],
  [1.0, [235, 40, 30]],
];

export function colorAt(t: number): string {
  const x = Math.min(1, Math.max(0, Number.isFinite(t) ? t : 0));
  for (let i = 1; i < STOPS.length; i++) {
    const hi = STOPS[i];
    const lo = STOPS[i - 1];
    if (!hi || !lo) continue;
    if (x <= hi[0]) {
      const f = (x - lo[0]) / (hi[0] - lo[0]);
      const c = lo[1].map((v, k) => Math.round(v + f * ((hi[1][k] ?? v) - v)));
      return `rgb(${c[0]},${c[1]},${c[2]})`;
    }
  }
  return "rgb(235,40,30)";
}

/** Map a value into [0,1]. A constant field maps to the middle of the scale. */
export function normalize(v: number, min: number, max: number): number {
  const span = max - min;
  if (!(span > 0)) return 0.5;
  return (v - min) / span;
}

export function gradientCss(direction: "to right" | "to top" = "to right"): string {
  const parts = STOPS.map(([t]) => `${colorAt(t)} ${Math.round(t * 100)}%`);
  return `linear-gradient(${direction}, ${parts.join(", ")})`;
}

export function range(values: number[]): [number, number] {
  let lo = Infinity;
  let hi = -Infinity;
  for (const v of values) {
    if (v < lo) lo = v;
    if (v > hi) hi = v;
  }
  return Number.isFinite(lo) ? [lo, hi] : [0, 0];
}
__FEMIX_EOF__
write_file 'apps/web/lib/format.ts' <<'__FEMIX_EOF__'
function trim(x: number, digits: number): string {
  if (x === 0 || !Number.isFinite(x)) return String(x === 0 ? 0 : x);
  const s = Number(x.toPrecision(digits)).toString();
  return s;
}

export function fmtStress(pa: number, digits = 4): string {
  const a = Math.abs(pa);
  if (a >= 1e9) return `${trim(pa / 1e9, digits)} GPa`;
  if (a >= 1e6) return `${trim(pa / 1e6, digits)} MPa`;
  if (a >= 1e3) return `${trim(pa / 1e3, digits)} kPa`;
  return `${trim(pa, digits)} Pa`;
}

export function fmtLength(m: number, digits = 4): string {
  const a = Math.abs(m);
  if (a === 0) return "0 m";
  if (a >= 1) return `${trim(m, digits)} m`;
  if (a >= 1e-5) return `${trim(m * 1e3, digits)} mm`;   // structural deflections read in mm down to 0.01 mm
  return `${trim(m * 1e6, digits)} \u00b5m`;
}

export function fmtForce(n: number, digits = 4): string {
  return Math.abs(n) >= 1e3 ? `${trim(n / 1e3, digits)} kN` : `${trim(n, digits)} N`;
}

export function fmtSci(x: number, digits = 1): string {
  return x === 0 ? "0" : x.toExponential(digits);
}

export function fmtSeconds(s: number): string {
  return s < 1 ? `${Math.round(s * 1000)} ms` : `${s.toFixed(2)} s`;
}
__FEMIX_EOF__
write_file 'apps/web/lib/geometry.ts' <<'__FEMIX_EOF__'
export interface ViewBox {
  width: number;
  height: number;
  /** model (x, y) -> svg (sx, sy), +y pointing up */
  project: (x: number, y: number) => [number, number];
}

/** Fit a node cloud into an SVG of fixed width, choosing the height from the aspect ratio. */
export function fitView(nodes: number[][], width = 900, pad = 24, minHeight = 140, maxHeight = 520): ViewBox {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const n of nodes) {
    const x = n[0] ?? 0;
    const y = n[1] ?? 0;
    if (x < x0) x0 = x;
    if (x > x1) x1 = x;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
  }
  if (!Number.isFinite(x0)) {
    return { width, height: minHeight, project: (x, y) => [x, y] };
  }
  const dx = Math.max(x1 - x0, 1e-12);
  const dy = Math.max(y1 - y0, 1e-12);
  let scale = (width - 2 * pad) / dx;
  let height = dy * scale + 2 * pad;
  if (height > maxHeight) {
    height = maxHeight;
    scale = (maxHeight - 2 * pad) / dy;
  }
  height = Math.max(height, minHeight);
  const ox = (width - dx * scale) / 2;
  const oy = (height - dy * scale) / 2;
  return {
    width,
    height,
    project: (x, y) => [ox + (x - x0) * scale, height - oy - (y - y0) * scale],
  };
}
__FEMIX_EOF__
write_file 'apps/web/lib/nav.ts' <<'__FEMIX_EOF__'
/**
 * Platform navigation. `status` is an honest statement of what is wired:
 *  - "live": works end to end through the API (needs the API running)
 *  - "engine": the Python solver/library supports it; web + API wiring pending
 *  - "planned": not implemented yet
 * Never mark an item as available until it works with real API data.
 */
export type NavStatus = "live" | "engine" | "planned";

export type IconName =
  | "plus" | "folder" | "cube" | "upload" | "download" | "mesh" | "layers"
  | "load" | "play" | "chart" | "check" | "book" | "gear";

export interface NavItem {
  label: string;
  href: string;
  icon: IconName;
  status: NavStatus;
  phase: string;
  summary: string;
}

export interface NavGroup {
  title: string;
  items: NavItem[];
}

export const NAV: NavGroup[] = [
  {
    title: "Workspace",
    items: [
      { label: "New Project", href: "/projects/new", icon: "plus", status: "planned", phase: "Phase 3-4", summary: "Create a project and choose an analysis type." },
      { label: "My Projects", href: "/projects", icon: "folder", status: "planned", phase: "Phase 3", summary: "Projects, model revisions and run history." },
      { label: "Examples", href: "/examples", icon: "cube", status: "engine", phase: "Phase 2", summary: "1D bar and 2D cantilever reference problems." },
    ],
  },
  {
    title: "Model",
    items: [
      { label: "Import", href: "/import", icon: "upload", status: "live", phase: "Phase 2-4", summary: "Bring in a FEMIX model file or a supported mesh." },
      { label: "Mesh", href: "/mesh", icon: "mesh", status: "live", phase: "Phase 2-4", summary: "Generate, inspect and validate triangular meshes." },
      { label: "Materials", href: "/materials", icon: "layers", status: "engine", phase: "Phase 2-4", summary: "Isotropic linear elastic material with explicit units." },
      { label: "Loads & Supports", href: "/loads", icon: "load", status: "engine", phase: "Phase 2-4", summary: "Fixed supports, prescribed displacements, nodal forces." },
    ],
  },
  {
    title: "Analysis",
    items: [
      { label: "Run Analysis", href: "/run", icon: "play", status: "live", phase: "Phase 3-4", summary: "Submit a static analysis and follow the job." },
      { label: "Results", href: "/results", icon: "chart", status: "live", phase: "Phase 5", summary: "Displacement, stress, von Mises, reactions." },
      { label: "Export", href: "/export", icon: "download", status: "live", phase: "Phase 2-5", summary: "CSV and VTK result files." },
    ],
  },
  {
    title: "Reference",
    items: [
      { label: "Validation", href: "/validation", icon: "check", status: "engine", phase: "Phase 6", summary: "Benchmarks and measured numerical errors." },
      { label: "Docs", href: "/docs", icon: "book", status: "planned", phase: "Phase 4", summary: "Theory, formulations and user guide." },
      { label: "Settings", href: "/settings", icon: "gear", status: "planned", phase: "Phase 4", summary: "Display units and workspace preferences." },
    ],
  },
];

export const ALL_ITEMS: NavItem[] = NAV.flatMap((g) => g.items);

export const STATUS_LABEL: Record<NavStatus, string> = {
  live: "Live \u00b7 needs API",
  engine: "Engine ready · UI pending",
  planned: "Planned",
};
__FEMIX_EOF__
write_file 'apps/web/lib/results.ts' <<'__FEMIX_EOF__'
import type { PlaneSolverResult } from "@femix/shared-types";

export type StressFieldKey = "von_mises" | "sx" | "sy" | "txy" | "sigma_z";

export const STRESS_FIELDS: { key: StressFieldKey; label: string }[] = [
  { key: "von_mises", label: "von Mises" },
  { key: "sx", label: "\u03c3x" },
  { key: "sy", label: "\u03c3y" },
  { key: "txy", label: "\u03c4xy" },
  { key: "sigma_z", label: "\u03c3z" },
];

const COLUMN: Record<"sx" | "sy" | "txy", number> = { sx: 0, sy: 1, txy: 2 };

/** One value per element, in Pa. Raw CST output: constant per element, not averaged. */
export function elementField(result: PlaneSolverResult, key: StressFieldKey): number[] | null {
  if (key === "von_mises" || key === "sigma_z") {
    const v = result.fields[key]?.values;
    return Array.isArray(v) ? (v as number[]) : null;
  }
  const rows = result.fields["stress"]?.values as number[][] | undefined;
  if (!rows) return null;
  return rows.map((r) => r[COLUMN[key]] ?? NaN);
}

/** Largest nodal displacement magnitude in metres. */
export function maxDisplacement(result: PlaneSolverResult): number {
  const rows = result.fields["displacement"]?.values as number[][] | undefined;
  if (!rows) return 0;
  let m = 0;
  for (const r of rows) m = Math.max(m, Math.hypot(r[0] ?? 0, r[1] ?? 0));
  return m;
}

export interface EquilibriumDiag {
  force_relative: number;
  moment_relative: number;
}

export function equilibrium(result: PlaneSolverResult): EquilibriumDiag | null {
  const eq = result.diagnostics["equilibrium"] as Partial<EquilibriumDiag> | undefined;
  if (!eq || typeof eq.force_relative !== "number" || typeof eq.moment_relative !== "number") return null;
  return { force_relative: eq.force_relative, moment_relative: eq.moment_relative };
}

export function minAngleDeg(result: PlaneSolverResult): number | null {
  const q = result.diagnostics["mesh_quality"] as { min_angle_deg?: number } | undefined;
  return typeof q?.min_angle_deg === "number" ? q.min_angle_deg : null;
}
__FEMIX_EOF__
write_file 'apps/web/next.config.ts' <<'__FEMIX_EOF__'
import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  transpilePackages: ["@femix/shared-types"],
  // The browser calls /api/femix/*; Next forwards it to the Python API (no CORS needed).
  async rewrites() {
    const api = process.env.FEMIX_API_URL ?? "http://127.0.0.1:8000";
    return [{ source: "/api/femix/:path*", destination: `${api}/:path*` }];
  },
};

export default nextConfig;
__FEMIX_EOF__
write_file 'packages/shared-types/src/index.ts' <<'__FEMIX_EOF__'
/**
 * Contract types shared by the web app and (later) the API.
 * Solver result shapes mirror femix-core `to_dict()` (schema_version "1.0").
 * Units are always explicit; SI internally (m, N, Pa).
 */

export type SchemaVersion = "1.0";

export type JobStatus =
  | "draft"
  | "queued"
  | "running"
  | "completed"
  | "failed"
  | "cancelled";

export type FieldAssociation = "node" | "element";

export type PlaneCondition = "plane_stress" | "plane_strain";

export interface ResultField {
  association: FieldAssociation;
  unit: string;
  components?: string[];
  values: number[] | number[][];
}

/** 1D bar result (femix-core BarResult.to_dict). */
export interface SolverResult {
  schema_version: SchemaVersion;
  status: "completed" | "failed";
  analysis_type: "linear_static";
  fields: Record<string, ResultField>;
  reactions: Record<string, { value: number; unit: string }> | ReactionEntry[];
  diagnostics: Record<string, unknown>;
}

export interface ReactionEntry {
  node: number;
  component: "x" | "y";
  value: number;
  unit: "N";
}

/** 2D CST result (femix-core PlaneResult.to_dict). */
export interface PlaneSolverResult {
  schema_version: SchemaVersion;
  status: "completed" | "failed";
  analysis_type: "linear_static";
  condition: PlaneCondition;
  fields: Record<string, ResultField>;
  reactions: ReactionEntry[];
  diagnostics: Record<string, unknown>;
}

/** Assumptions the UI must always be able to display (README: visible assumptions). */
export interface AnalysisAssumptions {
  analysisType: "linear_static";
  material: "linear_elastic_isotropic";
  deformation: "small_displacement";
  elements: ("bar_1d" | "cst_triangle")[];
  planeConditions: PlaneCondition[];
  internalUnits: { length: "m"; force: "N"; stress: "Pa" };
}

export const SUPPORTED_ASSUMPTIONS: AnalysisAssumptions = {
  analysisType: "linear_static",
  material: "linear_elastic_isotropic",
  deformation: "small_displacement",
  elements: ["bar_1d", "cst_triangle"],
  planeConditions: ["plane_stress", "plane_strain"],
  internalUnits: { length: "m", force: "N", stress: "Pa" },
};

// ---------------------------------------------------------------- API contract (v1)

export interface Quantity {
  value: number;
  unit: string;
}

export interface BoundaryEntry {
  node: number;
  component: "x" | "y";
  value: number;
}

/** femix.plane_model JSON document (femix-core io/model_json.py). SI units only. */
export interface PlaneModelDoc {
  schema: "femix.plane_model";
  schema_version: "1.0";
  units: { length: "m"; force: "N"; stress: "Pa" };
  condition: PlaneCondition;
  nodes: number[][];
  elements: number[][];
  material: { E: number[]; nu: number[] };
  thickness: number[];
  supports: BoundaryEntry[];
  loads: BoundaryEntry[];
}

export interface ModelStats {
  n_nodes: number;
  n_elements: number;
  n_dof: number;
  n_supports: number;
  n_loads: number;
  condition: PlaneCondition;
  bbox_m: number[][];
}

export interface CantileverParams {
  length: Quantity;
  height: Quantity;
  thickness: Quantity;
  E: Quantity;
  nu: number;
  nx: number;
  ny: number;
  tip_force: Quantity;
  condition: PlaneCondition;
}

export interface CantileverResponse {
  model: PlaneModelDoc;
  stats: ModelStats;
}

export interface ValidateResponse {
  valid: boolean;
  errors: string[];
  stats: ModelStats | null;
}

export interface SolveResponse {
  api_version: string;
  solver: { name: string; version: string };
  timing: { solve_s: number };
  result: PlaneSolverResult;
  stats: ModelStats;
}

export interface HealthResponse {
  status: "ok";
  api_version: string;
  solver: { name: string; version: string };
  limits: { max_elements: number };
}

export interface ApiErrorBody {
  error: { code: string; message: string; details?: unknown };
}

export type ExportFormat = "nodal_csv" | "elements_csv" | "reactions_csv" | "vtk";
__FEMIX_EOF__
write_file 'pnpm-workspace.yaml' <<'__FEMIX_EOF__'
packages:
  - "apps/*"
  - "packages/*"
  - "services/*"
__FEMIX_EOF__
write_file 'services/api/dev.py' <<'__FEMIX_EOF__'
"""Start the API for `pnpm dev`. Exits cleanly (code 0) with instructions if the
Python dependencies are missing, so the web app keeps running."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

try:
    import fastapi  # noqa: F401
    import uvicorn
except ImportError:
    print("\n[femix-api] FastAPI/uvicorn are not installed, so the API was NOT started.")
    print("[femix-api] Install them once with:   pip install fastapi uvicorn")
    print("[femix-api] then restart `pnpm dev`. The web app is running without the API.\n")
    sys.exit(0)

import femix_api  # noqa: E402,F401  (adds the monorepo femix-core to sys.path if needed)

port = int(os.environ.get("FEMIX_API_PORT", "8000"))
uvicorn.run("femix_api.main:app", host="127.0.0.1", port=port, reload=True,
            reload_dirs=[os.path.join(HERE, "femix_api")])
__FEMIX_EOF__
write_file 'services/api/femix_api/__init__.py' <<'__FEMIX_EOF__'
from . import _bootstrap  # noqa: F401  (must run before any `import femix`)

__version__ = "0.1.0"
__FEMIX_EOF__
write_file 'services/api/femix_api/_bootstrap.py' <<'__FEMIX_EOF__'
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
__FEMIX_EOF__
write_file 'services/api/femix_api/main.py' <<'__FEMIX_EOF__'
"""FastAPI wiring. All logic lives in service.py (framework-free, unit tested)."""
from fastapi import Body, FastAPI, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from . import service

app = FastAPI(title="FEMIX API", version=service.API_VERSION)

# The web app normally reaches us through a Next.js rewrite; CORS covers direct access.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(service.ApiError)
async def api_error_handler(_request, exc: service.ApiError):
    return JSONResponse(status_code=exc.status, content=exc.to_dict())


@app.get("/health")
def health():
    return service.health()


@app.post("/v1/examples/cantilever")
def example_cantilever(params: dict | None = Body(default=None)):
    return service.make_cantilever(params)


@app.post("/v1/models/validate")
def validate_model(model: dict = Body(...)):
    return service.validate_model(model)


@app.post("/v1/solve/plane")
def solve_plane(model: dict = Body(...)):
    return service.solve_plane(model)


@app.post("/v1/export/{fmt}")
def export_file(fmt: str, model: dict = Body(...)):
    name, media, text = service.export_file(model, fmt)
    return Response(
        content=text,
        media_type=media,
        headers={"Content-Disposition": f'attachment; filename="{name}"'},
    )
__FEMIX_EOF__
write_file 'services/api/femix_api/service.py' <<'__FEMIX_EOF__'
"""Framework-free API logic. main.py only maps HTTP onto these functions.

Every function takes/returns plain JSON-compatible dicts and raises ApiError for
anything the caller should see. Units in/out are explicit; the solver is SI.
"""
from __future__ import annotations

import json
import math
import time

import femix
from femix.core.plane_builders import cantilever_plate
from femix.core.plane_model import PLANE_CONDITIONS
from femix.io import (dump_model_json, element_csv, load_model_json, nodal_csv,
                      reactions_csv, to_vtk)
from femix.solvers.linear_static import SingularSystemError
from femix.solvers.plane_static import solve_plane_static
from femix.units import UnitError, to_si
from femix.validation.checks import ModelValidationError
from femix.validation.plane_checks import validate_plane_model

API_VERSION = "1.0"
MAX_ELEMENTS = 20_000      # protects the server; raise deliberately, not silently
MAX_GRID = 400


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str, details=None):
        super().__init__(message)
        self.status, self.code, self.message, self.details = status, code, message, details

    def to_dict(self) -> dict:
        err = {"code": self.code, "message": self.message}
        if self.details is not None:
            err["details"] = self.details
        return {"error": err}


def _solver_info() -> dict:
    return {"name": "femix-core", "version": femix.__version__}


def health() -> dict:
    return {"status": "ok", "api_version": API_VERSION, "solver": _solver_info(),
            "limits": {"max_elements": MAX_ELEMENTS}}


# ---------------------------------------------------------------- helpers
def _number(params: dict, key: str, default) -> float:
    v = params.get(key, default)
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v):
        raise ApiError(422, "bad_parameter", f"'{key}' must be a finite number.")
    return float(v)


def _int(params: dict, key: str, default: int) -> int:
    v = params.get(key, default)
    if isinstance(v, bool) or not isinstance(v, int):
        if isinstance(v, float) and v.is_integer():
            return int(v)
        raise ApiError(422, "bad_parameter", f"'{key}' must be an integer.")
    return v


def _qty(params: dict, key: str, kind: str, default: tuple) -> tuple:
    """Quantity {'value': x, 'unit': 'mm'} -> (x, 'mm'); unit validated against `kind`."""
    raw = params.get(key, {"value": default[0], "unit": default[1]})
    if not isinstance(raw, dict) or "value" not in raw or "unit" not in raw:
        raise ApiError(422, "bad_parameter", f"'{key}' must be {{\"value\": number, \"unit\": string}}.")
    value, unit = raw["value"], raw["unit"]
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value):
        raise ApiError(422, "bad_parameter", f"'{key}.value' must be a finite number.")
    try:
        to_si(kind, value, unit)
    except UnitError as exc:
        raise ApiError(422, "bad_unit", f"'{key}': {exc}") from None
    return (float(value), unit)


def _stats(model) -> dict:
    return {
        "n_nodes": int(model.n_nodes),
        "n_elements": int(model.n_elements),
        "n_dof": int(model.n_dof),
        "n_supports": len(model.prescribed),
        "n_loads": len(model.loads),
        "condition": model.condition,
        "bbox_m": [model.nodes.min(axis=0).tolist(), model.nodes.max(axis=0).tolist()],
    }


def _load(doc) -> object:
    if not isinstance(doc, dict):
        raise ApiError(400, "bad_request",
                       "Request body must be a JSON object (a femix.plane_model document).")
    try:
        model = load_model_json(json.dumps(doc))
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    if model.n_elements > MAX_ELEMENTS:
        raise ApiError(413, "model_too_large",
                       f"Model has {model.n_elements} elements; the limit is {MAX_ELEMENTS}.")
    return model


def _solve(model):
    t0 = time.perf_counter()
    try:
        result = solve_plane_static(model)
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    except SingularSystemError as exc:
        raise ApiError(422, "singular_system", str(exc)) from None
    return result, time.perf_counter() - t0


# ---------------------------------------------------------------- endpoints
def make_cantilever(params: dict | None) -> dict:
    """Build the 2D cantilever example. Quantities carry units; defaults match docs/validation."""
    params = params or {}
    if not isinstance(params, dict):
        raise ApiError(400, "bad_request", "Body must be a JSON object.")
    length = _qty(params, "length", "length", (10.0, "m"))
    height = _qty(params, "height", "length", (1.0, "m"))
    thickness = _qty(params, "thickness", "length", (0.1, "m"))
    E = _qty(params, "E", "stress", (200.0, "GPa"))
    tip = _qty(params, "tip_force", "force", (-1000.0, "N"))
    nu = _number(params, "nu", 0.3)
    nx, ny = _int(params, "nx", 80), _int(params, "ny", 8)
    condition = params.get("condition", "plane_stress")
    if condition not in PLANE_CONDITIONS:
        raise ApiError(422, "bad_parameter", f"'condition' must be one of {list(PLANE_CONDITIONS)}.")
    for name, q in (("length", length), ("height", height), ("thickness", thickness), ("E", E)):
        if q[0] <= 0:
            raise ApiError(422, "bad_parameter", f"'{name}' must be > 0.")
    if not (1 <= nx <= MAX_GRID and 1 <= ny <= MAX_GRID):
        raise ApiError(422, "bad_parameter", f"'nx' and 'ny' must be between 1 and {MAX_GRID}.")
    if 2 * nx * ny > MAX_ELEMENTS:
        raise ApiError(413, "model_too_large",
                       f"{2 * nx * ny} elements requested; the limit is {MAX_ELEMENTS}.")
    try:
        model = cantilever_plate(length, height, thickness, E, nu, nx, ny, tip, condition)
        validate_plane_model(model)
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    return {"model": json.loads(dump_model_json(model)), "stats": _stats(model)}


def validate_model(doc) -> dict:
    """Never raises for an invalid model: reports it (HTTP 200, valid=false)."""
    try:
        model = _load(doc)
    except ApiError as exc:
        if exc.code == "invalid_model":
            return {"valid": False, "errors": [exc.message], "stats": None}
        raise
    try:
        validate_plane_model(model)
    except ModelValidationError as exc:
        return {"valid": False, "errors": [str(exc)], "stats": _stats(model)}
    return {"valid": True, "errors": [], "stats": _stats(model)}


def solve_plane(doc) -> dict:
    model = _load(doc)
    result, dt = _solve(model)
    return {
        "api_version": API_VERSION,
        "solver": _solver_info(),
        "timing": {"solve_s": dt},
        "result": result.to_dict(),
        "stats": _stats(model),
    }


_EXPORTS = {
    "nodal_csv": (nodal_csv, "text/csv", "femix_nodal.csv"),
    "elements_csv": (element_csv, "text/csv", "femix_elements.csv"),
    "reactions_csv": (lambda m, r: reactions_csv(r), "text/csv", "femix_reactions.csv"),
    "vtk": (to_vtk, "text/plain", "femix_result.vtk"),
}


def export_file(doc, fmt: str) -> tuple:
    """Solve and render one export. Returns (filename, media_type, text)."""
    if fmt not in _EXPORTS:
        raise ApiError(404, "unknown_format",
                       f"Unknown export format {fmt!r}. Supported: {sorted(_EXPORTS)}.")
    model = _load(doc)
    result, _ = _solve(model)
    render, media, name = _EXPORTS[fmt]
    return name, media, render(model, result)
__FEMIX_EOF__
write_file 'services/api/package.json' <<'__FEMIX_EOF__'
{
  "name": "@femix/api",
  "version": "0.1.0",
  "private": true,
  "description": "Python API. This package.json only lets Turborepo run it.",
  "scripts": {
    "dev": "python dev.py",
    "test": "python -m unittest discover -s tests"
  }
}
__FEMIX_EOF__
write_file 'services/api/pyproject.toml' <<'__FEMIX_EOF__'
[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[project]
name = "femix-api"
version = "0.1.0"
description = "FEMIX HTTP API: thin wrapper around femix-core"
requires-python = ">=3.10"
# femix-core is a local package: install it first (pip install -e ../../packages/femix-core),
# or just run from the monorepo: femix_api falls back to the sibling copy automatically.
dependencies = ["fastapi>=0.115", "uvicorn>=0.30"]

[tool.setuptools.packages.find]
include = ["femix_api*"]
__FEMIX_EOF__
write_file 'services/api/tests/test_service.py' <<'__FEMIX_EOF__'
"""Tests for the framework-free API layer (the FastAPI wiring is a thin mapping)."""
import json
import unittest

import numpy as np

import femix_api  # noqa: F401  (bootstraps the femix import path)
from femix_api import service
from femix_api.service import ApiError

NU = 0.3


def q(v, u):
    return {"value": v, "unit": u}


class TestHealth(unittest.TestCase):
    def test_health(self):
        h = service.health()
        self.assertEqual(h["status"], "ok")
        self.assertEqual(h["solver"]["name"], "femix-core")
        self.assertEqual(h["limits"]["max_elements"], service.MAX_ELEMENTS)


class TestCantilever(unittest.TestCase):
    def test_defaults_build_a_valid_model(self):
        r = service.make_cantilever(None)
        self.assertEqual(r["stats"]["n_elements"], 2 * 80 * 8)
        self.assertEqual(r["model"]["schema"], "femix.plane_model")
        self.assertTrue(service.validate_model(r["model"])["valid"])
        json.dumps(r)

    def test_units_are_converted_not_assumed(self):
        a = service.make_cantilever({"nx": 4, "ny": 2, "length": q(10, "m"),
                                     "height": q(1, "m"), "thickness": q(0.1, "m")})
        b = service.make_cantilever({"nx": 4, "ny": 2, "length": q(10000, "mm"),
                                     "height": q(1000, "mm"), "thickness": q(100, "mm"),
                                     "E": q(200000, "MPa"), "tip_force": q(-1, "kN")})
        np.testing.assert_allclose(a["model"]["nodes"], b["model"]["nodes"])
        np.testing.assert_allclose(a["model"]["material"]["E"], b["model"]["material"]["E"])
        self.assertEqual(a["model"]["loads"], b["model"]["loads"])

    def test_rejects_bad_parameters(self):
        bad = [{"length": q(10, "furlong")}, {"length": q(-1, "m")}, {"length": 5},
               {"nu": 0.5}, {"nu": "x"}, {"nx": 0}, {"nx": 1.5}, {"nx": True},
               {"condition": "axisymmetric"}, {"E": q(float("nan"), "GPa")}]
        for params in bad:
            with self.assertRaises(ApiError, msg=str(params)) as cm:
                service.make_cantilever(params)
            self.assertIn(cm.exception.status, (413, 422), msg=str(params))

    def test_size_limit(self):
        with self.assertRaises(ApiError) as cm:
            service.make_cantilever({"nx": 200, "ny": 200})       # 80,000 elements
        self.assertEqual((cm.exception.status, cm.exception.code), (413, "model_too_large"))

    def test_body_must_be_object(self):
        with self.assertRaises(ApiError) as cm:
            service.make_cantilever([1, 2])
        self.assertEqual(cm.exception.status, 400)


class TestSolve(unittest.TestCase):
    def test_matches_direct_solver_and_beam_theory_trend(self):
        built = service.make_cantilever({"nx": 40, "ny": 4})
        r = service.solve_plane(built["model"])
        res = r["result"]
        self.assertEqual(r["api_version"], "1.0")
        self.assertEqual(res["status"], "completed")
        self.assertEqual(res["condition"], "plane_stress")
        # tip deflection / Euler-Bernoulli = 0.827 for 40x4 (docs/validation)
        nodes = np.array(built["model"]["nodes"])
        disp = np.array(res["fields"]["displacement"]["values"])
        tip = disp[nodes[:, 0] > 10 - 1e-9, 1].mean()
        eb = -1000.0 * 10**3 / (3 * 200e9 * (0.1 * 1**3 / 12))
        self.assertAlmostEqual(tip / eb, 0.8268, places=3)
        self.assertLess(res["diagnostics"]["equilibrium"]["moment_relative"], 1e-9)
        self.assertGreater(r["timing"]["solve_s"], 0)
        json.dumps(r)

    def test_reactions_listed(self):
        built = service.make_cantilever({"nx": 4, "ny": 2})
        rx = service.solve_plane(built["model"])["result"]["reactions"]
        self.assertEqual(len(rx), 2 * 3)                      # clamped left edge: 3 nodes x 2
        self.assertAlmostEqual(sum(e["value"] for e in rx if e["component"] == "y"), 1000.0,
                               places=6)

    def test_invalid_models_become_422(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["supports"] = []
        with self.assertRaises(ApiError) as cm:
            service.solve_plane(doc)
        self.assertEqual((cm.exception.status, cm.exception.code), (422, "invalid_model"))
        with self.assertRaises(ApiError) as cm:
            service.solve_plane([1])
        self.assertEqual(cm.exception.status, 400)
        with self.assertRaises(ApiError) as cm:
            service.solve_plane({"schema": "nope"})
        self.assertEqual(cm.exception.code, "invalid_model")


class TestValidate(unittest.TestCase):
    def test_valid(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        v = service.validate_model(doc)
        self.assertTrue(v["valid"])
        self.assertEqual(v["stats"]["n_elements"], 4)

    def test_invalid_is_reported_not_raised(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["elements"][0] = list(reversed(doc["elements"][0]))   # clockwise
        v = service.validate_model(doc)
        self.assertFalse(v["valid"])
        self.assertIn("clockwise", v["errors"][0])
        self.assertIsNotNone(v["stats"])

    def test_wrong_units_file_reported(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["units"] = {"length": "mm", "force": "N", "stress": "Pa"}
        v = service.validate_model(doc)
        self.assertFalse(v["valid"])
        self.assertIn("units", v["errors"][0])
        self.assertIsNone(v["stats"])

    def test_non_object_is_400(self):
        with self.assertRaises(ApiError) as cm:
            service.validate_model("text")
        self.assertEqual(cm.exception.status, 400)


class TestExport(unittest.TestCase):
    def setUp(self):
        self.doc = service.make_cantilever({"nx": 4, "ny": 2})["model"]

    def test_all_formats(self):
        for fmt, header in (("nodal_csv", "node,x_m,y_m,ux_m,uy_m"),
                            ("elements_csv", "element,n1,n2,n3"),
                            ("reactions_csv", "node,component,reaction_N"),
                            ("vtk", "# vtk DataFile Version 3.0")):
            name, media, text = service.export_file(self.doc, fmt)
            self.assertTrue(text.startswith(header), msg=fmt)
            self.assertTrue(name.startswith("femix_"))
            self.assertNotIn("np.float64", text)

    def test_unknown_format(self):
        with self.assertRaises(ApiError) as cm:
            service.export_file(self.doc, "pdf")
        self.assertEqual((cm.exception.status, cm.exception.code), (404, "unknown_format"))


if __name__ == "__main__":
    unittest.main()
__FEMIX_EOF__

rm -rf apps/web/.next
echo "  -  apps/web/.next cleared"

echo
if command -v python >/dev/null 2>&1; then
  echo "Solver tests:"; (cd packages/femix-core && python -m unittest discover -s tests 2>&1 | tail -3)
  echo "API tests:";    (cd services/api && python -m unittest discover -s tests 2>&1 | tail -3)
else
  echo "python not found on PATH: skipped tests"
fi

echo
echo "Next steps (once):"
echo "  1) pip install fastapi uvicorn      (API dependencies)"
echo "  2) pnpm install                     (workspace now includes services/*)"
echo "Then, every time:"
echo "  pnpm dev     -> web http://localhost:3000, API http://127.0.0.1:8000/docs"
echo "Try it: Run Analysis -> Generate model -> Run Analysis -> Results."
