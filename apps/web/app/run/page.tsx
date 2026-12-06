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
