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
