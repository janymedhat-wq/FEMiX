"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { ALL_ITEMS, NAV, STATUS_LABEL } from "@/lib/nav";
import { Icon } from "./Icon";

/** The most specific (longest) matching href wins, so /projects/new does not also light up /projects. */
function activeHref(pathname: string): string | null {
  let best: string | null = null;
  for (const item of ALL_ITEMS) {
    const hit = pathname === item.href || pathname.startsWith(item.href + "/");
    if (hit && (best === null || item.href.length > best.length)) best = item.href;
  }
  return best;
}

export function Sidebar() {
  const pathname = usePathname();
  const active = activeHref(pathname);

  return (
    <aside className="sticky top-0 flex h-screen w-64 shrink-0 flex-col overflow-y-auto border-r border-slate-200 bg-white px-4 py-5">
      <Link href="/" className="px-2">
        <div className="text-2xl font-bold tracking-tight">
          FE<span className="text-red-500">M</span>IX
        </div>
        <p className="mt-0.5 text-xs text-slate-500">Simulate · Analyze · Engineer</p>
      </Link>

      <nav className="mt-6 flex flex-1 flex-col gap-5" aria-label="Main">
        {NAV.map((group) => (
          <div key={group.title}>
            <p className="px-2 pb-1 text-[11px] font-medium uppercase tracking-wider text-slate-400">
              {group.title}
            </p>
            <ul className="flex flex-col gap-0.5">
              {group.items.map((item) => {
                const isActive = item.href === active;
                return (
                  <li key={item.href}>
                    <Link
                      href={item.href}
                      aria-current={isActive ? "page" : undefined}
                      title={`${item.label}: ${STATUS_LABEL[item.status]}`}
                      className={`flex items-center gap-3 rounded-lg px-2.5 py-2 text-sm transition-colors ${
                        isActive
                          ? "bg-blue-50 font-medium text-blue-600"
                          : "text-slate-700 hover:bg-slate-50"
                      }`}
                    >
                      <Icon name={item.icon} />
                      <span className="flex-1">{item.label}</span>
                      <span
                        aria-hidden="true"
                        className={`h-1.5 w-1.5 rounded-full ${
                          item.status === "live"
                            ? "bg-emerald-500"
                            : item.status === "engine"
                              ? "bg-amber-400"
                              : "bg-slate-300"
                        }`}
                      />
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </nav>

      <div className="mt-6 border-t border-slate-200 px-2 pt-4 text-xs text-slate-500">
        <p className="flex flex-wrap items-center gap-x-3 gap-y-1">
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-emerald-500" /> Live</span>
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-amber-400" /> Engine only</span>
          <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-slate-300" /> Planned</span>
        </p>
        <p className="mt-2">v0.1.0 · research build</p>
        <p className="mt-0.5">Not certified engineering software.</p>
      </div>
    </aside>
  );
}
