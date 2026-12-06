import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/import"
      title="Import"
      engine={[
        "FEMIX plane model JSON (schema 1.0): nodes, triangles, material, supports, loads",
        "SI units are enforced: files in other units are rejected, never converted silently",
        "Validation with actionable errors: clockwise triangles, under-constrained bodies, bad materials"
      ]}
      planned={[
        "Upload a model file and show a validation report before it joins the project",
        "Gmsh .msh and CSV node/element import (not implemented yet)",
        "Show element type, units and mesh statistics after import"
      ]}
      note="Only FEMIX JSON import exists today. Other formats are not supported yet."
    />
  );
}
