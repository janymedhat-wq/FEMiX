/**
 * Contract types shared by the web app and (later) the API.
 * Solver result shapes mirror femix-core `to_dict()` (schema_version "1.0").
 * Units are always explicit; SI internally (m, N, Pa).
 */

export type SchemaVersion = "1.0";

export type JobStatus =
  | "draft"
  | "queued"
  | "running"
  | "completed"
  | "failed"
  | "cancelled";

export type FieldAssociation = "node" | "element";

export type PlaneCondition = "plane_stress" | "plane_strain";

export interface ResultField {
  association: FieldAssociation;
  unit: string;
  components?: string[];
  values: number[] | number[][];
}

/** 1D bar result (femix-core BarResult.to_dict). */
export interface SolverResult {
  schema_version: SchemaVersion;
  status: "completed" | "failed";
  analysis_type: "linear_static";
  fields: Record<string, ResultField>;
  reactions: Record<string, { value: number; unit: string }> | ReactionEntry[];
  diagnostics: Record<string, unknown>;
}

export interface ReactionEntry {
  node: number;
  component: "x" | "y";
  value: number;
  unit: "N";
}

/** 2D CST result (femix-core PlaneResult.to_dict). */
export interface PlaneSolverResult {
  schema_version: SchemaVersion;
  status: "completed" | "failed";
  analysis_type: "linear_static";
  condition: PlaneCondition;
  fields: Record<string, ResultField>;
  reactions: ReactionEntry[];
  diagnostics: Record<string, unknown>;
}

/** Assumptions the UI must always be able to display (README: visible assumptions). */
export interface AnalysisAssumptions {
  analysisType: "linear_static";
  material: "linear_elastic_isotropic";
  deformation: "small_displacement";
  elements: ("bar_1d" | "cst_triangle")[];
  planeConditions: PlaneCondition[];
  internalUnits: { length: "m"; force: "N"; stress: "Pa" };
}

export const SUPPORTED_ASSUMPTIONS: AnalysisAssumptions = {
  analysisType: "linear_static",
  material: "linear_elastic_isotropic",
  deformation: "small_displacement",
  elements: ["bar_1d", "cst_triangle"],
  planeConditions: ["plane_stress", "plane_strain"],
  internalUnits: { length: "m", force: "N", stress: "Pa" },
};

// ---------------------------------------------------------------- API contract (v1)

export interface Quantity {
  value: number;
  unit: string;
}

export interface BoundaryEntry {
  node: number;
  component: "x" | "y";
  value: number;
}

/** femix.plane_model JSON document (femix-core io/model_json.py). SI units only. */
export interface PlaneModelDoc {
  schema: "femix.plane_model";
  schema_version: "1.0";
  units: { length: "m"; force: "N"; stress: "Pa" };
  condition: PlaneCondition;
  nodes: number[][];
  elements: number[][];
  material: { E: number[]; nu: number[] };
  thickness: number[];
  supports: BoundaryEntry[];
  loads: BoundaryEntry[];
}

export interface ModelStats {
  n_nodes: number;
  n_elements: number;
  n_dof: number;
  n_supports: number;
  n_loads: number;
  condition: PlaneCondition;
  bbox_m: number[][];
}

export interface CantileverParams {
  length: Quantity;
  height: Quantity;
  thickness: Quantity;
  E: Quantity;
  nu: number;
  nx: number;
  ny: number;
  tip_force: Quantity;
  condition: PlaneCondition;
}

export interface ModelResponse {
  model: PlaneModelDoc;
  stats: ModelStats;
}

/** @deprecated use ModelResponse */
export type CantileverResponse = ModelResponse;

export type TemplateId = "cantilever" | "tension-plate";

export interface TensionPlateParams {
  length: Quantity;
  height: Quantity;
  thickness: Quantity;
  E: Quantity;
  nu: number;
  nx: number;
  ny: number;
  traction: Quantity;
  condition: PlaneCondition;
}

export interface ValidateResponse {
  valid: boolean;
  errors: string[];
  stats: ModelStats | null;
}

export interface SolveResponse {
  api_version: string;
  solver: { name: string; version: string };
  timing: { solve_s: number };
  result: PlaneSolverResult;
  stats: ModelStats;
}

export interface HealthResponse {
  status: "ok";
  api_version: string;
  solver: { name: string; version: string };
  limits: { max_elements: number };
}

export interface ApiErrorBody {
  error: { code: string; message: string; details?: unknown };
}

export type ExportFormat = "nodal_csv" | "elements_csv" | "reactions_csv" | "vtk";
