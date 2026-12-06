import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/materials"
      title="Materials"
      engine={[
        "Isotropic linear elastic material: E, ν (-1 < ν < 0.5) and thickness",
        "Plane stress and plane strain constitutive matrices, per element",
        "Unit conversion at the boundary: Pa, kPa, MPa, GPa"
      ]}
      planned={[
        "Edit material properties with a unit selector",
        "State clearly what plane stress and plane strain assume",
        "Assign different materials to regions"
      ]}
    />
  );
}
