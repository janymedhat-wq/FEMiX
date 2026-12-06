import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/mesh"
      title="Mesh"
      engine={[
        "Structured triangular mesh of a rectangle (two counter-clockwise triangles per cell)",
        "Minimum element angle reported with every analysis",
        "Connectivity validation: orphan nodes, degenerate and clockwise elements"
      ]}
      planned={[
        "Show the mesh in a 2D viewport with node and element picking",
        "Report mesh quality before running",
        "Gmsh integration for general geometry (research track)"
      ]}
      note="CST is too stiff in bending: one element through the depth of a cantilever gives about 77% error. Refine the mesh."
    />
  );
}
