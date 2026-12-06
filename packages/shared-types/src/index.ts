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
