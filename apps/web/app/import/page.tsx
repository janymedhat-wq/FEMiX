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
