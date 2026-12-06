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
