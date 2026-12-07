"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef } from "react";
import { ALL_ITEMS, NAV, STATUS_LABEL } from "@/lib/nav";
import { Icon } from "./Icon";

interface Props {
  collapsed: boolean;
  /** false during the first paint so a restored collapsed state does not animate on load */
  animate: boolean;
  onToggle: () => void;
}

/** The most specific (longest) matching href wins, so /projects/new does not also light up /projects. */
function activeHref(pathname: string): string | null {
  let best: string | null = null;
  for (const item of ALL_ITEMS) {
    const hit = pathname === item.href || pathname.startsWith(item.href + "/");
    if (hit && (best === null || item.href.length > best.length)) best = item.href;
  }
  return best;
}

const DOT: Record<string, string> = {
  live: "bg-emerald-500",
  engine: "bg-amber-400",
  planned: "bg-slate-300",
};

export function Sidebar({ collapsed, animate, onToggle }: Props) {
  const pathname = usePathname();
  const active = activeHref(pathname);
  const activeRef = useRef<HTMLAnchorElement | null>(null);

  // keep the current page visible when the nav list is scrollable
  useEffect(() => {
    activeRef.current?.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }, [active]);

  const motion = animate ? "motion-reduce:transition-none" : "";
  const fade = (on: boolean) =>
    `overflow-hidden whitespace-nowrap ${
      animate ? "transition-[max-width,opacity] duration-300 ease-out motion-reduce:transition-none" : ""
    } ${on ? "max-w-44 opacity-100" : "max-w-0 opacity-0"}`;

  return (
    <aside
      aria-label="Sidebar"
      className={`fixed inset-y-0 left-0 z-30 flex flex-col border-r border-slate-200 bg-white ${
        animate ? "transition-[width] duration-300 ease-out motion-reduce:transition-none" : ""
      } ${collapsed ? "w-[72px]" : "w-64"}`}
    >
      {/* header: always visible */}
      <div className="flex h-14 shrink-0 items-center px-4">
        <Link href="/" aria-label="FEMIX home" className="flex min-w-0 items-center gap-3 rounded-lg outline-none focus-visible:ring-2 focus-visible:ring-blue-500">
          <span className="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-slate-900 text-base font-bold text-white">
            <span data-logo-mark>
              F<span className="text-red-500">M</span>
            </span>
          </span>
          <span className={fade(!collapsed)}>
            <span className="block text-xl font-bold leading-5 tracking-tight">
              FE<span className="text-red-500">M</span>IX
            </span>
            <span className="block text-[11px] leading-4 text-slate-500">Simulate · Analyze · Engineer</span>
          </span>
        </Link>
      </div>

      {/* nav: the only part that scrolls */}
      <nav
        aria-label="Main"
        className="sidebar-scroll min-h-0 flex-1 scroll-smooth overflow-y-auto overscroll-contain px-3 py-2"
      >
        {NAV.map((group) => (
          <div key={group.title} className="mb-4">
            {collapsed ? (
              <div aria-hidden="true" className="mx-3 mb-2 h-px bg-slate-200" />
            ) : (
              <p className="px-3 pb-1.5 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                {group.title}
              </p>
            )}
            <ul className="flex flex-col gap-0.5">
              {group.items.map((item) => {
                const isActive = item.href === active;
                return (
                  <li key={item.href}>
                    <Link
                      href={item.href}
                      ref={isActive ? activeRef : undefined}
                      aria-current={isActive ? "page" : undefined}
                      title={`${item.label}: ${STATUS_LABEL[item.status]}`}
                      className={`group relative flex items-center rounded-lg px-3 py-1.5 text-sm outline-none transition-all duration-200 ease-out focus-visible:ring-2 focus-visible:ring-blue-500 motion-reduce:transition-none ${
                        collapsed ? "justify-center gap-0" : "gap-3"
                      } ${
                        isActive
                          ? "bg-blue-50 font-semibold text-blue-600"
                          : "text-slate-700 hover:translate-x-0.5 hover:bg-slate-100 hover:text-slate-900"
                      }`}
                    >
                      <span
                        aria-hidden="true"
                        className={`absolute -left-3 top-1/2 h-5 w-1 -translate-y-1/2 origin-center rounded-r bg-blue-600 transition-transform duration-300 motion-reduce:transition-none ${
                          isActive ? "scale-y-100" : "scale-y-0"
                        }`}
                      />
                      <Icon
                        name={item.icon}
                        className="transition-transform duration-200 ease-out group-hover:scale-110 motion-reduce:transition-none"
                      />
                      <span className={`flex-1 ${fade(!collapsed)}`}>{item.label}</span>
                      <span
                        aria-hidden="true"
                        className={`h-1.5 w-1.5 shrink-0 rounded-full transition-transform duration-200 group-hover:scale-150 motion-reduce:transition-none ${
                          DOT[item.status] ?? "bg-slate-300"
                        } ${collapsed ? "absolute right-2 top-2 ring-2 ring-white" : ""}`}
                      />
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </nav>

      {/* footer: always visible */}
      <div className="shrink-0 border-t border-slate-200 px-3 py-2">
        {!collapsed && (
          <div className="mb-2 px-1 text-xs text-slate-500 short:hidden">
            <p className="flex flex-wrap items-center gap-x-3 gap-y-1">
              <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-emerald-500" /> Live</span>
              <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-amber-400" /> Engine only</span>
              <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-slate-300" /> Planned</span>
            </p>
            <p className="mt-2">v0.1.0 · research build</p>
            <p className="mt-0.5">Not certified engineering software.</p>
          </div>
        )}
        <button
          type="button"
          onClick={onToggle}
          aria-expanded={!collapsed}
          aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
          title={collapsed ? "Expand sidebar" : "Collapse sidebar"}
          className={`group flex w-full items-center rounded-lg px-3 py-1.5 text-sm text-slate-600 outline-none transition-all duration-200 hover:bg-slate-100 hover:text-slate-900 focus-visible:ring-2 focus-visible:ring-blue-500 ${
            collapsed ? "justify-center gap-0" : "gap-3"
          } ${motion}`}
        >
          <svg
            viewBox="0 0 24 24"
            width={16}
            height={16}
            fill="none"
            stroke="currentColor"
            strokeWidth={1.8}
            strokeLinecap="round"
            strokeLinejoin="round"
            aria-hidden="true"
            className={`shrink-0 transition-transform duration-300 group-hover:-translate-x-0.5 motion-reduce:transition-none ${
              collapsed ? "rotate-180 group-hover:translate-x-0.5" : ""
            }`}
          >
            <path d="M15 6l-6 6 6 6" />
          </svg>
          <span className={fade(!collapsed)}>Collapse</span>
        </button>
      </div>
    </aside>
  );
}
