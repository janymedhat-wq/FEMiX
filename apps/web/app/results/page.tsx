import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/results"
      title="Results"
      engine={[
        "Nodal displacement; element strain, stress (sx, sy, txy), σz and von Mises",
        "Stress is raw constant-per-element CST output, not averaged or extrapolated",
        "Reaction forces and equilibrium diagnostics"
      ]}
      planned={[
        "Contour plots of displacement, stress and von Mises on the mesh",
        "Deformed shape with a labeled scale factor",
        "Read values from stored solver output only"
      ]}
    />
  );
}
