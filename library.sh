#!/usr/bin/env bash
# FEMIX library.sh: a Library + Workspace on the main screen.
#  - Workspace home: current model card (live contour once solved) + the Library
#  - Library tabs: Templates, Materials, Elements, Loads & Supports, with search
#    (word-prefix matching). Every entry is labelled Live / Engine only / Planned.
#  - Materials fill the model form (E, nu) and the choice is remembered
#  - New live template: "Plate in tension" (API: POST /v1/examples/tension-plate),
#    a built-in correctness check: every element carries stress = applied traction
#  - Fixes found while testing in a real browser: uniform fields are drawn as one
#    colour (round-off noise no longer becomes a rainbow), round-off reactions show
#    as 0, status badges no longer wrap
# Run from the project root:  bash library.sh
set -euo pipefail
cd "$(dirname "$0")"

BACKUP=".femix-backup/library-$(date +%Y%m%d-%H%M%S)"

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

echo "Applying library.sh..."
write_file 'README.md' <<'__FEMIX_EOF__'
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
__FEMIX_EOF__
write_file 'apps/web/app/examples/page.tsx' <<'__FEMIX_EOF__'
import { redirect } from "next/navigation";

// Examples now live in the Library on the Workspace screen.
export default function ExamplesPage() {
  redirect("/#library");
}
__FEMIX_EOF__
write_file 'apps/web/app/page.tsx' <<'__FEMIX_EOF__'
import { SUPPORTED_ASSUMPTIONS } from "@femix/shared-types";
import { Library } from "@/components/library/Library";
import { CurrentModelCard } from "@/components/workspace/CurrentModelCard";

const ELEMENT_LABEL = { bar_1d: "1D axial bar", cst_triangle: "2D CST triangle" } as const;

