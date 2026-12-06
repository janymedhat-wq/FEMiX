import { ALL_ITEMS } from "@/lib/nav";
import { StatusBadge } from "./StatusBadge";

export function PageHeader({ href, title }: { href: string; title: string }) {
  const item = ALL_ITEMS.find((i) => i.href === href);
  return (
    <header className="flex items-start justify-between gap-4 border-b border-slate-200 pb-5">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
        {item && <p className="mt-1 text-sm text-slate-500">{item.summary}</p>}
      </div>
      {item && <StatusBadge status={item.status} />}
    </header>
  );
}
