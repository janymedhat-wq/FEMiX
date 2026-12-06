#!/usr/bin/env bash
# FEMIX Step 2: 2D CST solver + platform shell.
#   - Python engine: CST triangle, plane stress/strain, von Mises, reactions,
#     equilibrium diagnostics, structured mesh, CSV/VTK export, JSON model import
#   - Web: platform sidebar (Import, Mesh, Materials, Loads, Run, Results, Export, ...)
#     with honest per-feature status; no fabricated results
# Run from the project root:  bash changes.sh
# Only writes files. Existing files that change are backed up to .femix-backup/.
set -euo pipefail
cd "$(dirname "$0")"

BACKUP=".femix-backup/step-2-$(date +%Y%m%d-%H%M%S)"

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

echo "Applying Step 2..."
write_file '.gitignore' <<'__FEMIX_EOF__'
node_modules
.next
.turbo
dist
*.tsbuildinfo
next-env.d.ts
__pycache__
*.pyc
.venv
.env*
!.env.example
.femix-backup
examples/*/output
__FEMIX_EOF__
write_file 'README.md' <<'__FEMIX_EOF__'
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
__FEMIX_EOF__
write_file 'apps/web/app/docs/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/docs"
      title="Docs"
      engine={[
        "Theory notes: 1D bar and 2D CST (docs/theory)",
        "Benchmark write-up (docs/validation)"
      ]}
      planned={[
        "In-app theory and user guide",
        "API reference"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/examples/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/examples"
      title="Examples"
      engine={[
        "examples/1d-bar: fixed-free steel bar, checked by hand (0.5 mm, 100 MPa)",
        "examples/cantilever-beam: 2D CST cantilever with CSV and VTK export"
      ]}
      planned={[
        "Open an example as a project",
        "Show the analytical reference next to the computed result"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/export/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/export"
      title="Export"
      engine={[
        "CSV: nodal.csv, elements.csv, reactions.csv (units in the column names)",
        "VTK legacy ASCII: displacement (point data), stress and von Mises (cell data), opens in ParaView"
      ]}
      planned={[
        "Download each file from a completed run",
        "Generate a reproducible report with model, assumptions and solver settings",
        "Binary export for large models"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/import/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/import"
      title="Import"
      engine={[
        "FEMIX plane model JSON (schema 1.0): nodes, triangles, material, supports, loads",
        "SI units are enforced: files in other units are rejected, never converted silently",
        "Validation with actionable errors: clockwise triangles, under-constrained bodies, bad materials"
      ]}
      planned={[
        "Upload a model file and show a validation report before it joins the project",
        "Gmsh .msh and CSV node/element import (not implemented yet)",
        "Show element type, units and mesh statistics after import"
      ]}
      note="Only FEMIX JSON import exists today. Other formats are not supported yet."
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/layout.tsx' <<'__FEMIX_EOF__'
import type { Metadata } from "next";
import { AppShell } from "@/components/layout/AppShell";
import "./globals.css";

export const metadata: Metadata = {
  title: "FEMIX",
  description: "Finite Element Modeling & Integrated eXecution",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>
        <AppShell>{children}</AppShell>
      </body>
    </html>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/loads/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/loads"
      title="Loads & Supports"
      engine={[
        "Fixed supports and prescribed displacements per DOF (x, y)",
        "Nodal forces in x and y",
        "Under-constrained bodies are rejected with an explanation (rigid-body check)",
        "Reactions R = Ku − F with force and moment equilibrium checks"
      ]}
      planned={[
        "Select nodes or edges in the viewport and apply supports and forces with explicit units",
        "Convert pressure and edge loads to consistent nodal loads",
        "Show the reaction table and equilibrium summary"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/materials/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/materials"
      title="Materials"
      engine={[
        "Isotropic linear elastic material: E, ν (-1 < ν < 0.5) and thickness",
        "Plane stress and plane strain constitutive matrices, per element",
        "Unit conversion at the boundary: Pa, kPa, MPa, GPa"
      ]}
      planned={[
        "Edit material properties with a unit selector",
        "State clearly what plane stress and plane strain assume",
        "Assign different materials to regions"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/mesh/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/mesh"
      title="Mesh"
      engine={[
        "Structured triangular mesh of a rectangle (two counter-clockwise triangles per cell)",
        "Minimum element angle reported with every analysis",
        "Connectivity validation: orphan nodes, degenerate and clockwise elements"
      ]}
      planned={[
        "Show the mesh in a 2D viewport with node and element picking",
        "Report mesh quality before running",
        "Gmsh integration for general geometry (research track)"
      ]}
      note="CST is too stiff in bending: one element through the depth of a cantilever gives about 77% error. Refine the mesh."
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/page.tsx' <<'__FEMIX_EOF__'
import Link from "next/link";
import { SUPPORTED_ASSUMPTIONS } from "@femix/shared-types";
import { StatusBadge } from "@/components/layout/StatusBadge";
import { Icon } from "@/components/layout/Icon";
import { NAV } from "@/lib/nav";

const ELEMENT_LABEL = { bar_1d: "1D axial bar", cst_triangle: "2D CST triangle" } as const;

export default function Home() {
  const a = SUPPORTED_ASSUMPTIONS;
  return (
    <div className="mx-auto max-w-6xl px-8 py-8">
      <header className="border-b border-slate-200 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight">Workspace</h1>
        <p className="mt-1 text-sm text-slate-500">
          Finite element modeling for linear static structural analysis.
        </p>
      </header>

      <div className="mt-6 flex gap-6">
        <div className="flex-1 space-y-7">
          {NAV.map((group) => (
            <section key={group.title}>
              <h2 className="text-xs font-medium uppercase tracking-wider text-slate-400">
                {group.title}
              </h2>
              <div className="mt-3 grid gap-3 sm:grid-cols-2">
                {group.items.map((item) => (
                  <Link
                    key={item.href}
                    href={item.href}
                    className="rounded-xl border border-slate-200 p-4 transition-colors hover:border-slate-300 hover:bg-slate-50"
                  >
                    <div className="flex items-center justify-between">
                      <span className="flex items-center gap-2 text-sm font-medium">
                        <Icon name={item.icon} /> {item.label}
                      </span>
                      <StatusBadge status={item.status} />
                    </div>
                    <p className="mt-2 text-sm text-slate-500">{item.summary}</p>
                  </Link>
                ))}
              </div>
            </section>
          ))}
        </div>

        <aside className="hidden w-72 shrink-0 self-start rounded-xl border border-slate-200 p-5 text-sm lg:block">
          <h2 className="font-semibold">Supported assumptions</h2>
          <dl className="mt-3 space-y-3 text-slate-600">
            <div>
              <dt className="text-xs uppercase text-slate-400">Analysis</dt>
              <dd>{a.analysisType.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Material</dt>
              <dd>{a.material.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Deformation</dt>
              <dd>{a.deformation.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Elements</dt>
              <dd>{a.elements.map((e) => ELEMENT_LABEL[e]).join(", ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">2D formulations</dt>
              <dd>{a.planeConditions.map((c) => c.replaceAll("_", " ")).join(", ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Internal units</dt>
              <dd>
                {a.internalUnits.length}, {a.internalUnits.force}, {a.internalUnits.stress}
              </dd>
            </div>
          </dl>
        </aside>
      </div>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/projects/new/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/projects/new"
      title="New Project"
      engine={[
        "Supported analyses: 1D axial bar and 2D CST triangle (plane stress / plane strain), linear static",
        "Explicit SI internal units; display-unit conversion happens at the boundary"
      ]}
      planned={[
        "Collect a name, analysis type and display units",
        "Start from an example or an imported model",
        "Create the project through the API as revision 1"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/projects/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/projects"
      title="My Projects"
      engine={[]}
      planned={[
        "List projects with last-modified time and model revisions",
        "Show run history with solver version and exact input revision",
        "Never overwrite completed runs"
      ]}
      note="Projects need the API and database (Phase 3)."
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/results/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/results"
      title="Results"
      engine={[
        "Nodal displacement; element strain, stress (sx, sy, txy), σz and von Mises",
        "Stress is raw constant-per-element CST output, not averaged or extrapolated",
        "Reaction forces and equilibrium diagnostics"
      ]}
      planned={[
        "Contour plots of displacement, stress and von Mises on the mesh",
        "Deformed shape with a labeled scale factor",
        "Read values from stored solver output only"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/run/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/run"
      title="Run Analysis"
      engine={[
        "Linear static solve: SciPy sparse direct solver with free/constrained partitioning",
        "Singular or ill-conditioned systems are detected and reported",
        "Diagnostics: residual, equilibrium, DOF counts, mesh quality"
      ]}
      planned={[
        "Submit the model to the API as a background job",
        "Follow job states: queued, running, completed, failed, cancelled",
        "Store the exact input revision and solver version with every run"
      ]}
      note="Needs the FastAPI service (Phase 3). Nothing can be run from the browser yet."
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/settings/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/settings"
      title="Settings"
      engine={[]}
      planned={[
        "Display units (mm, kN, GPa) with conversion only at the UI boundary",
        "Theme and result display options"
      ]}
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/app/validation/page.tsx' <<'__FEMIX_EOF__'
import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/validation"
      title="Validation"
      engine={[
        "Analytical checks: uniform, stepped and indeterminate bars; support settlement",
        "2D patch tests (plane stress and strain), uniaxial tension, pure shear",
        "Cantilever benchmark with measured errors (docs/validation)"
      ]}
      planned={[
        "Run the benchmark suite from the UI",
        "Plot mesh convergence from stored runs",
        "Compare against an external reference solver"
      ]}
      note="Benchmark numbers live in docs/validation. This page will not show hardcoded results."
    />
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/AppShell.tsx' <<'__FEMIX_EOF__'
import { Sidebar } from "./Sidebar";

export function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <div className="flex min-h-screen">
      <Sidebar />
      <main className="min-w-0 flex-1">{children}</main>
    </div>
  );
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/FeaturePage.tsx' <<'__FEMIX_EOF__'
import { ALL_ITEMS } from "@/lib/nav";
import { StatusBadge } from "./StatusBadge";

interface Props {
  /** href of the nav item this page represents (single source of truth for status/phase). */
  href: string;
  title: string;
  /** What exists in the Python engine today. */
  engine: string[];
  /** What the screen will do once wired to the API. */
  planned: string[];
  /** Optional honest note, e.g. current limitations. */
  note?: string;
}

