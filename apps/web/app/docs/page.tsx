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
