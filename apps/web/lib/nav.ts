/**
 * Platform navigation. `status` is an honest statement of what is wired:
 *  - "live": works end to end through the API (needs the API running)
 *  - "engine": the Python solver/library supports it; web + API wiring pending
 *  - "planned": not implemented yet
 * Never mark an item as available until it works with real API data.
 */
export type NavStatus = "live" | "engine" | "planned";

export type IconName =
  | "plus" | "folder" | "cube" | "upload" | "download" | "mesh" | "layers"
  | "load" | "play" | "chart" | "check" | "book" | "gear";

export interface NavItem {
  label: string;
  href: string;
  icon: IconName;
  status: NavStatus;
  phase: string;
  summary: string;
}

export interface NavGroup {
  title: string;
  items: NavItem[];
}

export const NAV: NavGroup[] = [
  {
    title: "Workspace",
    items: [
      { label: "Workspace", href: "/", icon: "cube", status: "live", phase: "Phase 4", summary: "Your current model plus the library of templates, materials and elements." },
      { label: "New Project", href: "/projects/new", icon: "plus", status: "planned", phase: "Phase 3-4", summary: "Create a project and choose an analysis type." },
      { label: "My Projects", href: "/projects", icon: "folder", status: "planned", phase: "Phase 3", summary: "Projects, model revisions and run history." },
    ],
  },
  {
    title: "Model",
    items: [
      { label: "Import", href: "/import", icon: "upload", status: "live", phase: "Phase 2-4", summary: "Bring in a FEMIX model file or a supported mesh." },
      { label: "Mesh", href: "/mesh", icon: "mesh", status: "live", phase: "Phase 2-4", summary: "Generate, inspect and validate triangular meshes." },
      { label: "Materials", href: "/materials", icon: "layers", status: "engine", phase: "Phase 2-4", summary: "Isotropic linear elastic material with explicit units." },
      { label: "Loads & Supports", href: "/loads", icon: "load", status: "engine", phase: "Phase 2-4", summary: "Fixed supports, prescribed displacements, nodal forces." },
    ],
  },
  {
    title: "Analysis",
    items: [
      { label: "Run Analysis", href: "/run", icon: "play", status: "live", phase: "Phase 3-4", summary: "Submit a static analysis and follow the job." },
      { label: "Results", href: "/results", icon: "chart", status: "live", phase: "Phase 5", summary: "Displacement, stress, von Mises, reactions." },
      { label: "Export", href: "/export", icon: "download", status: "live", phase: "Phase 2-5", summary: "CSV and VTK result files." },
    ],
  },
  {
    title: "Reference",
    items: [
      { label: "Validation", href: "/validation", icon: "check", status: "engine", phase: "Phase 6", summary: "Benchmarks and measured numerical errors." },
      { label: "Docs", href: "/docs", icon: "book", status: "planned", phase: "Phase 4", summary: "Theory, formulations and user guide." },
      { label: "Settings", href: "/settings", icon: "gear", status: "planned", phase: "Phase 4", summary: "Display units and workspace preferences." },
    ],
  },
];

export const ALL_ITEMS: NavItem[] = NAV.flatMap((g) => g.items);

export const STATUS_LABEL: Record<NavStatus, string> = {
  live: "Live \u00b7 needs API",
  engine: "Engine ready · UI pending",
  planned: "Planned",
};
