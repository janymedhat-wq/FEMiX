/**
 * The FEMIX library: what the platform offers. This is reference/catalogue data,
 * never solver output. `status` is an honest statement of what is wired:
 *   live    - works end to end (needs the API running)
 *   engine  - supported by the Python solver, not yet reachable from the web
 *   planned - not implemented
 */
import type { TemplateId } from "@femix/shared-types";
import type { NavStatus } from "./nav";

export type LibraryStatus = NavStatus;

// ------------------------------------------------------------------ materials
export interface MaterialEntry {
  id: string;
  name: string;
  category: "Metal" | "Concrete";
  E_GPa: number;
  nu: number;
  /** kg/m^3 (catalogued for later dynamic/gravity work; unused by the static solver) */
  density: number;
  /** MPa; null when a single yield value is not meaningful */
  yield_MPa: number | null;
  note: string;
}

export const MATERIALS_DISCLAIMER =
  "Typical room-temperature handbook values for orientation only. Check your own material data sheet; " +
  "the solver is linear elastic and does not model yielding.";

export const MATERIALS: MaterialEntry[] = [
  { id: "structural-steel", name: "Structural steel", category: "Metal", E_GPa: 200, nu: 0.3, density: 7850, yield_MPa: 250, note: "Mild structural steel (A36 class). \u03bd = 0.30 is the usual design value." },
  { id: "stainless-304", name: "Stainless steel 304", category: "Metal", E_GPa: 193, nu: 0.29, density: 8000, yield_MPa: 215, note: "Annealed austenitic stainless steel." },
  { id: "aluminium-6061-t6", name: "Aluminium 6061-T6", category: "Metal", E_GPa: 68.9, nu: 0.33, density: 2700, yield_MPa: 276, note: "Common structural aluminium alloy." },
  { id: "titanium-ti6al4v", name: "Titanium Ti-6Al-4V", category: "Metal", E_GPa: 113.8, nu: 0.342, density: 4430, yield_MPa: 880, note: "Annealed grade 5 titanium." },
  { id: "copper", name: "Copper", category: "Metal", E_GPa: 117, nu: 0.34, density: 8960, yield_MPa: null, note: "Yield strength varies widely with temper." },
  { id: "concrete-c30-37", name: "Concrete C30/37", category: "Concrete", E_GPa: 33, nu: 0.2, density: 2400, yield_MPa: null, note: "Compressive strength 30 MPa. Cracking and nonlinearity are not modelled." },
];

export const materialById = (id: string): MaterialEntry | undefined => MATERIALS.find((m) => m.id === id);

// ------------------------------------------------------------------ elements
export interface ElementEntry {
  id: string;
  name: string;
  dimension: "1D" | "2D" | "3D";
  nodes: number;
  dofs: string;
  status: LibraryStatus;
  summary: string;
  strengths: string[];
  limits: string[];
}

export const ELEMENTS: ElementEntry[] = [
  {
    id: "cst", name: "CST triangle", dimension: "2D", nodes: 3, dofs: "2 per node (u, v)", status: "live",
    summary: "Constant-strain triangle for plane stress and plane strain.",
    strengths: ["Exact for uniform stress states (patch tests pass)", "Von Mises, reactions and equilibrium checks"],
    limits: ["Too stiff in bending: needs fine meshes (see docs/validation)", "Stress is constant per element and jumps between elements"],
  },
  {
    id: "bar-1d", name: "Axial bar", dimension: "1D", nodes: 2, dofs: "1 per node (axial u)", status: "engine",
    summary: "Two-node bar that carries axial force only.",
    strengths: ["Exact for uniform bars with nodal loads", "Verified: uniform, stepped, indeterminate, settlement"],
    limits: ["Axial only, no bending", "Solver and tests are ready; the web and API expose 2D models only so far"],
  },
  {
    id: "q4", name: "Q4 quadrilateral", dimension: "2D", nodes: 4, dofs: "2 per node (u, v)", status: "planned",
    summary: "Bilinear quad; behaves better in bending than CST.",
    strengths: [], limits: ["Not implemented"],
  },
  {
    id: "beam-eb", name: "Euler\u2013Bernoulli beam", dimension: "1D", nodes: 2, dofs: "2 per node (v, \u03b8)", status: "planned",
    summary: "Beam element with bending stiffness.",
    strengths: [], limits: ["Not implemented"],
  },
  {
    id: "tet4", name: "Tet4 tetrahedron", dimension: "3D", nodes: 4, dofs: "3 per node (u, v, w)", status: "planned",
    summary: "Linear solid element for 3D bodies.",
    strengths: [], limits: ["Not implemented (3D is a later phase)"],
  },
];

