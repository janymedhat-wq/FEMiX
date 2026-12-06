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
