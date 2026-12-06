import type { PlaneSolverResult } from "@femix/shared-types";

export type StressFieldKey = "von_mises" | "sx" | "sy" | "txy" | "sigma_z";

export const STRESS_FIELDS: { key: StressFieldKey; label: string }[] = [
  { key: "von_mises", label: "von Mises" },
  { key: "sx", label: "\u03c3x" },
  { key: "sy", label: "\u03c3y" },
  { key: "txy", label: "\u03c4xy" },
  { key: "sigma_z", label: "\u03c3z" },
];

const COLUMN: Record<"sx" | "sy" | "txy", number> = { sx: 0, sy: 1, txy: 2 };

/** One value per element, in Pa. Raw CST output: constant per element, not averaged. */
export function elementField(result: PlaneSolverResult, key: StressFieldKey): number[] | null {
  if (key === "von_mises" || key === "sigma_z") {
    const v = result.fields[key]?.values;
    return Array.isArray(v) ? (v as number[]) : null;
  }
  const rows = result.fields["stress"]?.values as number[][] | undefined;
  if (!rows) return null;
  return rows.map((r) => r[COLUMN[key]] ?? NaN);
}

/** Largest nodal displacement magnitude in metres. */
export function maxDisplacement(result: PlaneSolverResult): number {
  const rows = result.fields["displacement"]?.values as number[][] | undefined;
  if (!rows) return 0;
  let m = 0;
  for (const r of rows) m = Math.max(m, Math.hypot(r[0] ?? 0, r[1] ?? 0));
  return m;
}

export interface EquilibriumDiag {
  force_relative: number;
  moment_relative: number;
}

export function equilibrium(result: PlaneSolverResult): EquilibriumDiag | null {
  const eq = result.diagnostics["equilibrium"] as Partial<EquilibriumDiag> | undefined;
  if (!eq || typeof eq.force_relative !== "number" || typeof eq.moment_relative !== "number") return null;
  return { force_relative: eq.force_relative, moment_relative: eq.moment_relative };
}

export function minAngleDeg(result: PlaneSolverResult): number | null {
  const q = result.diagnostics["mesh_quality"] as { min_angle_deg?: number } | undefined;
  return typeof q?.min_angle_deg === "number" ? q.min_angle_deg : null;
}
