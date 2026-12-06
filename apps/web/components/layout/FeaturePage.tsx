import { ALL_ITEMS } from "@/lib/nav";
import { StatusBadge } from "./StatusBadge";

interface Props {
  /** href of the nav item this page represents (single source of truth for status/phase). */
  href: string;
  title: string;
  /** What exists in the Python engine today. */
  engine: string[];
  /** What the screen will do once wired to the API. */
  planned: string[];
  /** Optional honest note, e.g. current limitations. */
  note?: string;
}

function List({ items }: { items: string[] }) {
  return (
    <ul className="mt-3 space-y-2 text-sm text-slate-700">
      {items.map((t) => (
        <li key={t} className="flex gap-2">
          <span className="mt-2 h-1 w-1 shrink-0 rounded-full bg-slate-400" />
          <span>{t}</span>
        </li>
      ))}
    </ul>
  );
}

export function FeaturePage({ href, title, engine, planned, note }: Props) {
  const item = ALL_ITEMS.find((i) => i.href === href);
  return (
    <div className="mx-auto max-w-4xl px-8 py-8">
      <header className="flex items-start justify-between gap-4 border-b border-slate-200 pb-5">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
          {item && <p className="mt-1 text-sm text-slate-500">{item.summary}</p>}
        </div>
        <div className="flex flex-col items-end gap-1">
          {item && <StatusBadge status={item.status} />}
          {item && <span className="text-xs text-slate-400">{item.phase}</span>}
        </div>
      </header>

      <div className="mt-6 grid gap-5 md:grid-cols-2">
        <section className="rounded-xl border border-slate-200 p-5">
          <h2 className="text-sm font-semibold">In the engine today</h2>
          {engine.length > 0 ? (
            <List items={engine} />
          ) : (
            <p className="mt-3 text-sm text-slate-500">Nothing implemented yet.</p>
          )}
        </section>
        <section className="rounded-xl border border-slate-200 p-5">
          <h2 className="text-sm font-semibold">This screen will</h2>
          <List items={planned} />
        </section>
      </div>

      {note && (
        <p className="mt-5 rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-800 ring-1 ring-inset ring-amber-200">
          {note}
        </p>
      )}

      <div className="mt-6 flex min-h-48 items-center justify-center rounded-xl border border-dashed border-slate-300 text-sm text-slate-500">
        No data to show. This screen displays real solver output only once the API is connected.
      </div>
    </div>
  );
}
