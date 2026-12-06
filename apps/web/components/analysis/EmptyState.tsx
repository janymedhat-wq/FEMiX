import Link from "next/link";

export function EmptyState({ message, links }: { message: string; links: { href: string; label: string }[] }) {
  return (
    <div className="mt-6 flex min-h-56 flex-col items-center justify-center gap-3 rounded-xl border border-dashed border-slate-300 p-6 text-center text-sm text-slate-500">
      <p>{message}</p>
      <div className="flex gap-3">
        {links.map((l) => (
          <Link key={l.href} href={l.href} className="rounded-lg bg-slate-900 px-3 py-1.5 text-white">
            {l.label}
          </Link>
        ))}
      </div>
    </div>
  );
}
