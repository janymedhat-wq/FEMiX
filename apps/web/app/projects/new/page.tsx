import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/projects/new"
      title="New Project"
      engine={[
        "Supported analyses: 1D axial bar and 2D CST triangle (plane stress / plane strain), linear static",
        "Explicit SI internal units; display-unit conversion happens at the boundary"
      ]}
      planned={[
        "Collect a name, analysis type and display units",
        "Start from an example or an imported model",
        "Create the project through the API as revision 1"
      ]}
    />
  );
}