export default function Home() {
  const a = SUPPORTED_ASSUMPTIONS;
  const rows: [string, string][] = [
    ["Analysis", a.analysisType.replaceAll("_", " ")],
    ["Material", a.material.replaceAll("_", " ")],
    ["Deformation", a.deformation.replaceAll("_", " ")],
    ["Elements", a.elements.map((e) => ELEMENT_LABEL[e]).join(", ")],
    ["2D formulations", a.planeConditions.map((c) => c.replaceAll("_", " ")).join(", ")],
    ["Internal units", `${a.internalUnits.length}, ${a.internalUnits.force}, ${a.internalUnits.stress}`],
  ];
  return (
    <div className="mx-auto max-w-6xl px-8 py-8">
      <header className="border-b border-slate-200 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight">Workspace</h1>
        <p className="mt-1 text-sm text-slate-500">
          Finite element modeling for linear static structural analysis.
        </p>
      </header>

      <div className="mt-6 grid gap-5 lg:grid-cols-[1fr_18rem]">
        <CurrentModelCard />
        <aside className="self-start rounded-xl border border-slate-200 p-5 text-sm">
          <h2 className="font-semibold">Supported assumptions</h2>
          <dl className="mt-3 space-y-3 text-slate-600">
            {rows.map(([k, v]) => (
              <div key={k}>
                <dt className="text-xs uppercase text-slate-400">{k}</dt>
                <dd>{v}</dd>
              </div>
            ))}
          </dl>
        </aside>
      </div>

      <div className="mt-10">
        <Library />
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/AnalysisProvider.tsx' <<'__FEMIX_EOF__'
"use client";

import { createContext, useCallback, useContext, useMemo, useState } from "react";
import type { ModelStats, PlaneModelDoc, SolveResponse, TemplateId } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";

export type ModelSource = "example" | "import";

/** What the user last picked in the library / model form. Persists while the app is open. */
export interface Prefs {
  template?: TemplateId;
  materialId?: string;
}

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
  prefs: Prefs;
  /** Merge into the remembered selection (never clears the other field). */
  setPrefs: (p: Prefs) => void;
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
  const [prefs, setPrefsState] = useState<Prefs>({});
  const setPrefs = useCallback((p: Prefs) => setPrefsState((cur) => ({ ...cur, ...p })), []);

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

  const value = useMemo<AnalysisApi>(
    () => ({ ...state, prefs, setPrefs, setModel, solve }),
    [state, prefs, setPrefs, setModel, solve],
  );
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useAnalysis(): AnalysisApi {
  const v = useContext(Ctx);
  if (!v) throw new Error("useAnalysis must be used inside <AnalysisProvider>");
  return v;
}
__FEMIX_EOF__
write_file 'apps/web/components/analysis/GenerateForm.tsx' <<'__FEMIX_EOF__'
"use client";

import { useState } from "react";
import type { FormEvent } from "react";
import type { CantileverParams, PlaneCondition, TemplateId, TensionPlateParams } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { MATERIALS, materialById, templateById } from "@/lib/library";
import { useAnalysis } from "./AnalysisProvider";
import type { Prefs } from "./AnalysisProvider";

const input =
  "mt-1 w-full rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500";
const select = "mt-1 w-full rounded-lg border border-slate-300 bg-white px-2 py-1.5 text-sm";

interface FormState {
  template: TemplateId;
  materialId: string; // library id, or "custom"
  length: string;
  height: string;
  thickness: string;
  lengthUnit: string;
  E: string;
  stressUnit: string;
  nu: string;
  force: string;
  forceUnit: string;
  traction: string;
  tractionUnit: string;
  nx: string;
  ny: string;
  condition: PlaneCondition;
}

type Geometry = Pick<FormState, "length" | "height" | "thickness" | "lengthUnit" | "nx" | "ny">;

const GEOMETRY: Record<TemplateId, Geometry> = {
  cantilever: { length: "10", height: "1", thickness: "0.1", lengthUnit: "m", nx: "80", ny: "8" },
  "tension-plate": { length: "2", height: "1", thickness: "0.01", lengthUnit: "m", nx: "20", ny: "10" },
};

const TEMPLATE_LABEL: Record<TemplateId, string> = {
  cantilever: "Cantilever plate",
  "tension-plate": "Plate in tension",
};

const STEEL = materialById("structural-steel");

const INITIAL: FormState = {
  template: "cantilever",
  materialId: "structural-steel",
  ...GEOMETRY.cantilever,
  E: String(STEEL?.E_GPa ?? 200),
  stressUnit: "GPa",
  nu: String(STEEL?.nu ?? 0.3),
  force: "-1000",
  forceUnit: "N",
  traction: "100",
  tractionUnit: "MPa",
  condition: "plane_stress",
};

/** Start from what the user last picked (library or this form), falling back to defaults. */
function initialFrom(prefs: Prefs): FormState {
  let s = INITIAL;
  if (prefs.template) s = { ...s, template: prefs.template, ...GEOMETRY[prefs.template] };
  const m = prefs.materialId ? materialById(prefs.materialId) : undefined;
  if (m) s = { ...s, materialId: m.id, E: String(m.E_GPa), nu: String(m.nu), stressUnit: "GPa" };
  return s;
}

function toNumber(s: string): number {
  return Number(s.trim().replace(",", "."));
}

export function GenerateForm() {
  const { setModel, prefs, setPrefs } = useAnalysis();
  const [f, setF] = useState<FormState>(() => initialFrom(prefs));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = <K extends keyof FormState>(k: K, v: FormState[K]) => setF((s) => ({ ...s, [k]: v }));

  function chooseTemplate(t: TemplateId) {
    setF((s) => ({ ...s, template: t, ...GEOMETRY[t] }));
    setPrefs({ template: t });
    setError(null);
  }

  function chooseMaterial(id: string) {
    const m = materialById(id);
    if (!m) {
      set("materialId", "custom");
      return;
    }
    setF((s) => ({ ...s, materialId: m.id, E: String(m.E_GPa), nu: String(m.nu), stressUnit: "GPa" }));
    setPrefs({ materialId: m.id });
  }

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    const loadValue = f.template === "cantilever" ? f.force : f.traction;
    const nums = [f.length, f.height, f.thickness, f.E, f.nu, loadValue, f.nx, f.ny].map(toNumber);
    if (nums.some((n) => !Number.isFinite(n))) {
      setError("Every field must be a number.");
      return;
    }
    const [length, height, thickness, E, nu, load, nx, ny] = nums as [
      number, number, number, number, number, number, number, number,
    ];
    if (!Number.isInteger(nx) || !Number.isInteger(ny)) {
      setError("Mesh divisions must be whole numbers.");
      return;
    }
    const common = {
      length: { value: length, unit: f.lengthUnit },
      height: { value: height, unit: f.lengthUnit },
      thickness: { value: thickness, unit: f.lengthUnit },
      E: { value: E, unit: f.stressUnit },
      nu,
      nx,
      ny,
      condition: f.condition,
    };
    setBusy(true);
    setError(null);
    try {
      const r =
        f.template === "cantilever"
          ? await api.createCantilever({ ...common, tip_force: { value: load, unit: f.forceUnit } } satisfies CantileverParams)
          : await api.createTensionPlate({ ...common, traction: { value: load, unit: f.tractionUnit } } satisfies TensionPlateParams);
      const mat = materialById(f.materialId)?.name ?? "custom material";
      setModel(r.model, r.stats, "example", `${TEMPLATE_LABEL[f.template]} \u00b7 ${mat}`);
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not generate the model.");
    } finally {
      setBusy(false);
    }
  }

  const tpl = templateById(f.template);
  const isCantilever = f.template === "cantilever";

  return (
    <form onSubmit={onSubmit} className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Model from template</h2>
      <div className="mt-3 inline-flex rounded-lg border border-slate-300 p-0.5" role="group" aria-label="Template">
        {(Object.keys(TEMPLATE_LABEL) as TemplateId[]).map((t) => (
          <button
            key={t}
            type="button"
            onClick={() => chooseTemplate(t)}
            aria-pressed={f.template === t}
            className={`rounded-md px-3 py-1.5 text-sm transition-colors ${
              f.template === t ? "bg-slate-900 text-white" : "text-slate-700 hover:bg-slate-100"
            }`}
          >
            {TEMPLATE_LABEL[t]}
          </button>
        ))}
      </div>
      {tpl && <p className="mt-2 text-xs text-slate-500">{tpl.summary} {tpl.expect}</p>}

      <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
        <label className="col-span-2 text-xs text-slate-500">Material preset
          <select className={select} value={f.materialId} onChange={(e) => chooseMaterial(e.target.value)} aria-label="Material preset">
            {MATERIALS.map((m) => (
              <option key={m.id} value={m.id}>{m.name}</option>
            ))}
            <option value="custom">Custom</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Young&apos;s modulus E
          <input className={input} value={f.E} aria-label="Young's modulus" onChange={(e) => setF((s) => ({ ...s, E: e.target.value, materialId: "custom" }))} />
        </label>
        <label className="text-xs text-slate-500">Stress unit
          <select className={select} value={f.stressUnit} onChange={(e) => set("stressUnit", e.target.value)}>
            <option value="GPa">GPa</option>
            <option value="MPa">MPa</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Poisson&apos;s ratio {"\u03bd"}
          <input className={input} value={f.nu} aria-label="Poisson's ratio" onChange={(e) => setF((s) => ({ ...s, nu: e.target.value, materialId: "custom" }))} />
        </label>
        <label className="text-xs text-slate-500">Formulation
          <select className={select} value={f.condition} onChange={(e) => set("condition", e.target.value as PlaneCondition)}>
            <option value="plane_stress">Plane stress</option>
            <option value="plane_strain">Plane strain</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Length
          <input className={input} value={f.length} aria-label="Length" onChange={(e) => set("length", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Height
          <input className={input} value={f.height} aria-label="Height" onChange={(e) => set("height", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Thickness
          <input className={input} value={f.thickness} aria-label="Thickness" onChange={(e) => set("thickness", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Length unit
          <select className={select} value={f.lengthUnit} onChange={(e) => set("lengthUnit", e.target.value)}>
            <option value="m">m</option>
            <option value="mm">mm</option>
          </select>
        </label>
        {isCantilever ? (
          <>
            <label className="text-xs text-slate-500">Tip force (+y up)
              <input className={input} value={f.force} aria-label="Tip force" onChange={(e) => set("force", e.target.value)} />
            </label>
            <label className="text-xs text-slate-500">Force unit
              <select className={select} value={f.forceUnit} onChange={(e) => set("forceUnit", e.target.value)}>
                <option value="N">N</option>
                <option value="kN">kN</option>
              </select>
            </label>
          </>
        ) : (
          <>
            <label className="text-xs text-slate-500">Edge traction (+x pulls)
              <input className={input} value={f.traction} aria-label="Edge traction" onChange={(e) => set("traction", e.target.value)} />
            </label>
            <label className="text-xs text-slate-500">Traction unit
              <select className={select} value={f.tractionUnit} onChange={(e) => set("tractionUnit", e.target.value)}>
                <option value="MPa">MPa</option>
                <option value="kPa">kPa</option>
                <option value="GPa">GPa</option>
              </select>
            </label>
          </>
        )}
        <label className="text-xs text-slate-500">Divisions along length
          <input className={input} value={f.nx} aria-label="Divisions along length" onChange={(e) => set("nx", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Divisions through height
          <input className={input} value={f.ny} aria-label="Divisions through height" onChange={(e) => set("ny", e.target.value)} />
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
write_file 'apps/web/components/analysis/MeshViewport.tsx' <<'__FEMIX_EOF__'
import { colorAt, gradientCss, isUniform, normalize, range } from "@/lib/colormap";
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
  const uniform = values ? isUniform(lo, hi) : false;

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
            <span className="text-slate-500">{uniform ? `${label} \u00b7 uniform` : label}</span>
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
write_file 'apps/web/components/analysis/ReactionsTable.tsx' <<'__FEMIX_EOF__'
import type { PlaneSolverResult } from "@femix/shared-types";
import { fmtForce } from "@/lib/format";

const MAX_ROWS = 40;

export function ReactionsTable({ result }: { result: PlaneSolverResult }) {
  const rows = [...result.reactions].sort((a, b) => a.node - b.node || a.component.localeCompare(b.component));
  const sum = (c: "x" | "y") => rows.filter((r) => r.component === c).reduce((s, r) => s + r.value, 0);
  // display only: values below 1e-9 of the largest reaction are round-off, shown as zero (exports stay raw)
  const scale = rows.reduce((m, r) => Math.max(m, Math.abs(r.value)), 0);
  const show = (v: number) => (Math.abs(v) < 1e-9 * scale ? "0 N" : fmtForce(v));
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
                <td className="text-right tabular-nums">{show(r.value)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {rows.length > MAX_ROWS && (
          <p className="mt-2 text-xs text-slate-400">Showing {MAX_ROWS} of {rows.length}. Export for all.</p>
        )}
      </div>
      <p className="mt-3 border-t border-slate-200 pt-2 text-sm">
        {"\u03a3"}Rx = <b>{show(sum("x"))}</b> &nbsp; {"\u03a3"}Ry = <b>{show(sum("y"))}</b>
      </p>
    </section>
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
    <span className={`inline-flex shrink-0 items-center whitespace-nowrap rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset ${style}`}>
      {STATUS_LABEL[status]}
    </span>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/library/Cards.tsx' <<'__FEMIX_EOF__'
"use client";

import Link from "next/link";
import type { ElementEntry, LoadEntry, MaterialEntry, TemplateEntry } from "@/lib/library";
import { StatusBadge } from "@/components/layout/StatusBadge";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";

const card =
  "flex flex-col rounded-xl border border-slate-200 p-4 transition-all duration-200 hover:-translate-y-0.5 hover:border-slate-300 hover:shadow-sm motion-reduce:transition-none motion-reduce:hover:translate-y-0";

const chip = "rounded-md bg-slate-100 px-2 py-0.5 text-xs text-slate-600";

function Bullets({ items, tone }: { items: string[]; tone: "good" | "limit" }) {
  if (items.length === 0) return null;
  return (
    <ul className="mt-2 space-y-1 text-xs text-slate-600">
      {items.map((t) => (
        <li key={t} className="flex gap-2">
          <span className={`mt-1.5 h-1 w-1 shrink-0 rounded-full ${tone === "good" ? "bg-emerald-500" : "bg-amber-500"}`} />
          <span>{t}</span>
        </li>
      ))}
    </ul>
  );
}

export function TemplateCard({ t }: { t: TemplateEntry }) {
  const { setPrefs } = useAnalysis();
  const templateId = t.templateId;
  return (
    <article className={card} aria-label={t.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{t.name}</h3>
        <StatusBadge status={t.status} />
      </div>
      <p className="mt-2 text-sm text-slate-600">{t.summary}</p>
      <div className="mt-2 flex flex-wrap gap-1.5">
        {t.tags.map((g) => (
          <span key={g} className={chip}>{g}</span>
        ))}
      </div>
      <p className="mt-3 text-xs text-slate-500"><b className="font-semibold text-slate-600">Expect:</b> {t.expect}</p>
      <div className="mt-auto pt-4">
        {templateId ? (
          <Link
            href="/run"
            onClick={() => setPrefs({ template: templateId })}
            className="inline-block rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition-colors hover:bg-slate-700"
          >
            Open in Run
          </Link>
        ) : (
          <span className="inline-block cursor-not-allowed rounded-lg border border-slate-200 px-3 py-1.5 text-sm text-slate-400" aria-disabled="true">
            Not available in the web yet
          </span>
        )}
      </div>
    </article>
  );
}

export function MaterialCard({ m }: { m: MaterialEntry }) {
  const { setPrefs } = useAnalysis();
  const rows: [string, string][] = [
    ["E", `${m.E_GPa} GPa`],
    ["\u03bd", String(m.nu)],
    ["\u03c1", `${m.density} kg/m\u00b3`],
    ["\u03c3y", m.yield_MPa === null ? "n/a" : `${m.yield_MPa} MPa`],
  ];
  return (
    <article className={card} aria-label={m.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{m.name}</h3>
        <span className={chip}>{m.category}</span>
      </div>
      <dl className="mt-3 grid grid-cols-2 gap-x-4 gap-y-1 text-sm">
        {rows.map(([k, v]) => (
          <div key={k} className="flex justify-between gap-2">
            <dt className="text-slate-400">{k}</dt>
            <dd className="tabular-nums text-slate-700">{v}</dd>
          </div>
        ))}
      </dl>
      <p className="mt-3 text-xs text-slate-500">{m.note}</p>
      <div className="mt-auto pt-4">
        <Link
          href="/run"
          onClick={() => setPrefs({ materialId: m.id })}
          className="inline-block rounded-lg border border-slate-300 px-3 py-1.5 text-sm font-medium transition-colors hover:bg-slate-50"
        >
          Use in model
        </Link>
      </div>
    </article>
  );
}

export function ElementCard({ e }: { e: ElementEntry }) {
  return (
    <article className={card} aria-label={e.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{e.name}</h3>
        <StatusBadge status={e.status} />
      </div>
      <div className="mt-2 flex flex-wrap gap-1.5">
        <span className={chip}>{e.dimension}</span>
        <span className={chip}>{e.nodes} nodes</span>
        <span className={chip}>{e.dofs}</span>
      </div>
      <p className="mt-3 text-sm text-slate-600">{e.summary}</p>
      <Bullets items={e.strengths} tone="good" />
      <Bullets items={e.limits} tone="limit" />
    </article>
  );
}

export function LoadCard({ l }: { l: LoadEntry }) {
  return (
    <article className={card} aria-label={l.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{l.name}</h3>
        <StatusBadge status={l.status} />
      </div>
      <div className="mt-2">
        <span className={chip}>{l.kind}</span>
      </div>
      <p className="mt-3 text-sm text-slate-600">{l.description}</p>
    </article>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/library/Library.tsx' <<'__FEMIX_EOF__'
"use client";

import { useState } from "react";
import {
  ELEMENTS, LOADS, MATERIALS, MATERIALS_DISCLAIMER, TEMPLATES, matches,
} from "@/lib/library";
import { ElementCard, LoadCard, MaterialCard, TemplateCard } from "./Cards";

type Tab = "templates" | "materials" | "elements" | "loads";

const TABS: { id: Tab; label: string }[] = [
  { id: "templates", label: "Templates" },
  { id: "materials", label: "Materials" },
  { id: "elements", label: "Elements" },
  { id: "loads", label: "Loads & Supports" },
];

export function Library() {
  const [tab, setTab] = useState<Tab>("templates");
  const [q, setQ] = useState("");

  const templates = TEMPLATES.filter((t) => matches(q, [t.name, t.id, t.summary, ...t.tags]));
  const materials = MATERIALS.filter((m) => matches(q, [m.name, m.id, m.category, m.note]));
  const elements = ELEMENTS.filter((e) => matches(q, [e.name, e.id, e.dimension, e.summary]));
  const loads = LOADS.filter((l) => matches(q, [l.name, l.id, l.kind, l.description]));
  const count: Record<Tab, number> = {
    templates: templates.length, materials: materials.length, elements: elements.length, loads: loads.length,
  };

  const empty = (
    <p className="col-span-full rounded-xl border border-dashed border-slate-300 p-8 text-center text-sm text-slate-500">
      Nothing matches &ldquo;{q}&rdquo;.
    </p>
  );

  return (
    <section id="library" className="scroll-mt-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h2 className="text-lg font-semibold tracking-tight">Library</h2>
          <p className="text-sm text-slate-500">Templates, materials, elements, loads and supports.</p>
        </div>
        <input
          type="search"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          placeholder="Search the library"
          aria-label="Search the library"
          className="w-64 rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500"
        />
      </div>

      <div role="tablist" aria-label="Library sections" className="mt-4 flex gap-1 border-b border-slate-200">
        {TABS.map((t) => (
          <button
            key={t.id}
            role="tab"
            aria-selected={tab === t.id}
            onClick={() => setTab(t.id)}
            className={`-mb-px border-b-2 px-3 py-2 text-sm transition-colors ${
              tab === t.id
                ? "border-slate-900 font-semibold text-slate-900"
                : "border-transparent text-slate-500 hover:text-slate-800"
            }`}
          >
            {t.label} <span className="ml-1 text-xs text-slate-400">{count[t.id]}</span>
          </button>
        ))}
      </div>

      {tab === "materials" && <p className="mt-3 text-xs text-slate-500">{MATERIALS_DISCLAIMER}</p>}

      <div role="tabpanel" className="mt-4 grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {tab === "templates" && (templates.length ? templates.map((t) => <TemplateCard key={t.id} t={t} />) : empty)}
        {tab === "materials" && (materials.length ? materials.map((m) => <MaterialCard key={m.id} m={m} />) : empty)}
        {tab === "elements" && (elements.length ? elements.map((e) => <ElementCard key={e.id} e={e} />) : empty)}
        {tab === "loads" && (loads.length ? loads.map((l) => <LoadCard key={l.id} l={l} />) : empty)}
      </div>
    </section>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/workspace/CurrentModelCard.tsx' <<'__FEMIX_EOF__'
"use client";

import Link from "next/link";
import { MeshViewport } from "@/components/analysis/MeshViewport";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";
import { fmtLength, fmtSeconds, fmtStress } from "@/lib/format";
import { elementField, maxDisplacement } from "@/lib/results";

const primary = "rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition-colors hover:bg-slate-700";
const secondary = "rounded-lg border border-slate-300 px-3 py-1.5 text-sm font-medium transition-colors hover:bg-slate-50";

export function CurrentModelCard() {
  const { model, stats, label, run } = useAnalysis();

  if (!model || !stats) {
    return (
      <section className="flex min-h-56 flex-col justify-center rounded-xl border border-dashed border-slate-300 p-6">
        <h2 className="text-sm font-semibold">No model loaded</h2>
        <p className="mt-1 max-w-md text-sm text-slate-500">
          Start from a template in the library below, or import a FEMIX model file. Your current model and its
          latest run will appear here.
        </p>
        <div className="mt-4 flex gap-3">
          <a href="#library" className={primary}>Browse templates</a>
          <Link href="/import" className={secondary}>Import a model</Link>
        </div>
      </section>
    );
  }

  const vm = run ? elementField(run.result, "von_mises") : null;
  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h2 className="text-sm font-semibold">{label ?? "Current model"}</h2>
          <p className="mt-0.5 text-xs text-slate-500">
            {stats.n_nodes} nodes · {stats.n_elements} triangles · {stats.condition.replace("_", " ")}
          </p>
        </div>
        <span
          className={`rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset ${
            run ? "bg-emerald-50 text-emerald-700 ring-emerald-200" : "bg-slate-100 text-slate-600 ring-slate-200"
          }`}
        >
          {run ? `Solved in ${fmtSeconds(run.timing.solve_s)}` : "Not solved yet"}
        </span>
      </div>
      <div className="mt-3 overflow-hidden rounded-lg border border-slate-200 p-2">
        <MeshViewport nodes={model.nodes} elements={model.elements} values={vm ?? undefined} label="von Mises (Pa)" />
      </div>
      {run && vm && (
        <p className="mt-3 text-sm text-slate-600">
          Max displacement <b>{fmtLength(maxDisplacement(run.result))}</b> · max von Mises{" "}
          <b>{fmtStress(Math.max(...vm))}</b> (raw element value)
        </p>
      )}
      <div className="mt-4 flex flex-wrap gap-3">
        <Link href="/run" className={primary}>{run ? "Edit / re-run" : "Run analysis"}</Link>
        {run && <Link href="/results" className={secondary}>Results</Link>}
        <Link href="/export" className={secondary}>Export</Link>
      </div>
    </section>
  );
}
__FEMIX_EOF__
write_file 'apps/web/lib/api.ts' <<'__FEMIX_EOF__'
import type {
  CantileverParams,
  ModelResponse,
  TensionPlateParams,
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
      json<ModelResponse>("/v1/examples/cantilever", params),
    createTensionPlate: (params: TensionPlateParams) =>
      json<ModelResponse>("/v1/examples/tension-plate", params),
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

/** Spreads below this fraction of the field's magnitude are floating-point noise, not variation. */
export const UNIFORM_TOLERANCE = 1e-6;

export function isUniform(min: number, max: number): boolean {
  const scale = Math.max(Math.abs(min), Math.abs(max));
  return !(max - min > UNIFORM_TOLERANCE * scale);
}

/** Map a value into [0,1]. A (numerically) uniform field maps to the middle of the scale. */
export function normalize(v: number, min: number, max: number): number {
  if (isUniform(min, max)) return 0.5;
  return (v - min) / (max - min);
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
write_file 'apps/web/lib/library.ts' <<'__FEMIX_EOF__'
/**
 * The FEMIX library: what the platform offers. This is reference/catalogue data,
 * never solver output. `status` is an honest statement of what is wired:
 *   live    - works end to end (needs the API running)
 *   engine  - supported by the Python solver, not yet reachable from the web
 *   planned - not implemented
 */
import type { TemplateId } from "@femix/shared-types";
import type { NavStatus } from "./nav";

export type LibraryStatus = NavStatus;

// ------------------------------------------------------------------ materials
export interface MaterialEntry {
  id: string;
  name: string;
  category: "Metal" | "Concrete";
  E_GPa: number;
  nu: number;
  /** kg/m^3 (catalogued for later dynamic/gravity work; unused by the static solver) */
  density: number;
  /** MPa; null when a single yield value is not meaningful */
  yield_MPa: number | null;
  note: string;
}

export const MATERIALS_DISCLAIMER =
  "Typical room-temperature handbook values for orientation only. Check your own material data sheet; " +
  "the solver is linear elastic and does not model yielding.";

export const MATERIALS: MaterialEntry[] = [
  { id: "structural-steel", name: "Structural steel", category: "Metal", E_GPa: 200, nu: 0.3, density: 7850, yield_MPa: 250, note: "Mild structural steel (A36 class). \u03bd = 0.30 is the usual design value." },
  { id: "stainless-304", name: "Stainless steel 304", category: "Metal", E_GPa: 193, nu: 0.29, density: 8000, yield_MPa: 215, note: "Annealed austenitic stainless steel." },
  { id: "aluminium-6061-t6", name: "Aluminium 6061-T6", category: "Metal", E_GPa: 68.9, nu: 0.33, density: 2700, yield_MPa: 276, note: "Common structural aluminium alloy." },
  { id: "titanium-ti6al4v", name: "Titanium Ti-6Al-4V", category: "Metal", E_GPa: 113.8, nu: 0.342, density: 4430, yield_MPa: 880, note: "Annealed grade 5 titanium." },
  { id: "copper", name: "Copper", category: "Metal", E_GPa: 117, nu: 0.34, density: 8960, yield_MPa: null, note: "Yield strength varies widely with temper." },
  { id: "concrete-c30-37", name: "Concrete C30/37", category: "Concrete", E_GPa: 33, nu: 0.2, density: 2400, yield_MPa: null, note: "Compressive strength 30 MPa. Cracking and nonlinearity are not modelled." },
];

export const materialById = (id: string): MaterialEntry | undefined => MATERIALS.find((m) => m.id === id);

// ------------------------------------------------------------------ elements
export interface ElementEntry {
  id: string;
  name: string;
  dimension: "1D" | "2D" | "3D";
  nodes: number;
  dofs: string;
  status: LibraryStatus;
  summary: string;
  strengths: string[];
  limits: string[];
}

export const ELEMENTS: ElementEntry[] = [
  {
    id: "cst", name: "CST triangle", dimension: "2D", nodes: 3, dofs: "2 per node (u, v)", status: "live",
    summary: "Constant-strain triangle for plane stress and plane strain.",
    strengths: ["Exact for uniform stress states (patch tests pass)", "Von Mises, reactions and equilibrium checks"],
    limits: ["Too stiff in bending: needs fine meshes (see docs/validation)", "Stress is constant per element and jumps between elements"],
  },
  {
    id: "bar-1d", name: "Axial bar", dimension: "1D", nodes: 2, dofs: "1 per node (axial u)", status: "engine",
    summary: "Two-node bar that carries axial force only.",
    strengths: ["Exact for uniform bars with nodal loads", "Verified: uniform, stepped, indeterminate, settlement"],
    limits: ["Axial only, no bending", "Solver and tests are ready; the web and API expose 2D models only so far"],
  },
  {
    id: "q4", name: "Q4 quadrilateral", dimension: "2D", nodes: 4, dofs: "2 per node (u, v)", status: "planned",
    summary: "Bilinear quad; behaves better in bending than CST.",
    strengths: [], limits: ["Not implemented"],
  },
  {
    id: "beam-eb", name: "Euler\u2013Bernoulli beam", dimension: "1D", nodes: 2, dofs: "2 per node (v, \u03b8)", status: "planned",
    summary: "Beam element with bending stiffness.",
    strengths: [], limits: ["Not implemented"],
  },
  {
    id: "tet4", name: "Tet4 tetrahedron", dimension: "3D", nodes: 4, dofs: "3 per node (u, v, w)", status: "planned",
    summary: "Linear solid element for 3D bodies.",
    strengths: [], limits: ["Not implemented (3D is a later phase)"],
  },
];

// ------------------------------------------------------------------ loads & supports
export interface LoadEntry {
  id: string;
  name: string;
  kind: "Support" | "Load";
  status: LibraryStatus;
  description: string;
}

export const LOADS: LoadEntry[] = [
  { id: "fixed", name: "Fixed support", kind: "Support", status: "live", description: "Constrains ux and uy. The cantilever template clamps its left edge this way." },
  { id: "nodal-force", name: "Nodal force", kind: "Load", status: "live", description: "Force in x or y at a node. The cantilever tip force is shared over the right-edge nodes." },
  { id: "edge-traction", name: "Edge traction", kind: "Load", status: "live", description: "Uniform traction on an edge, converted to consistent nodal loads (tension-plate template)." },
  { id: "roller", name: "Roller", kind: "Support", status: "engine", description: "Constrains one direction only (prescribed 0 on x or y). Supported in model files; no editor yet." },
  { id: "settlement", name: "Prescribed displacement", kind: "Support", status: "engine", description: "Support settlement or imposed displacement; reactions account for it. Supported in model files." },
  { id: "pressure", name: "Pressure", kind: "Load", status: "planned", description: "Pressure normal to an edge." },
  { id: "gravity", name: "Gravity / body force", kind: "Load", status: "planned", description: "Self-weight using material density." },
  { id: "thermal", name: "Thermal load", kind: "Load", status: "planned", description: "Thermal expansion strains." },
];

// ------------------------------------------------------------------ templates
export interface TemplateEntry {
  id: string;
  /** set only for templates the web can generate */
  templateId?: TemplateId;
  name: string;
  status: LibraryStatus;
  tags: string[];
  summary: string;
  expect: string;
}

export const TEMPLATES: TemplateEntry[] = [
  {
    id: "cantilever", templateId: "cantilever", name: "Cantilever plate", status: "live",
    tags: ["bending", "CST", "benchmark"],
    summary: "Clamped plate with a vertical tip force. Compare the tip deflection with Euler\u2013Bernoulli beam theory.",
    expect: "Converges from below as the mesh is refined; docs/validation lists the measured errors.",
  },
  {
    id: "tension-plate", templateId: "tension-plate", name: "Plate in tension", status: "live",
    tags: ["uniform stress", "patch test", "check"],
    summary: "Uniaxial tension with uniform edge traction. A built-in correctness check.",
    expect: "Every element carries stress equal to the applied traction; von Mises equals it in plane stress.",
  },
  {
    id: "stepped-bar", name: "Stepped bar (1D)", status: "engine",
    tags: ["1D", "axial"],
    summary: "Two bar segments in series with different cross-sections.",
    expect: "Python example only: the web does not expose 1D models yet.",
  },
  {
    id: "plate-hole", name: "Plate with a hole", status: "planned",
    tags: ["stress concentration"],
    summary: "Classic stress-concentration problem.",
    expect: "Needs general mesh generation (e.g. Gmsh), which is not implemented.",
  },
];

export const templateById = (id: TemplateId): TemplateEntry | undefined =>
  TEMPLATES.find((t) => t.templateId === id);

// ------------------------------------------------------------------ search
const words = (text: string): string[] => text.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);

/**
 * Word-prefix search: every word typed must start some word in the entry.
 * "alu" finds Aluminium but not "value"; "c30/37" and "steel stainless" work.
 */
export function matches(query: string, fields: string[]): boolean {
  const tokens = words(query);
  if (tokens.length === 0) return true;
  const haystack = words(fields.join(" "));
  return tokens.every((t) => haystack.some((w) => w.startsWith(t)));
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
      { label: "Workspace", href: "/", icon: "cube", status: "live", phase: "Phase 4", summary: "Your current model plus the library of templates, materials and elements." },
      { label: "New Project", href: "/projects/new", icon: "plus", status: "planned", phase: "Phase 3-4", summary: "Create a project and choose an analysis type." },
      { label: "My Projects", href: "/projects", icon: "folder", status: "planned", phase: "Phase 3", summary: "Projects, model revisions and run history." },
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

export interface ModelResponse {
  model: PlaneModelDoc;
  stats: ModelStats;
}

/** @deprecated use ModelResponse */
export type CantileverResponse = ModelResponse;

export type TemplateId = "cantilever" | "tension-plate";

export interface TensionPlateParams {
  length: Quantity;
  height: Quantity;
  thickness: Quantity;
  E: Quantity;
  nu: number;
  nx: number;
  ny: number;
  traction: Quantity;
  condition: PlaneCondition;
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


@app.post("/v1/examples/tension-plate")
def example_tension_plate(params: dict | None = Body(default=None)):
    return service.make_tension_plate(params)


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
from femix.core.plane_builders import cantilever_plate, plate_in_tension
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
def _plate_common(params: dict, d: dict) -> dict:
    """Validated parameters shared by the rectangular plate examples."""
    if not isinstance(params, dict):
        raise ApiError(400, "bad_request", "Body must be a JSON object.")
    out = {
        "length": _qty(params, "length", "length", d["length"]),
        "height": _qty(params, "height", "length", d["height"]),
        "thickness": _qty(params, "thickness", "length", d["thickness"]),
        "E": _qty(params, "E", "stress", (200.0, "GPa")),
        "nu": _number(params, "nu", 0.3),
        "nx": _int(params, "nx", d["nx"]),
        "ny": _int(params, "ny", d["ny"]),
        "condition": params.get("condition", "plane_stress"),
    }
    if out["condition"] not in PLANE_CONDITIONS:
        raise ApiError(422, "bad_parameter", f"'condition' must be one of {list(PLANE_CONDITIONS)}.")
    for name in ("length", "height", "thickness", "E"):
        if out[name][0] <= 0:
            raise ApiError(422, "bad_parameter", f"'{name}' must be > 0.")
    nx, ny = out["nx"], out["ny"]
    if not (1 <= nx <= MAX_GRID and 1 <= ny <= MAX_GRID):
        raise ApiError(422, "bad_parameter", f"'nx' and 'ny' must be between 1 and {MAX_GRID}.")
    if 2 * nx * ny > MAX_ELEMENTS:
        raise ApiError(413, "model_too_large",
                       f"{2 * nx * ny} elements requested; the limit is {MAX_ELEMENTS}.")
    return out


def _finish(model) -> dict:
    try:
        validate_plane_model(model)
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    return {"model": json.loads(dump_model_json(model)), "stats": _stats(model)}


def make_cantilever(params: dict | None) -> dict:
    """2D cantilever: left edge clamped, tip force shared over the right edge."""
    params = params or {}
    c = _plate_common(params, {"length": (10.0, "m"), "height": (1.0, "m"),
                               "thickness": (0.1, "m"), "nx": 80, "ny": 8})
    tip = _qty(params, "tip_force", "force", (-1000.0, "N"))
    try:
        model = cantilever_plate(c["length"], c["height"], c["thickness"], c["E"], c["nu"],
                                 c["nx"], c["ny"], tip, c["condition"])
    except ValueError as exc:
        raise ApiError(422, "bad_parameter", str(exc)) from None
    return _finish(model)


def make_tension_plate(params: dict | None) -> dict:
    """Uniform uniaxial tension: ux=0 on the left edge, traction on the right edge.
    The CST solution is exact here: every element carries stress = traction."""
    params = params or {}
    c = _plate_common(params, {"length": (2.0, "m"), "height": (1.0, "m"),
                               "thickness": (0.01, "m"), "nx": 20, "ny": 10})
    traction = _qty(params, "traction", "stress", (100.0, "MPa"))
    try:
        model = plate_in_tension(c["length"], c["height"], c["thickness"], c["E"], c["nu"],
                                 c["nx"], c["ny"], traction, c["condition"])
    except ValueError as exc:
        raise ApiError(422, "bad_parameter", str(exc)) from None
    return _finish(model)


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


class TestTensionPlate(unittest.TestCase):
    def test_defaults_and_exact_solution(self):
        built = service.make_tension_plate(None)
        self.assertEqual(built["stats"]["n_elements"], 2 * 20 * 10)
        r = service.solve_plane(built["model"])["result"]
        stress = np.array(r["fields"]["stress"]["values"])
        np.testing.assert_allclose(stress[:, 0], 100e6, rtol=1e-9)        # sx = applied traction
        np.testing.assert_allclose(r["fields"]["von_mises"]["values"], 100e6, rtol=1e-9)
        nodes = np.array(built["model"]["nodes"])
        disp = np.array(r["fields"]["displacement"]["values"])
        np.testing.assert_allclose(disp[nodes[:, 0] > 2 - 1e-9, 0], 100e6 * 2 / 200e9, rtol=1e-9)

    def test_units_and_material(self):
        a = service.make_tension_plate({"nx": 4, "ny": 2, "traction": q(100, "MPa"),
                                        "E": q(68.9, "GPa"), "nu": 0.33})
        b = service.make_tension_plate({"nx": 4, "ny": 2, "traction": q(100000, "kPa"),
                                        "E": q(68900, "MPa"), "nu": 0.33,
                                        "thickness": q(10, "mm")})
        self.assertEqual(a["model"]["loads"], b["model"]["loads"])
        np.testing.assert_allclose(a["model"]["material"]["E"], b["model"]["material"]["E"])

    def test_plane_strain_changes_the_answer(self):
        base = {"nx": 4, "ny": 2}
        ps = service.solve_plane(service.make_tension_plate(base)["model"])["result"]
        pe = service.solve_plane(service.make_tension_plate({**base, "condition": "plane_strain"})["model"])["result"]
        self.assertEqual(pe["condition"], "plane_strain")
        sz = np.array(pe["fields"]["sigma_z"]["values"])
        np.testing.assert_allclose(sz, 0.3 * 100e6, rtol=1e-9)             # sigma_z = nu*sigma_x
        self.assertTrue(np.allclose(ps["fields"]["sigma_z"]["values"], 0.0))

    def test_bad_parameters(self):
        for params in ({"traction": q(100, "psi")}, {"traction": 5}, {"length": q(0, "m")},
                       {"nx": 0}, {"nu": 0.5}):
            with self.assertRaises(ApiError, msg=str(params)):
                service.make_tension_plate(params)
        with self.assertRaises(ApiError) as cm:
            service.make_tension_plate({"nx": 300, "ny": 300})
        self.assertEqual(cm.exception.status, 413)


if __name__ == "__main__":
    unittest.main()
__FEMIX_EOF__

rm -rf apps/web/.next
echo "  -  apps/web/.next cleared"

echo
if command -v python >/dev/null 2>&1; then
  echo "Solver tests:"; (cd packages/femix-core && python -m unittest discover -s tests 2>&1 | tail -3)
  echo "API tests:";    (cd services/api && python -m unittest discover -s tests 2>&1 | tail -3)
fi
echo
echo "Restart:  Ctrl+C, then  pnpm dev   (the API restarts itself with the new template)"
echo "Try: Workspace -> Library -> Materials -> 'Use in model' on Aluminium,"
echo "     then Templates -> 'Plate in tension' -> Generate -> Run -> Results."
echo "     The contour should be one flat colour at exactly the applied traction."
