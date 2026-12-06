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
