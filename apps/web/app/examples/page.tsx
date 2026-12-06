import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/examples"
      title="Examples"
      engine={[
        "examples/1d-bar: fixed-free steel bar, checked by hand (0.5 mm, 100 MPa)",
        "examples/cantilever-beam: 2D CST cantilever with CSV and VTK export"
      ]}
      planned={[
        "Open an example as a project",
        "Show the analytical reference next to the computed result"
      ]}
    />
  );
}
