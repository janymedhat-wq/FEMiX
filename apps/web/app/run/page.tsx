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