function List({ items }: { items: string[] }) {
  return (
    <ul className="mt-3 space-y-2 text-sm text-slate-700">
      {items.map((t) => (
        <li key={t} className="flex gap-2">
          <span className="mt-2 h-1 w-1 shrink-0 rounded-full bg-slate-400" />
          <span>{t}</span>
        </li>
      ))}
    </ul>
  );
}

export function FeaturePage({ href, title, engine, planned, note }: Props) {
  const item = ALL_ITEMS.find((i) => i.href === href);
  return (
    <div className="mx-auto max-w-4xl px-8 py-8">
      <header className="flex items-start justify-between gap-4 border-b border-slate-200 pb-5">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
          {item && <p className="mt-1 text-sm text-slate-500">{item.summary}</p>}
        </div>
        <div className="flex flex-col items-end gap-1">
          {item && <StatusBadge status={item.status} />}
          {item && <span className="text-xs text-slate-400">{item.phase}</span>}
        </div>
      </header>

      <div className="mt-6 grid gap-5 md:grid-cols-2">
        <section className="rounded-xl border border-slate-200 p-5">
          <h2 className="text-sm font-semibold">In the engine today</h2>
          {engine.length > 0 ? (
            <List items={engine} />
          ) : (
            <p className="mt-3 text-sm text-slate-500">Nothing implemented yet.</p>
          )}
        </section>
        <section className="rounded-xl border border-slate-200 p-5">
          <h2 className="text-sm font-semibold">This screen will</h2>
          <List items={planned} />
        </section>
      </div>

      {note && (
        <p className="mt-5 rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-800 ring-1 ring-inset ring-amber-200">
          {note}
        </p>
      )}

      <div className="mt-6 flex min-h-48 items-center justify-center rounded-xl border border-dashed border-slate-300 text-sm text-slate-500">
        No data to show. This screen displays real solver output only once the API is connected.
      </div>
    </div>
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

export function Icon({ name, className = "h-4 w-4" }: { name: IconName; className?: string }) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      className={className}
    >
      <path d={PATHS[name]} />
    </svg>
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
                          item.status === "engine" ? "bg-emerald-500" : "bg-slate-300"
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
        <p className="flex items-center gap-2">
          <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" /> Engine ready
          <span className="ml-2 h-1.5 w-1.5 rounded-full bg-slate-300" /> Planned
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
    status === "engine"
      ? "bg-emerald-50 text-emerald-700 ring-emerald-200"
      : "bg-slate-100 text-slate-600 ring-slate-200";
  return (
    <span className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset ${style}`}>
      {STATUS_LABEL[status]}
    </span>
  );
}
__FEMIX_EOF__
write_file 'apps/web/lib/nav.ts' <<'__FEMIX_EOF__'
/**
 * Platform navigation. `status` is an honest statement of what is wired:
 *  - "engine": the Python solver/library supports it; web + API wiring pending
 *  - "planned": not implemented yet
 * Never mark an item as available until it works with real API data.
 */
export type NavStatus = "engine" | "planned";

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
      { label: "Import", href: "/import", icon: "upload", status: "engine", phase: "Phase 2-4", summary: "Bring in a FEMIX model file or a supported mesh." },
      { label: "Mesh", href: "/mesh", icon: "mesh", status: "engine", phase: "Phase 2-4", summary: "Generate, inspect and validate triangular meshes." },
      { label: "Materials", href: "/materials", icon: "layers", status: "engine", phase: "Phase 2-4", summary: "Isotropic linear elastic material with explicit units." },
      { label: "Loads & Supports", href: "/loads", icon: "load", status: "engine", phase: "Phase 2-4", summary: "Fixed supports, prescribed displacements, nodal forces." },
    ],
  },
  {
    title: "Analysis",
    items: [
      { label: "Run Analysis", href: "/run", icon: "play", status: "engine", phase: "Phase 3-4", summary: "Submit a static analysis and follow the job." },
      { label: "Results", href: "/results", icon: "chart", status: "engine", phase: "Phase 5", summary: "Displacement, stress, von Mises, reactions." },
      { label: "Export", href: "/export", icon: "download", status: "engine", phase: "Phase 2-5", summary: "CSV and VTK result files." },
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
  engine: "Engine ready · UI pending",
  planned: "Planned",
};
__FEMIX_EOF__
write_file 'docs/theory/cst-2d.md' <<'__FEMIX_EOF__'
# 2D constant-strain triangle (CST)

**Element:** 3 nodes (counter-clockwise), 2 DOF per node, `u_e = [u1 v1 u2 v2 u3 v3]`.
Linear displacement field, so strain and stress are **constant** per element.

**Strain-displacement:** `eps = B u_e` with
`b1=y2-y3, b2=y3-y1, b3=y1-y2` and `c1=x3-x2, c2=x1-x3, c3=x2-x1`:

    B = 1/(2A) [ b1  0 b2  0 b3  0 ]
               [  0 c1  0 c2  0 c3 ]
               [ c1 b1 c2 b2 c3 b3 ]

**Strain convention:** `eps = [eps_x, eps_y, gamma_xy]`, with ENGINEERING shear
strain `gamma_xy = du/dy + dv/dx`. Stress: `[sigma_x, sigma_y, tau_xy]`.

**Constitutive matrices**
- Plane stress: `D = E/(1-nu^2) [[1,nu,0],[nu,1,0],[0,0,(1-nu)/2]]`
- Plane strain: `D = E/((1+nu)(1-2nu)) [[1-nu,nu,0],[nu,1-nu,0],[0,0,(1-2nu)/2]]`

**Element stiffness:** `k_e = t A B^T D B` (units N/m). Global assembly by sparse
COO -> CSR. Constraints by free/constrained partitioning
`Kff uf = Ff - Kfc uc` (no penalty). Reactions `R = K u - F`.

**Recovery:** `sigma = D B u_e` (raw element values, **not** averaged or extrapolated).
- Plane stress: `sigma_z = 0`.
- Plane strain: `sigma_z = nu (sigma_x + sigma_y)`.
- Von Mises uses all three normal components:
  `sqrt(0.5[(sx-sy)^2 + (sy-sz)^2 + (sz-sx)^2] + 3 txy^2)`.

**Equilibrium diagnostics:** loads + reactions are checked for force balance in x
and y and for moment balance about the origin (reported in `diagnostics.equilibrium`).

**Known limitations**
- CST is too stiff in bending (see docs/validation/cantilever-cst.md); it needs fine meshes.
- Linear elastic, small displacement, static only.
- Stresses are discontinuous between elements; do not read them as nodal values.
- Meshes must be counter-clockwise triangles; the validator rejects clockwise ones.
__FEMIX_EOF__
write_file 'docs/validation/cantilever-cst.md' <<'__FEMIX_EOF__'
# Benchmark: cantilever, CST, plane stress

Setup (examples/cantilever-beam, tests/test_plane_cst.py::TestCantileverBenchmark):
L = 10 m, h = 1 m, t = 0.1 m, E = 200 GPa, nu = 0.3, tip force P = 1 kN total,
distributed over the right-edge nodes (trapezoid weights), left edge fully clamped.

Reference: Euler-Bernoulli `delta = P L^3 / (3 E I)`, `I = t h^3 / 12` -> 0.2 mm.
(Shear deformation adds roughly 1% for this slenderness, so the exact 2D elasticity
answer is slightly larger than the reference.)

| Mesh (nx x ny) | Triangles | tip deflection / reference |
|---------------:|----------:|---------------------------:|
| 10 x 1   |    20 | 0.231 |
| 20 x 2   |    80 | 0.542 |
| 40 x 4   |   320 | 0.827 |
| 80 x 8   |  1280 | 0.954 |
| 160 x 16 |  5120 | 0.992 |

Findings
- The solution converges monotonically **from below**: CST is too stiff in bending.
- A coarse mesh is badly wrong (about 77% too stiff with one element through the depth).
  Do not trust CST results on coarse meshes for bending-dominated problems.
- Moment equilibrium of loads + reactions holds to round-off at every refinement.

Exact-solution checks (to round-off): linear patch tests (irregular mesh, plane stress
and plane strain), uniaxial tension, pure shear.
__FEMIX_EOF__
write_file 'examples/cantilever-beam/run.py' <<'__FEMIX_EOF__'
"""2D cantilever (CST, plane stress) with CSV/VTK export.

Run from packages/femix-core:  python ../../examples/cantilever-beam/run.py
Open the .vtk output in ParaView to view displacement and stress.
"""
import os

from femix.core.plane_builders import cantilever_plate
from femix.io import write_all
from femix.solvers.plane_static import solve_plane_static

L, h, t, E, nu, P = 10.0, 1.0, 0.1, 200e9, 0.3, -1000.0
model = cantilever_plate((L, "m"), (h, "m"), (t, "m"), (200, "GPa"), nu, 80, 8, (P, "N"))
r = solve_plane_static(model)

tip = r.displacement[model.nodes[:, 0] > L - 1e-9, 1].mean()
ref = P * L**3 / (3 * E * (t * h**3 / 12))
print(f"mesh              : {model.n_nodes} nodes, {model.n_elements} CST elements")
print(f"tip deflection    : {tip*1e3:.4f} mm  (Euler-Bernoulli reference {ref*1e3:.4f} mm)")
print(f"max von Mises     : {r.von_mises.max()/1e6:.2f} MPa (raw element value)")
print(f"moment equilibrium: {r.diagnostics['equilibrium']['moment_relative']:.1e} (relative)")

out = os.path.join(os.path.dirname(__file__), "output")
for name, path in write_all(model, r, out).items():
    print("wrote", path)
__FEMIX_EOF__
write_file 'packages/femix-core/femix/assembly/plane.py' <<'__FEMIX_EOF__'
"""Sparse global assembly for CST meshes (COO triplets -> CSR)."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp

from femix.core.plane_model import PlaneModel
from femix.elements.cst import cst_geometry, cst_stiffness
from femix.materials.isotropic import plane_D


def element_dofs(model: PlaneModel) -> np.ndarray:
    """(m,6) global DOF indices [2i,2i+1,2j,2j+1,2k,2k+1]."""
    e = model.elements
    return np.stack([2 * e[:, 0], 2 * e[:, 0] + 1,
                     2 * e[:, 1], 2 * e[:, 1] + 1,
                     2 * e[:, 2], 2 * e[:, 2] + 1], axis=1)


def assemble_plane_stiffness(model: PlaneModel) -> sp.csr_matrix:
    area, B = cst_geometry(model.nodes, model.elements)
    D = plane_D(model.E, model.nu, model.condition)
    Ke = cst_stiffness(B, D, area, model.thickness)
    edofs = element_dofs(model)
    rows = np.repeat(edofs[:, :, None], 6, axis=2).ravel()
    cols = np.repeat(edofs[:, None, :], 6, axis=1).ravel()
    n = model.n_dof
    return sp.coo_matrix((Ke.ravel(), (rows, cols)), shape=(n, n)).tocsr()


def assemble_plane_loads(model: PlaneModel) -> np.ndarray:
    F = np.zeros(model.n_dof)
    for (node, comp), value in model.loads.items():
        F[2 * node + comp] += value
    return F
__FEMIX_EOF__
write_file 'packages/femix-core/femix/core/plane_builders.py' <<'__FEMIX_EOF__'
"""Convenience constructors for standard 2D problems (inputs carry units)."""
from __future__ import annotations

import numpy as np

from femix.core.plane_model import PlaneModel
from femix.mesh.structured import rect_tri_mesh
from femix.units import to_si


def _edge_weights(n_nodes: int) -> np.ndarray:
    """Tributary weights along an edge of equal segments: 1/2 at the ends, 1 inside."""
    w = np.ones(n_nodes)
    w[0] = w[-1] = 0.5
    return w / w.sum()


def cantilever_plate(length, height, thickness, E, nu, nx, ny, tip_force=None,
                     condition="plane_stress") -> PlaneModel:
    """Rectangle clamped on its left edge (ux=uy=0 on every left node).

    tip_force = (value, unit): total vertical force on the right edge (+y),
    distributed uniformly over the right-edge nodes (trapezoid weights).
    """
    L, h = to_si("length", *length), to_si("length", *height)
    mesh = rect_tri_mesh(L, h, nx, ny)
    prescribed = {(n, c): 0.0 for n in mesh.sets["left"] for c in (0, 1)}
    loads = {}
    if tip_force:
        P = to_si("force", *tip_force)
        right = mesh.sets["right"]
        for n, w in zip(right, _edge_weights(len(right))):
            loads[(n, 1)] = P * w
    return PlaneModel(mesh.nodes, mesh.elements, to_si("stress", *E), nu,
                      to_si("length", *thickness), condition, prescribed, loads)


def plate_in_tension(length, height, thickness, E, nu, nx, ny, traction,
                     condition="plane_stress") -> PlaneModel:
    """Uniaxial tension: ux=0 on the left edge, uy=0 at the bottom-left node,
    uniform traction (value, unit stress) on the right edge as consistent nodal loads."""
    L, h = to_si("length", *length), to_si("length", *height)
    t = to_si("length", *thickness)
    mesh = rect_tri_mesh(L, h, nx, ny)
    prescribed = {(n, 0): 0.0 for n in mesh.sets["left"]}
    prescribed[(mesh.sets["left"][0], 1)] = 0.0
    sigma = to_si("stress", *traction)
    right = mesh.sets["right"]
    loads = {(n, 0): sigma * t * h * w for n, w in zip(right, _edge_weights(len(right)))}
    return PlaneModel(mesh.nodes, mesh.elements, to_si("stress", *E), nu, t,
                      condition, prescribed, loads)
__FEMIX_EOF__
write_file 'packages/femix-core/femix/core/plane_model.py' <<'__FEMIX_EOF__'
"""Analysis input for 2D CST problems. All values are SI (m, N, Pa)."""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

PLANE_CONDITIONS = ("plane_stress", "plane_strain")


def _per_element(v, m: int) -> np.ndarray:
    a = np.asarray(v, dtype=float).ravel()
    return np.full(m, a[0]) if a.size == 1 else a


@dataclass(frozen=True)
class PlaneModel:
    """Triangular mesh + isotropic linear elastic material.

    nodes        (n,2)   coordinates [m]
    elements     (m,3)   node indices, counter-clockwise
    E, nu, thickness     scalar or (m,) arrays [Pa, -, m]
    condition            "plane_stress" | "plane_strain"
    prescribed   {(node, comp): u}  prescribed displacement [m]; comp 0=x, 1=y
    loads        {(node, comp): F}  nodal force [N]
    DOF numbering: dof = 2*node + comp.
    """

    nodes: np.ndarray
    elements: np.ndarray
    E: np.ndarray
    nu: np.ndarray
    thickness: np.ndarray
    condition: str = "plane_stress"
    prescribed: dict = field(default_factory=dict)
    loads: dict = field(default_factory=dict)

    def __post_init__(self):
        nodes = np.asarray(self.nodes, dtype=float).reshape(-1, 2)
        elements = np.asarray(self.elements, dtype=int).reshape(-1, 3)
        m = elements.shape[0]
        object.__setattr__(self, "nodes", nodes)
        object.__setattr__(self, "elements", elements)
        for name in ("E", "nu", "thickness"):
            object.__setattr__(self, name, _per_element(getattr(self, name), m))

    @property
    def n_nodes(self) -> int:
        return self.nodes.shape[0]

    @property
    def n_elements(self) -> int:
        return self.elements.shape[0]

    @property
    def n_dof(self) -> int:
        return 2 * self.n_nodes
__FEMIX_EOF__
write_file 'packages/femix-core/femix/core/plane_result.py' <<'__FEMIX_EOF__'
"""Structured, versioned output of a 2D linear static analysis."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

_COMP = ("x", "y")


@dataclass(frozen=True)
class PlaneResult:
    schema_version: str
    status: str
    analysis_type: str
    condition: str
    displacement: np.ndarray   # (n,2) node,    [m]
    strain: np.ndarray         # (m,3) element, [-]  [ex, ey, gamma_xy] (engineering shear)
    stress: np.ndarray         # (m,3) element, [Pa] [sx, sy, txy] raw CST values
    sigma_z: np.ndarray        # (m,)  element, [Pa] 0 in plane stress, nu(sx+sy) in plane strain
    von_mises: np.ndarray      # (m,)  element, [Pa] includes sigma_z
    reactions: dict            # {(node, comp): N}   R = K u - F
    diagnostics: dict

    def to_dict(self) -> dict:
        return {
            "schema_version": self.schema_version,
            "status": self.status,
            "analysis_type": self.analysis_type,
            "condition": self.condition,
            "fields": {
                "displacement": {"association": "node", "components": ["ux", "uy"],
                                 "unit": "m", "values": self.displacement.tolist()},
                "strain": {"association": "element", "components": ["ex", "ey", "gxy"],
                           "unit": "1", "values": self.strain.tolist()},
                "stress": {"association": "element", "components": ["sx", "sy", "txy"],
                           "unit": "Pa", "values": self.stress.tolist()},
                "sigma_z": {"association": "element", "unit": "Pa",
                            "values": self.sigma_z.tolist()},
                "von_mises": {"association": "element", "unit": "Pa",
                              "values": self.von_mises.tolist()},
            },
            "reactions": [
                {"node": int(n), "component": _COMP[c], "value": v, "unit": "N"}
                for (n, c), v in sorted(self.reactions.items())
            ],
            "diagnostics": self.diagnostics,
        }
__FEMIX_EOF__
write_file 'packages/femix-core/femix/elements/cst.py' <<'__FEMIX_EOF__'
"""3-node constant-strain triangle (CST).

DOF order per element: [u1, v1, u2, v2, u3, v3]; nodes must be counter-clockwise.
B is constant:  eps = B u_e,  and  k_e = t * A * B^T D B.
"""
from __future__ import annotations

import numpy as np


def cst_geometry(nodes: np.ndarray, elements: np.ndarray):
    """Return (signed_area (m,), B (m,3,6))."""
    x = nodes[elements, 0]
    y = nodes[elements, 1]
    area = 0.5 * ((x[:, 1] - x[:, 0]) * (y[:, 2] - y[:, 0])
                  - (x[:, 2] - x[:, 0]) * (y[:, 1] - y[:, 0]))
    b = np.column_stack([y[:, 1] - y[:, 2], y[:, 2] - y[:, 0], y[:, 0] - y[:, 1]])
    c = np.column_stack([x[:, 2] - x[:, 1], x[:, 0] - x[:, 2], x[:, 1] - x[:, 0]])
    B = np.zeros((elements.shape[0], 3, 6))
    for a in range(3):
        B[:, 0, 2 * a] = b[:, a]
        B[:, 1, 2 * a + 1] = c[:, a]
        B[:, 2, 2 * a] = c[:, a]
        B[:, 2, 2 * a + 1] = b[:, a]
    with np.errstate(divide="ignore", invalid="ignore"):
        B /= (2.0 * area)[:, None, None]
    return area, B


def cst_stiffness(B: np.ndarray, D: np.ndarray, area: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Element stiffness matrices (m,6,6) [N/m]: t*A * B^T D B."""
    return (t * area)[:, None, None] * np.einsum("eji,ejk,ekl->eil", B, D, B)
__FEMIX_EOF__
write_file 'packages/femix-core/femix/io/__init__.py' <<'__FEMIX_EOF__'
from .export import nodal_csv, element_csv, reactions_csv, to_vtk, write_all
from .model_json import dump_model_json, load_model_json

__all__ = ["nodal_csv", "element_csv", "reactions_csv", "to_vtk", "write_all",
           "dump_model_json", "load_model_json"]
__FEMIX_EOF__
write_file 'packages/femix-core/femix/io/export.py' <<'__FEMIX_EOF__'
"""Result export: CSV and legacy-VTK (ASCII). Units are in the column names / header."""
from __future__ import annotations

import os

from femix.core.plane_model import PlaneModel
from femix.core.plane_result import PlaneResult

_COMP = ("x", "y")


def _f(v) -> str:
    """Plain-Python float text (NumPy 2 reprs would print 'np.float64(...)')."""
    return repr(float(v))


def nodal_csv(model: PlaneModel, result: PlaneResult) -> str:
    lines = ["node,x_m,y_m,ux_m,uy_m"]
    for i, ((x, y), (ux, uy)) in enumerate(zip(model.nodes, result.displacement)):
        lines.append(f"{i},{_f(x)},{_f(y)},{_f(ux)},{_f(uy)}")
    return "\n".join(lines) + "\n"


def element_csv(model: PlaneModel, result: PlaneResult) -> str:
    lines = ["element,n1,n2,n3,sx_Pa,sy_Pa,txy_Pa,sz_Pa,von_mises_Pa,ex,ey,gxy"]
    for e in range(model.n_elements):
        n1, n2, n3 = model.elements[e]
        sx, sy, txy = result.stress[e]
        ex, ey, gxy = result.strain[e]
        lines.append(f"{e},{int(n1)},{int(n2)},{int(n3)},{_f(sx)},{_f(sy)},{_f(txy)},"
                     f"{_f(result.sigma_z[e])},{_f(result.von_mises[e])},"
                     f"{_f(ex)},{_f(ey)},{_f(gxy)}")
    return "\n".join(lines) + "\n"


def reactions_csv(result: PlaneResult) -> str:
    lines = ["node,component,reaction_N"]
    for (n, c), v in sorted(result.reactions.items()):
        lines.append(f"{n},{_COMP[c]},{_f(v)}")
    return "\n".join(lines) + "\n"


def to_vtk(model: PlaneModel, result: PlaneResult) -> str:
    n, m = model.n_nodes, model.n_elements
    out = [
        "# vtk DataFile Version 3.0",
        f"FEMIX linear static {result.condition} CST; units m, Pa; stress is raw per element",
        "ASCII",
        "DATASET UNSTRUCTURED_GRID",
        f"POINTS {n} double",
    ]
    out += [f"{_f(x)} {_f(y)} 0.0" for x, y in model.nodes]
    out.append(f"CELLS {m} {4 * m}")
    out += [f"3 {int(a)} {int(b)} {int(c)}" for a, b, c in model.elements]
    out.append(f"CELL_TYPES {m}")
    out += ["5"] * m                       # VTK_TRIANGLE
    out.append(f"POINT_DATA {n}")
    out.append("VECTORS displacement_m double")
    out += [f"{_f(ux)} {_f(uy)} 0.0" for ux, uy in result.displacement]
    out.append(f"CELL_DATA {m}")
    fields = {
        "sx_Pa": result.stress[:, 0], "sy_Pa": result.stress[:, 1],
        "txy_Pa": result.stress[:, 2], "sz_Pa": result.sigma_z,
        "von_mises_Pa": result.von_mises,
    }
    for name, arr in fields.items():
        out.append(f"SCALARS {name} double 1")
        out.append("LOOKUP_TABLE default")
        out += [_f(v) for v in arr]
    return "\n".join(out) + "\n"


def write_all(model: PlaneModel, result: PlaneResult, directory: str) -> dict:
    """Write nodal.csv, elements.csv, reactions.csv and result.vtk into `directory`."""
    os.makedirs(directory, exist_ok=True)
    files = {
        "nodal.csv": nodal_csv(model, result),
        "elements.csv": element_csv(model, result),
        "reactions.csv": reactions_csv(result),
        "result.vtk": to_vtk(model, result),
    }
    paths = {}
    for name, text in files.items():
        paths[name] = os.path.join(directory, name)
        with open(paths[name], "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    return paths
__FEMIX_EOF__
write_file 'packages/femix-core/femix/io/model_json.py' <<'__FEMIX_EOF__'
"""FEMIX plane model <-> JSON. The file declares SI units; anything else is rejected."""
from __future__ import annotations

import json

import numpy as np

from femix.core.plane_model import PlaneModel
from femix.validation.checks import ModelValidationError

SCHEMA = "femix.plane_model"
VERSION = "1.0"
_UNITS = {"length": "m", "force": "N", "stress": "Pa"}
_COMP = ("x", "y")


def dump_model_json(model: PlaneModel) -> str:
    doc = {
        "schema": SCHEMA,
        "schema_version": VERSION,
        "units": _UNITS,
        "condition": model.condition,
        "nodes": model.nodes.tolist(),
        "elements": model.elements.tolist(),
        "material": {"E": model.E.tolist(), "nu": model.nu.tolist()},
        "thickness": model.thickness.tolist(),
        "supports": [{"node": int(n), "component": _COMP[c], "value": v}
                     for (n, c), v in sorted(model.prescribed.items())],
        "loads": [{"node": int(n), "component": _COMP[c], "value": v}
                  for (n, c), v in sorted(model.loads.items())],
    }
    return json.dumps(doc, indent=2)


def load_model_json(text: str) -> PlaneModel:
    try:
        d = json.loads(text)
        if d.get("schema") != SCHEMA:
            raise ModelValidationError(f"Not a {SCHEMA} file.")
        if d.get("schema_version") != VERSION:
            raise ModelValidationError(
                f"Unsupported schema_version {d.get('schema_version')!r} (expected {VERSION}).")
        if d.get("units") != _UNITS:
            raise ModelValidationError(
                f"File units must be exactly {_UNITS}; FEMIX never converts silently.")

        def bc(items):
            return {(int(i["node"]), _COMP.index(i["component"])): float(i["value"])
                    for i in items}

        return PlaneModel(
            nodes=np.array(d["nodes"], dtype=float),
            elements=np.array(d["elements"], dtype=int),
            E=d["material"]["E"], nu=d["material"]["nu"], thickness=d["thickness"],
            condition=d["condition"], prescribed=bc(d["supports"]), loads=bc(d["loads"]),
        )
    except ModelValidationError:
        raise
    except (KeyError, ValueError, TypeError, AttributeError) as exc:
        raise ModelValidationError(f"Malformed model file: {exc}") from exc
__FEMIX_EOF__
write_file 'packages/femix-core/femix/materials/__init__.py' <<'__FEMIX_EOF__'
from .isotropic import plane_D

__all__ = ["plane_D"]
__FEMIX_EOF__
write_file 'packages/femix-core/femix/materials/isotropic.py' <<'__FEMIX_EOF__'
"""Linear elastic isotropic constitutive matrices (2D).

Strain vector convention: [eps_x, eps_y, gamma_xy] with ENGINEERING shear
strain gamma_xy = du/dy + dv/dx. Stress vector: [sigma_x, sigma_y, tau_xy].
"""
from __future__ import annotations

import numpy as np


def plane_D(E, nu, condition: str) -> np.ndarray:
    """Per-element D matrices, shape (m, 3, 3). E [Pa], nu [-] are (m,) arrays."""
    E = np.atleast_1d(np.asarray(E, dtype=float))
    nu = np.atleast_1d(np.asarray(nu, dtype=float))
    D = np.zeros((E.size, 3, 3))
    if condition == "plane_stress":
        c = E / (1.0 - nu**2)
        D[:, 0, 0] = D[:, 1, 1] = c
        D[:, 0, 1] = D[:, 1, 0] = c * nu
        D[:, 2, 2] = c * (1.0 - nu) / 2.0
    elif condition == "plane_strain":
        c = E / ((1.0 + nu) * (1.0 - 2.0 * nu))
        D[:, 0, 0] = D[:, 1, 1] = c * (1.0 - nu)
        D[:, 0, 1] = D[:, 1, 0] = c * nu
        D[:, 2, 2] = c * (1.0 - 2.0 * nu) / 2.0
    else:
        raise ValueError(f"Unknown condition {condition!r}")
    return D
__FEMIX_EOF__
write_file 'packages/femix-core/femix/mesh/__init__.py' <<'__FEMIX_EOF__'
from .structured import rect_tri_mesh, RectMesh

__all__ = ["rect_tri_mesh", "RectMesh"]
__FEMIX_EOF__
write_file 'packages/femix-core/femix/mesh/structured.py' <<'__FEMIX_EOF__'
"""Structured triangular mesh of a rectangle (each cell split into 2 CCW triangles)."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np


@dataclass(frozen=True)
class RectMesh:
    nodes: np.ndarray            # (n,2) [m]
    elements: np.ndarray         # (m,3) CCW
    sets: dict                   # name -> sorted node indices: left,right,bottom,top
    nx: int
    ny: int


def rect_tri_mesh(Lx: float, Ly: float, nx: int, ny: int, origin=(0.0, 0.0)) -> RectMesh:
    if nx < 1 or ny < 1:
        raise ValueError("nx and ny must be >= 1")
    if Lx <= 0 or Ly <= 0:
        raise ValueError("Lx and Ly must be > 0")
    xs = np.linspace(0.0, Lx, nx + 1) + origin[0]
    ys = np.linspace(0.0, Ly, ny + 1) + origin[1]
    X, Y = np.meshgrid(xs, ys)                     # node index = j*(nx+1) + i
    nodes = np.column_stack([X.ravel(), Y.ravel()])
    tris = []
    for j in range(ny):
        for i in range(nx):
            n00 = j * (nx + 1) + i
            n10, n01 = n00 + 1, n00 + nx + 1
            n11 = n01 + 1
            tris.append((n00, n10, n11))
            tris.append((n00, n11, n01))
    idx = np.arange(nodes.shape[0]).reshape(ny + 1, nx + 1)
    sets = {
        "left": idx[:, 0].tolist(),
        "right": idx[:, -1].tolist(),
        "bottom": idx[0, :].tolist(),
        "top": idx[-1, :].tolist(),
    }
    return RectMesh(nodes, np.array(tris, dtype=int), sets, nx, ny)
__FEMIX_EOF__
write_file 'packages/femix-core/femix/solvers/plane_static.py' <<'__FEMIX_EOF__'
"""2D linear static solve (CST). Free/constrained partitioning, no penalty."""
from __future__ import annotations

import warnings

import numpy as np
import scipy.sparse.linalg as spla

from femix.assembly.plane import (assemble_plane_loads, assemble_plane_stiffness,
                                  element_dofs)
from femix.core.plane_model import PlaneModel
from femix.core.plane_result import PlaneResult
from femix.elements.cst import cst_geometry
from femix.materials.isotropic import plane_D
from femix.solvers.linear_static import SingularSystemError
from femix.validation.plane_checks import validate_plane_model


def _min_angle_deg(nodes, elements) -> float:
    p = nodes[elements]
    ang = []
    for a in range(3):
        v1 = p[:, (a + 1) % 3] - p[:, a]
        v2 = p[:, (a + 2) % 3] - p[:, a]
        cosang = (v1 * v2).sum(1) / (np.linalg.norm(v1, axis=1) * np.linalg.norm(v2, axis=1))
        ang.append(np.degrees(np.arccos(np.clip(cosang, -1, 1))))
    return float(np.min(ang))


def solve_plane_static(model: PlaneModel) -> PlaneResult:
    validate_plane_model(model)

    K = assemble_plane_stiffness(model)
    F = assemble_plane_loads(model)
    n = model.n_dof

    keys = sorted(model.prescribed)
    c = np.array([2 * node + comp for node, comp in keys], dtype=int)
    uc = np.array([model.prescribed[k] for k in keys], dtype=float)
    free = np.setdiff1d(np.arange(n), c)

    u = np.zeros(n)
    u[c] = uc
    rel_residual = 0.0
    if free.size:
        Kff = K[free][:, free].tocsc()
        Kfc = K[free][:, c]
        rhs = F[free] - Kfc @ uc
        with warnings.catch_warnings():
            warnings.simplefilter("error", spla.MatrixRankWarning)
            try:
                uf = spla.spsolve(Kff, rhs)
            except spla.MatrixRankWarning as exc:
                raise SingularSystemError(
                    "Stiffness matrix is singular: check supports and mesh connectivity."
                ) from exc
        uf = np.atleast_1d(uf)
        if not np.all(np.isfinite(uf)):
            raise SingularSystemError("Solver returned non-finite displacements.")
        u[free] = uf
        rel_residual = float(np.linalg.norm(Kff @ uf - rhs) / (np.linalg.norm(rhs) or 1.0))
        if rel_residual > 1e-8:
            raise SingularSystemError(
                f"Linear solve is ill-conditioned (relative residual {rel_residual:.2e})."
            )

    # reactions R = K u - F at constrained DOFs
    r = K @ u - F
    rc = np.zeros(n)
    rc[c] = r[c]
    reactions = {k: float(r[2 * k[0] + k[1]]) for k in keys}

    # element recovery: raw CST values (constant per element, not averaged)
    area, B = cst_geometry(model.nodes, model.elements)
    D = plane_D(model.E, model.nu, model.condition)
    ue = u[element_dofs(model)]
    strain = np.einsum("eij,ej->ei", B, ue)
    stress = np.einsum("eij,ej->ei", D, strain)
    sx, sy, txy = stress.T
    sz = model.nu * (sx + sy) if model.condition == "plane_strain" else np.zeros_like(sx)
    vm = np.sqrt(0.5 * ((sx - sy) ** 2 + (sy - sz) ** 2 + (sz - sx) ** 2) + 3.0 * txy**2)

    # global equilibrium: loads + support reactions (forces and moment about origin)
    X = model.nodes[:, 0]
    Y = model.nodes[:, 1]
    sum_fx = F[0::2].sum() + rc[0::2].sum()
    sum_fy = F[1::2].sum() + rc[1::2].sum()
    moment = (X * F[1::2] - Y * F[0::2]).sum() + (X * rc[1::2] - Y * rc[0::2]).sum()
    f_scale = max(np.abs(F).sum(), np.abs(rc).sum(), 1e-30)
    diag_len = float(np.hypot(np.ptp(X), np.ptp(Y))) or 1.0

    return PlaneResult(
        schema_version="1.0",
        status="completed",
        analysis_type="linear_static",
        condition=model.condition,
        displacement=u.reshape(-1, 2),
        strain=strain,
        stress=stress,
        sigma_z=sz,
        von_mises=vm,
        reactions=reactions,
        diagnostics={
            "solver": "scipy_sparse_direct",
            "element_type": "CST_TRIANGLE",
            "converged": True,
            "n_nodes": int(model.n_nodes),
            "n_elements": int(model.n_elements),
            "n_dof": int(n),
            "n_constrained": int(c.size),
            "n_free": int(free.size),
            "nnz": int(K.nnz),
            "relative_residual": rel_residual,
            "equilibrium": {
                "force_residual_x_N": float(sum_fx),
                "force_residual_y_N": float(sum_fy),
                "moment_residual_Nm": float(moment),
                "force_relative": float(max(abs(sum_fx), abs(sum_fy)) / f_scale),
                "moment_relative": float(abs(moment) / (f_scale * diag_len)),
            },
            "mesh_quality": {"min_angle_deg": _min_angle_deg(model.nodes, model.elements)},
            "stress_location": "element (constant, unaveraged)",
            "units": {"length": "m", "force": "N", "stress": "Pa"},
        },
    )
__FEMIX_EOF__
write_file 'packages/femix-core/femix/validation/plane_checks.py' <<'__FEMIX_EOF__'
"""Input validation for 2D models. Fail early with actionable messages."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components

from femix.core.plane_model import PLANE_CONDITIONS, PlaneModel
from femix.elements.cst import cst_geometry
from femix.validation.checks import ModelValidationError


def _check_keys(name: str, d: dict, n_nodes: int) -> None:
    for key, val in d.items():
        try:
            node, comp = key
        except (TypeError, ValueError):
            raise ModelValidationError(f"{name} key {key!r} must be (node, component).") from None
        if comp not in (0, 1):
            raise ModelValidationError(f"{name} component must be 0 (x) or 1 (y), got {comp!r}.")
        if not (0 <= node < n_nodes):
            raise ModelValidationError(f"{name} targets missing node {node}.")
        if not np.isfinite(val):
            raise ModelValidationError(f"{name} at node {node} is not finite.")


def validate_plane_model(m: PlaneModel) -> None:
    n, ne = m.n_nodes, m.n_elements
    if n < 3 or ne < 1:
        raise ModelValidationError("Model needs at least 3 nodes and 1 triangle.")
    if m.condition not in PLANE_CONDITIONS:
        raise ModelValidationError(f"condition must be one of {PLANE_CONDITIONS}.")
    if not np.all(np.isfinite(m.nodes)):
        raise ModelValidationError("Node coordinates must be finite.")
    for name in ("E", "nu", "thickness"):
        arr = getattr(m, name)
        if arr.size != ne:
            raise ModelValidationError(f"{name} must be a scalar or have one value per element.")
        if not np.all(np.isfinite(arr)):
            raise ModelValidationError(f"{name} must be finite.")
    if not np.all(m.E > 0):
        raise ModelValidationError("Young's modulus must be > 0.")
    if not np.all(m.thickness > 0):
        raise ModelValidationError("Thickness must be > 0.")
    if not (np.all(m.nu > -1.0) and np.all(m.nu < 0.5)):
        raise ModelValidationError("Poisson's ratio must satisfy -1 < nu < 0.5.")

    e = m.elements
    if e.min() < 0 or e.max() >= n:
        raise ModelValidationError("Connectivity references a node that does not exist.")
    if np.any((e[:, 0] == e[:, 1]) | (e[:, 1] == e[:, 2]) | (e[:, 0] == e[:, 2])):
        raise ModelValidationError("A triangle repeats a node.")
    area, _ = cst_geometry(m.nodes, e)
    scale = max(np.ptp(m.nodes[:, 0]), np.ptp(m.nodes[:, 1]), 1e-300) ** 2
    bad = np.flatnonzero(np.abs(area) <= 1e-12 * scale)
    if bad.size:
        raise ModelValidationError(f"Element {int(bad[0])} is degenerate (zero area).")
    bad = np.flatnonzero(area < 0)
    if bad.size:
        raise ModelValidationError(
            f"Element {int(bad[0])} has negative area: its nodes are clockwise. "
            "List triangle nodes counter-clockwise."
        )
    used = np.zeros(n, dtype=bool)
    used[e.ravel()] = True
    if not used.all():
        raise ModelValidationError(f"Node {int(np.flatnonzero(~used)[0])} is not used by any element.")

    _check_keys("prescribed displacement", m.prescribed, n)
    _check_keys("load", m.loads, n)
    if not m.prescribed:
        raise ModelValidationError(
            "No supports defined: the body can move as a rigid body. "
            "Constrain enough DOFs to remove translation and rotation."
        )

    # each connected piece must have its 3 rigid-body modes removed
    ii = np.concatenate([e[:, 0], e[:, 1], e[:, 2]])
    jj = np.concatenate([e[:, 1], e[:, 2], e[:, 0]])
    adj = sp.coo_matrix((np.ones(ii.size), (ii, jj)), shape=(n, n))
    n_comp, labels = connected_components(adj, directed=False)
    for comp in range(n_comp):
        members = np.flatnonzero(labels == comp)
        centre = m.nodes[members].mean(axis=0)
        rows = []
        for (node, c) in m.prescribed:
            if labels[node] != comp:
                continue
            x, y = m.nodes[node] - centre
            rows.append([1.0, 0.0, -y] if c == 0 else [0.0, 1.0, x])
        rank = np.linalg.matrix_rank(np.array(rows)) if rows else 0
        if rank < 3:
            raise ModelValidationError(
                f"The part of the body containing node {int(members[0])} is under-constrained "
                f"(supports remove {rank} of 3 rigid-body motions: x, y, rotation)."
            )
__FEMIX_EOF__
write_file 'packages/femix-core/tests/test_plane_cst.py' <<'__FEMIX_EOF__'
"""Verification of the 2D CST solver: patch tests, closed-form cases, benchmark."""
import json
import math
import os
import tempfile
import unittest

import numpy as np

from femix.assembly.plane import assemble_plane_stiffness
from femix.core.plane_builders import cantilever_plate, plate_in_tension
from femix.core.plane_model import PlaneModel
from femix.elements.cst import cst_geometry, cst_stiffness
from femix.io import (dump_model_json, element_csv, load_model_json, nodal_csv,
                      reactions_csv, to_vtk, write_all)
from femix.materials.isotropic import plane_D
from femix.mesh.structured import rect_tri_mesh
from femix.solvers.plane_static import solve_plane_static
from femix.validation.checks import ModelValidationError

E, NU = 200e9, 0.3


def irregular_patch(condition):
    """3x3 node patch of 8 triangles with a displaced interior node."""
    mesh = rect_tri_mesh(1.0, 1.0, 2, 2)
    nodes = mesh.nodes.copy()
    nodes[4] = (0.55, 0.43)
    return nodes, mesh.elements


class TestElement(unittest.TestCase):
    def test_hand_calculated_right_triangle(self):
        # nodes (0,0),(1,0),(0,1); E=1, nu=0, t=1 plane stress: k00=3/4, k02=-1/2
        nodes = np.array([[0, 0], [1, 0], [0, 1.0]])
        el = np.array([[0, 1, 2]])
        area, B = cst_geometry(nodes, el)
        self.assertAlmostEqual(area[0], 0.5)
        D = plane_D([1.0], [0.0], "plane_stress")
        k = cst_stiffness(B, D, area, np.array([1.0]))[0]
        self.assertAlmostEqual(k[0, 0], 0.75)
        self.assertAlmostEqual(k[0, 2], -0.5)

    def test_symmetric_psd_with_three_rigid_body_modes(self):
        nodes = np.array([[0.1, 0.0], [1.3, 0.2], [0.4, 0.9]])
        el = np.array([[0, 1, 2]])
        area, B = cst_geometry(nodes, el)
        for cond in ("plane_stress", "plane_strain"):
            D = plane_D([E], [NU], cond)
            k = cst_stiffness(B, D, area, np.array([0.01]))[0]
            np.testing.assert_allclose(k, k.T, rtol=1e-12)
            w = np.linalg.eigvalsh(k)
            self.assertEqual(int((w < 1e-9 * w.max()).sum()), 3)
            self.assertTrue(np.all(w > -1e-9 * w.max()))

    def test_constitutive_matrices(self):
        Dps = plane_D([E], [NU], "plane_stress")[0]
        np.testing.assert_allclose(Dps[0, 0], E / (1 - NU**2), rtol=1e-12)
        np.testing.assert_allclose(Dps[2, 2], E / (2 * (1 + NU)), rtol=1e-12)  # = G
        Dpe = plane_D([E], [NU], "plane_strain")[0]
        np.testing.assert_allclose(Dpe[0, 0], E * (1 - NU) / ((1 + NU) * (1 - 2 * NU)),
                                   rtol=1e-12)
        np.testing.assert_allclose(Dpe[2, 2], E / (2 * (1 + NU)), rtol=1e-12)  # = G


class TestGlobal(unittest.TestCase):
    def test_symmetric_and_rigid_body_null_space(self):
        m = plate_in_tension((2, "m"), (1, "m"), (10, "mm"), (200, "GPa"), NU, 4, 2, (1, "MPa"))
        K = assemble_plane_stiffness(m)
        self.assertLess(abs(K - K.T).max(), 1e-6 * abs(K).max())
        x, y = m.nodes[:, 0], m.nodes[:, 1]
        for mode in (np.tile([1.0, 0.0], m.n_nodes),
                     np.tile([0.0, 1.0], m.n_nodes),
                     np.column_stack([-y, x]).ravel()):
            self.assertLess(np.linalg.norm(K @ mode), 1e-6 * abs(K).max())


class TestPatch(unittest.TestCase):
    def _patch(self, condition, field):
        nodes, el = irregular_patch(condition)
        a0, a1, a2, b0, b1, b2 = field
        uex = a0 + a1 * nodes[:, 0] + a2 * nodes[:, 1]
        vex = b0 + b1 * nodes[:, 0] + b2 * nodes[:, 1]
        pres = {}
        for n in range(9):
            if n != 4:
                pres[(n, 0)] = uex[n]
                pres[(n, 1)] = vex[n]
        m = PlaneModel(nodes, el, E, NU, 0.01, condition, pres, {})
        r = solve_plane_static(m)
        return m, r, uex, vex

    def test_patch_linear_fields_reproduced_exactly(self):
        fields = [(1e-4, 2e-3, -1e-3, -2e-4, 5e-4, 3e-3),    # general
                  (0, 0, 1e-3, 0, 0, 0),                     # pure shear u = gamma*y
                  (0, 1e-3, 0, 0, 0, 0)]                     # uniaxial strain
        for cond in ("plane_stress", "plane_strain"):
            for f in fields:
                m, r, uex, vex = self._patch(cond, f)
                np.testing.assert_allclose(r.displacement[4], [uex[4], vex[4]], atol=1e-14)
                eps = np.array([f[1], f[5], f[2] + f[4]])
                D = plane_D([E], [NU], cond)[0]
                np.testing.assert_allclose(r.strain, np.tile(eps, (8, 1)), atol=1e-12)
                np.testing.assert_allclose(r.stress, np.tile(D @ eps, (8, 1)),
                                           rtol=1e-9, atol=1e-3)

    def test_pure_shear_stress_is_G_gamma(self):
        _, r, _, _ = self._patch("plane_stress", (0, 0, 1e-3, 0, 0, 0))
        G = E / (2 * (1 + NU))
        np.testing.assert_allclose(r.stress[:, 2], G * 1e-3, rtol=1e-9)
        np.testing.assert_allclose(r.stress[:, :2], 0.0, atol=1e-3)


class TestUniaxial(unittest.TestCase):
    sigma, L, h = 100e6, 2.0, 1.0

    def _run(self, cond):
        m = plate_in_tension((self.L, "m"), (self.h, "m"), (10, "mm"), (200, "GPa"), NU,
                             6, 3, (self.sigma, "Pa"), condition=cond)
        r = solve_plane_static(m)
        right = m.nodes[:, 0] > self.L - 1e-9
        return m, r, right

    def test_plane_stress(self):
        m, r, right = self._run("plane_stress")
        np.testing.assert_allclose(r.stress[:, 0], self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.stress[:, 1:], 0.0, atol=1e-2)
        np.testing.assert_allclose(r.displacement[right, 0], self.sigma * self.L / E, rtol=1e-9)
        top = m.nodes[:, 1] > self.h - 1e-9
        bot = m.nodes[:, 1] < 1e-9
        dv = r.displacement[top, 1].mean() - r.displacement[bot, 1].mean()
        self.assertAlmostEqual(dv, -NU * self.sigma / E * self.h, delta=1e-15)
        np.testing.assert_allclose(r.von_mises, self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.sigma_z, 0.0)

    def test_plane_strain(self):
        m, r, right = self._run("plane_strain")
        np.testing.assert_allclose(r.stress[:, 0], self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.displacement[right, 0],
                                   self.sigma * self.L * (1 - NU**2) / E, rtol=1e-9)
        np.testing.assert_allclose(r.sigma_z, NU * self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.von_mises, self.sigma * math.sqrt(1 - NU + NU**2),
                                   rtol=1e-9)

    def test_reactions_and_equilibrium(self):
        m, r, _ = self._run("plane_stress")
        P = self.sigma * 0.01 * self.h
        rx = sum(v for (n, c), v in r.reactions.items() if c == 0)
        self.assertAlmostEqual(rx, -P, delta=1e-6 * P)
        eq = r.diagnostics["equilibrium"]
        self.assertLess(eq["force_relative"], 1e-12)
        self.assertLess(eq["moment_relative"], 1e-12)


class TestCantileverBenchmark(unittest.TestCase):
    """CST is known to be too stiff in bending. We document the error, not hide it.

    Reference: Euler-Bernoulli tip deflection P L^3 / (3 E I). Measured ratios of the
    FE tip deflection to this reference are recorded in docs/validation/cantilever-cst.md.
    """

    L, h, t, P = 10.0, 1.0, 0.1, -1000.0

    def tip_ratio(self, nx, ny):
        m = cantilever_plate((self.L, "m"), (self.h, "m"), (self.t, "m"), (200, "GPa"),
                             NU, nx, ny, (self.P, "N"))
        r = solve_plane_static(m)
        tip = r.displacement[m.nodes[:, 0] > self.L - 1e-9, 1].mean()
        I = self.t * self.h**3 / 12
        self.assertLess(r.diagnostics["equilibrium"]["moment_relative"], 1e-9)
        return tip / (self.P * self.L**3 / (3 * E * I))

    def test_converges_from_below(self):
        ratios = [self.tip_ratio(*n) for n in [(10, 1), (20, 2), (40, 4), (80, 8), (160, 16)]]
        self.assertTrue(all(b > a for a, b in zip(ratios, ratios[1:])))   # monotone
        self.assertTrue(all(r < 1.0 for r in ratios))                     # too stiff
        self.assertTrue(0.20 < ratios[0] < 0.26)                          # coarse: ~77% error
        self.assertTrue(0.98 < ratios[-1] < 1.01)                         # fine: <2% error


class TestValidation(unittest.TestCase):
    def base(self, **kw):
        args = dict(nodes=[[0, 0], [1, 0], [0, 1]], elements=[[0, 1, 2]], E=E, nu=NU,
                    thickness=0.01, condition="plane_stress",
                    prescribed={(0, 0): 0.0, (0, 1): 0.0, (1, 1): 0.0},
                    loads={(2, 0): 1.0})
        args.update(kw)
        return PlaneModel(**args)

    def bad(self, **kw):
        with self.assertRaises(ModelValidationError):
            solve_plane_static(self.base(**kw))

    def test_valid_base_solves(self):
        solve_plane_static(self.base())

    def test_clockwise_and_degenerate(self):
        self.bad(elements=[[0, 2, 1]])
        self.bad(nodes=[[0, 0], [1, 0], [2, 0]])

    def test_material_and_geometry(self):
        self.bad(nu=0.5)
        self.bad(nu=-1.0)
        self.bad(E=-1.0)
        self.bad(thickness=0.0)
        self.bad(condition="axisymmetric")
        self.bad(elements=[[0, 1, 9]])
        self.bad(nodes=[[0, 0], [1, 0], [0, 1], [5, 5]])      # orphan node

    def test_supports(self):
        self.bad(prescribed={})
        self.bad(prescribed={(0, 0): 0.0, (0, 1): 0.0})                  # rotation free
        self.bad(prescribed={(0, 0): 0.0, (0, 1): 0.0, (1, 0): 0.0})     # node1 on x axis
        self.bad(prescribed={(0, 2): 0.0})                               # bad component
        self.bad(loads={(7, 0): 1.0})

    def test_unsupported_component(self):
        nodes = [[0, 0], [1, 0], [0, 1], [5, 5], [6, 5], [5, 6]]
        self.bad(nodes=nodes, elements=[[0, 1, 2], [3, 4, 5]])


class TestExportImport(unittest.TestCase):
    def setUp(self):
        self.m = cantilever_plate((2, "m"), (1, "m"), (10, "mm"), (200, "GPa"), NU, 4, 2,
                                  (-1, "kN"))
        self.r = solve_plane_static(self.m)

    def test_csv(self):
        n = nodal_csv(self.m, self.r).strip().split("\n")
        e = element_csv(self.m, self.r).strip().split("\n")
        rc = reactions_csv(self.r).strip().split("\n")
        self.assertEqual(len(n), 1 + self.m.n_nodes)
        self.assertEqual(len(e), 1 + self.m.n_elements)
        self.assertEqual(len(rc), 1 + len(self.r.reactions))
        self.assertEqual(n[0], "node,x_m,y_m,ux_m,uy_m")

    def test_csv_values_match_result(self):
        row = nodal_csv(self.m, self.r).strip().split("\n")[1 + 7].split(",")
        self.assertEqual(float(row[4]), self.r.displacement[7, 1])

    def test_vtk_structure(self):
        lines = to_vtk(self.m, self.r).strip().split("\n")
        n, k = self.m.n_nodes, self.m.n_elements
        self.assertEqual(lines[0], "# vtk DataFile Version 3.0")
        self.assertIn(f"POINTS {n} double", lines)
        self.assertIn(f"CELLS {k} {4 * k}", lines)
        self.assertIn(f"CELL_TYPES {k}", lines)
        self.assertIn(f"POINT_DATA {n}", lines)
        self.assertIn(f"CELL_DATA {k}", lines)
        p0 = lines.index(f"POINTS {n} double") + 1
        pts = np.array([[float(v) for v in ln.split()] for ln in lines[p0:p0 + n]])
        np.testing.assert_allclose(pts[:, :2], self.m.nodes)
        d0 = lines.index("VECTORS displacement_m double") + 1
        disp = np.array([[float(v) for v in ln.split()] for ln in lines[d0:d0 + n]])
        np.testing.assert_allclose(disp[:, :2], self.r.displacement)
        c0 = lines.index(f"CELLS {k} {4 * k}") + 1
        cells = np.array([[int(v) for v in ln.split()] for ln in lines[c0:c0 + k]])
        np.testing.assert_array_equal(cells[:, 1:], self.m.elements)
        i = lines.index("SCALARS von_mises_Pa double 1")
        vm = [float(v) for v in lines[i + 2:i + 2 + k]]
        np.testing.assert_allclose(vm, self.r.von_mises)

    def test_all_csv_cells_parse_as_numbers(self):
        for text in (nodal_csv(self.m, self.r), element_csv(self.m, self.r)):
            for line in text.strip().split("\n")[1:]:
                [float(v) for v in line.split(",")]
        for line in reactions_csv(self.r).strip().split("\n")[1:]:
            node, comp, val = line.split(",")
            int(node), float(val)
            self.assertIn(comp, ("x", "y"))

    def test_write_all(self):
        with tempfile.TemporaryDirectory() as d:
            paths = write_all(self.m, self.r, d)
            self.assertEqual(set(paths), {"nodal.csv", "elements.csv", "reactions.csv",
                                          "result.vtk"})
            self.assertTrue(all(os.path.getsize(p) > 0 for p in paths.values()))

    def test_model_json_round_trip(self):
        m2 = load_model_json(dump_model_json(self.m))
        np.testing.assert_array_equal(m2.nodes, self.m.nodes)
        np.testing.assert_array_equal(m2.elements, self.m.elements)
        self.assertEqual(m2.prescribed, self.m.prescribed)
        self.assertEqual(m2.loads, self.m.loads)
        r2 = solve_plane_static(m2)
        np.testing.assert_allclose(r2.displacement, self.r.displacement)

    def test_model_json_rejects_bad_files(self):
        good = json.loads(dump_model_json(self.m))
        for mutate in (lambda d: d.update(units={"length": "mm", "force": "N", "stress": "Pa"}),
                       lambda d: d.update(schema_version="9.9"),
                       lambda d: d.update(schema="other"),
                       lambda d: d.pop("nodes")):
            d = json.loads(json.dumps(good))
            mutate(d)
            with self.assertRaises(ModelValidationError):
                load_model_json(json.dumps(d))
        with self.assertRaises(ModelValidationError):
            load_model_json("not json")

    def test_result_dict_is_versioned_and_json_safe(self):
        d = self.r.to_dict()
        self.assertEqual(d["schema_version"], "1.0")
        self.assertEqual(d["fields"]["stress"]["unit"], "Pa")
        json.dumps(d)


if __name__ == "__main__":
    unittest.main()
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
__FEMIX_EOF__

echo
echo "Done. $(printf '%s' "$BACKUP" | sed 's/^/Backups (if any): /')"
if command -v python >/dev/null 2>&1; then
  echo
  echo "Running solver tests..."
  (cd packages/femix-core && python -m unittest discover -s tests 2>&1 | tail -4)
else
  echo "python not found on PATH: skipped solver tests (run: pnpm test)"
fi
echo
echo "Next:  pnpm install   (no new dependencies, but safe to run)"
echo "       pnpm dev       then open http://localhost:3000"
