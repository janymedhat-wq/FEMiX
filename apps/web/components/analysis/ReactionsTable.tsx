import type { PlaneSolverResult } from "@femix/shared-types";
import { fmtForce } from "@/lib/format";

const MAX_ROWS = 40;

export function ReactionsTable({ result }: { result: PlaneSolverResult }) {
  const rows = [...result.reactions].sort((a, b) => a.node - b.node || a.component.localeCompare(b.component));
  const sum = (c: "x" | "y") => rows.filter((r) => r.component === c).reduce((s, r) => s + r.value, 0);
  // display only: values below 1e-9 of the largest reaction are round-off, shown as zero (exports stay raw)
  const scale = rows.reduce((m, r) => Math.max(m, Math.abs(r.value)), 0);
  const show = (v: number) => (Math.abs(v) < 1e-9 * scale ? "0 N" : fmtForce(v));
  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Support reactions</h2>
      <p className="mt-1 text-xs text-slate-500">R = K u {"\u2212"} F at constrained DOFs.</p>
      <div className="mt-3 max-h-64 overflow-auto">
        <table className="w-full text-left text-sm">
          <thead className="text-xs uppercase text-slate-400">
            <tr><th className="py-1 pr-4">Node</th><th className="pr-4">Dir</th><th className="text-right">Reaction</th></tr>
          </thead>
          <tbody>
            {rows.slice(0, MAX_ROWS).map((r) => (
              <tr key={`${r.node}-${r.component}`} className="border-t border-slate-100">
                <td className="py-1 pr-4">{r.node}</td>
                <td className="pr-4">{r.component}</td>
                <td className="text-right tabular-nums">{show(r.value)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {rows.length > MAX_ROWS && (
          <p className="mt-2 text-xs text-slate-400">Showing {MAX_ROWS} of {rows.length}. Export for all.</p>
        )}
      </div>
      <p className="mt-3 border-t border-slate-200 pt-2 text-sm">
        {"\u03a3"}Rx = <b>{show(sum("x"))}</b> &nbsp; {"\u03a3"}Ry = <b>{show(sum("y"))}</b>
      </p>
    </section>
  );
}
