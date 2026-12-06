import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/export"
      title="Export"
      engine={[
        "CSV: nodal.csv, elements.csv, reactions.csv (units in the column names)",
        "VTK legacy ASCII: displacement (point data), stress and von Mises (cell data), opens in ParaView"
      ]}
      planned={[
        "Download each file from a completed run",
        "Generate a reproducible report with model, assumptions and solver settings",
        "Binary export for large models"
      ]}
    />
  );
}
