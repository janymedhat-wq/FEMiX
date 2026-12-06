import type { SolveResponse } from "@femix/shared-types";
import { fmtLength, fmtSci, fmtSeconds, fmtStress } from "@/lib/format";
import { elementField, equilibrium, maxDisplacement } from "@/lib/results";

function Card({ label, value, hint }: { label: string; value: string; hint?: string }) {
  return (
    <div className="rounded-xl border border-slate-200 p-4">
      <p className="text-xs text-slate-500">{label}</p>
      <p className="mt-1 text-xl font-semibold tracking-tight">{value}</p>
      {hint && <p className="mt-0.5 text-xs text-slate-400">{hint}</p>}
    </div>
  );
}

export function ResultCards({ run }: { run: SolveResponse }) {
  const vm = elementField(run.result, "von_mises") ?? [];
  const maxVm = vm.length ? Math.max(...vm) : 0;
  const eq = equilibrium(run.result);
  return (
    <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
      <Card label="Max displacement" value={fmtLength(maxDisplacement(run.result))} hint="nodal magnitude" />
      <Card label="Max von Mises" value={fmtStress(maxVm)} hint="raw element value" />
      <Card label="Elements" value={String(run.stats.n_elements)} hint={`${run.stats.n_dof} DOFs`} />
      <Card
        label="Solve time"
        value={fmtSeconds(run.timing.solve_s)}
        hint={eq ? `equilibrium ${fmtSci(Math.max(eq.force_relative, eq.moment_relative))}` : undefined}
      />
    </div>
  );
}
