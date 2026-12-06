import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/settings"
      title="Settings"
      engine={[]}
      planned={[
        "Display units (mm, kN, GPa) with conversion only at the UI boundary",
        "Theme and result display options"
      ]}
    />
  );
}