// ------------------------------------------------------------------ loads & supports
export interface LoadEntry {
  id: string;
  name: string;
  kind: "Support" | "Load";
  status: LibraryStatus;
  description: string;
}

export const LOADS: LoadEntry[] = [
  { id: "fixed", name: "Fixed support", kind: "Support", status: "live", description: "Constrains ux and uy. The cantilever template clamps its left edge this way." },
  { id: "nodal-force", name: "Nodal force", kind: "Load", status: "live", description: "Force in x or y at a node. The cantilever tip force is shared over the right-edge nodes." },
  { id: "edge-traction", name: "Edge traction", kind: "Load", status: "live", description: "Uniform traction on an edge, converted to consistent nodal loads (tension-plate template)." },
  { id: "roller", name: "Roller", kind: "Support", status: "engine", description: "Constrains one direction only (prescribed 0 on x or y). Supported in model files; no editor yet." },
  { id: "settlement", name: "Prescribed displacement", kind: "Support", status: "engine", description: "Support settlement or imposed displacement; reactions account for it. Supported in model files." },
  { id: "pressure", name: "Pressure", kind: "Load", status: "planned", description: "Pressure normal to an edge." },
  { id: "gravity", name: "Gravity / body force", kind: "Load", status: "planned", description: "Self-weight using material density." },
  { id: "thermal", name: "Thermal load", kind: "Load", status: "planned", description: "Thermal expansion strains." },
];

// ------------------------------------------------------------------ templates
export interface TemplateEntry {
  id: string;
  /** set only for templates the web can generate */
  templateId?: TemplateId;
  name: string;
  status: LibraryStatus;
  tags: string[];
  summary: string;
  expect: string;
}

export const TEMPLATES: TemplateEntry[] = [
  {
    id: "cantilever", templateId: "cantilever", name: "Cantilever plate", status: "live",
    tags: ["bending", "CST", "benchmark"],
    summary: "Clamped plate with a vertical tip force. Compare the tip deflection with Euler\u2013Bernoulli beam theory.",
    expect: "Converges from below as the mesh is refined; docs/validation lists the measured errors.",
  },
  {
    id: "tension-plate", templateId: "tension-plate", name: "Plate in tension", status: "live",
    tags: ["uniform stress", "patch test", "check"],
    summary: "Uniaxial tension with uniform edge traction. A built-in correctness check.",
    expect: "Every element carries stress equal to the applied traction; von Mises equals it in plane stress.",
  },
  {
    id: "stepped-bar", name: "Stepped bar (1D)", status: "engine",
    tags: ["1D", "axial"],
    summary: "Two bar segments in series with different cross-sections.",
    expect: "Python example only: the web does not expose 1D models yet.",
  },
  {
    id: "plate-hole", name: "Plate with a hole", status: "planned",
    tags: ["stress concentration"],
    summary: "Classic stress-concentration problem.",
    expect: "Needs general mesh generation (e.g. Gmsh), which is not implemented.",
  },
];

export const templateById = (id: TemplateId): TemplateEntry | undefined =>
  TEMPLATES.find((t) => t.templateId === id);

// ------------------------------------------------------------------ search
const words = (text: string): string[] => text.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);

/**
 * Word-prefix search: every word typed must start some word in the entry.
 * "alu" finds Aluminium but not "value"; "c30/37" and "steel stainless" work.
 */
export function matches(query: string, fields: string[]): boolean {
  const tokens = words(query);
  if (tokens.length === 0) return true;
  const haystack = words(fields.join(" "));
  return tokens.every((t) => haystack.some((w) => w.startsWith(t)));
}
