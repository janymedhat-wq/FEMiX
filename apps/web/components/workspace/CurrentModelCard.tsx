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
