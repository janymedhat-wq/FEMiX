import { STATUS_LABEL, type NavStatus } from "@/lib/nav";

export function StatusBadge({ status }: { status: NavStatus }) {
  const style =
    status === "live"
      ? "bg-emerald-50 text-emerald-700 ring-emerald-200"
      : status === "engine"
        ? "bg-amber-50 text-amber-700 ring-amber-200"
        : "bg-slate-100 text-slate-600 ring-slate-200";
  return (
    <span className={`inline-flex shrink-0 items-center whitespace-nowrap rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset ${style}`}>
      {STATUS_LABEL[status]}
    </span>
  );
}
