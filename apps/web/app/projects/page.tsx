import { FeaturePage } from "@/components/layout/FeaturePage";

export default function Page() {
  return (
    <FeaturePage
      href="/projects"
      title="My Projects"
      engine={[]}
      planned={[
        "List projects with last-modified time and model revisions",
        "Show run history with solver version and exact input revision",
        "Never overwrite completed runs"
      ]}
      note="Projects need the API and database (Phase 3)."
    />
  );
}
