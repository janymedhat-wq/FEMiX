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
