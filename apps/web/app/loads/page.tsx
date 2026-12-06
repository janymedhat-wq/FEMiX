import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/loads"
      title="Loads & Supports"
      engine={[
        "Fixed supports and prescribed displacements per DOF (x, y)",
        "Nodal forces in x and y",
        "Under-constrained bodies are rejected with an explanation (rigid-body check)",
        "Reactions R = Ku − F with force and moment equilibrium checks"
      ]}
      planned={[
        "Select nodes or edges in the viewport and apply supports and forces with explicit units",
        "Convert pressure and edge loads to consistent nodal loads",
        "Show the reaction table and equilibrium summary"
      ]}
    />
  );
}
