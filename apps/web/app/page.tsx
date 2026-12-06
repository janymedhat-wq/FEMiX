import Link from "next/link";
import { SUPPORTED_ASSUMPTIONS } from "@femix/shared-types";
import { StatusBadge } from "@/components/layout/StatusBadge";
import { Icon } from "@/components/layout/Icon";
import { NAV } from "@/lib/nav";

const ELEMENT_LABEL = { bar_1d: "1D axial bar", cst_triangle: "2D CST triangle" } as const;

export default function Home() {
  const a = SUPPORTED_ASSUMPTIONS;
  return (
    <div className="mx-auto max-w-6xl px-8 py-8">
      <header className="border-b border-slate-200 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight">Workspace</h1>
        <p className="mt-1 text-sm text-slate-500">
          Finite element modeling for linear static structural analysis.
        </p>
      </header>

      <div className="mt-6 flex gap-6">
        <div className="flex-1 space-y-7">
          {NAV.map((group) => (
            <section key={group.title}>
              <h2 className="text-xs font-medium uppercase tracking-wider text-slate-400">
                {group.title}
              </h2>
              <div className="mt-3 grid gap-3 sm:grid-cols-2">
                {group.items.map((item) => (
                  <Link
                    key={item.href}
                    href={item.href}
                    className="rounded-xl border border-slate-200 p-4 transition-colors hover:border-slate-300 hover:bg-slate-50"
                  >
                    <div className="flex items-center justify-between">
                      <span className="flex items-center gap-2 text-sm font-medium">
                        <Icon name={item.icon} /> {item.label}
                      </span>
                      <StatusBadge status={item.status} />
                    </div>
                    <p className="mt-2 text-sm text-slate-500">{item.summary}</p>
                  </Link>
                ))}
              </div>
            </section>
          ))}
        </div>

        <aside className="hidden w-72 shrink-0 self-start rounded-xl border border-slate-200 p-5 text-sm lg:block">
          <h2 className="font-semibold">Supported assumptions</h2>
          <dl className="mt-3 space-y-3 text-slate-600">
            <div>
              <dt className="text-xs uppercase text-slate-400">Analysis</dt>
              <dd>{a.analysisType.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Material</dt>
              <dd>{a.material.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Deformation</dt>
              <dd>{a.deformation.replaceAll("_", " ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Elements</dt>
              <dd>{a.elements.map((e) => ELEMENT_LABEL[e]).join(", ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">2D formulations</dt>
              <dd>{a.planeConditions.map((c) => c.replaceAll("_", " ")).join(", ")}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase text-slate-400">Internal units</dt>
              <dd>
                {a.internalUnits.length}, {a.internalUnits.force}, {a.internalUnits.stress}
              </dd>
            </div>
          </dl>
        </aside>
      </div>
    </div>
  );
}
