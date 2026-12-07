"use client";

import Link from "next/link";
import type { ElementEntry, LoadEntry, MaterialEntry, TemplateEntry } from "@/lib/library";
import { StatusBadge } from "@/components/layout/StatusBadge";
import { useAnalysis } from "@/components/analysis/AnalysisProvider";

const card =
  "flex flex-col rounded-xl border border-slate-200 p-4 transition-all duration-200 hover:-translate-y-0.5 hover:border-slate-300 hover:shadow-sm motion-reduce:transition-none motion-reduce:hover:translate-y-0";

const chip = "rounded-md bg-slate-100 px-2 py-0.5 text-xs text-slate-600";

function Bullets({ items, tone }: { items: string[]; tone: "good" | "limit" }) {
  if (items.length === 0) return null;
  return (
    <ul className="mt-2 space-y-1 text-xs text-slate-600">
      {items.map((t) => (
        <li key={t} className="flex gap-2">
          <span className={`mt-1.5 h-1 w-1 shrink-0 rounded-full ${tone === "good" ? "bg-emerald-500" : "bg-amber-500"}`} />
          <span>{t}</span>
        </li>
      ))}
    </ul>
  );
}

export function TemplateCard({ t }: { t: TemplateEntry }) {
  const { setPrefs } = useAnalysis();
  const templateId = t.templateId;
  return (
    <article className={card} aria-label={t.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{t.name}</h3>
        <StatusBadge status={t.status} />
      </div>
      <p className="mt-2 text-sm text-slate-600">{t.summary}</p>
      <div className="mt-2 flex flex-wrap gap-1.5">
        {t.tags.map((g) => (
          <span key={g} className={chip}>{g}</span>
        ))}
      </div>
      <p className="mt-3 text-xs text-slate-500"><b className="font-semibold text-slate-600">Expect:</b> {t.expect}</p>
      <div className="mt-auto pt-4">
        {templateId ? (
          <Link
            href="/run"
            onClick={() => setPrefs({ template: templateId })}
            className="inline-block rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition-colors hover:bg-slate-700"
          >
            Open in Run
          </Link>
        ) : (
          <span className="inline-block cursor-not-allowed rounded-lg border border-slate-200 px-3 py-1.5 text-sm text-slate-400" aria-disabled="true">
            Not available in the web yet
          </span>
        )}
      </div>
    </article>
  );
}

export function MaterialCard({ m }: { m: MaterialEntry }) {
  const { setPrefs } = useAnalysis();
  const rows: [string, string][] = [
    ["E", `${m.E_GPa} GPa`],
    ["\u03bd", String(m.nu)],
    ["\u03c1", `${m.density} kg/m\u00b3`],
    ["\u03c3y", m.yield_MPa === null ? "n/a" : `${m.yield_MPa} MPa`],
  ];
  return (
    <article className={card} aria-label={m.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{m.name}</h3>
        <span className={chip}>{m.category}</span>
      </div>
      <dl className="mt-3 grid grid-cols-2 gap-x-4 gap-y-1 text-sm">
        {rows.map(([k, v]) => (
          <div key={k} className="flex justify-between gap-2">
            <dt className="text-slate-400">{k}</dt>
            <dd className="tabular-nums text-slate-700">{v}</dd>
          </div>
        ))}
      </dl>
      <p className="mt-3 text-xs text-slate-500">{m.note}</p>
      <div className="mt-auto pt-4">
        <Link
          href="/run"
          onClick={() => setPrefs({ materialId: m.id })}
          className="inline-block rounded-lg border border-slate-300 px-3 py-1.5 text-sm font-medium transition-colors hover:bg-slate-50"
        >
          Use in model
        </Link>
      </div>
    </article>
  );
}

export function ElementCard({ e }: { e: ElementEntry }) {
  return (
    <article className={card} aria-label={e.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{e.name}</h3>
        <StatusBadge status={e.status} />
      </div>
      <div className="mt-2 flex flex-wrap gap-1.5">
        <span className={chip}>{e.dimension}</span>
        <span className={chip}>{e.nodes} nodes</span>
        <span className={chip}>{e.dofs}</span>
      </div>
      <p className="mt-3 text-sm text-slate-600">{e.summary}</p>
      <Bullets items={e.strengths} tone="good" />
      <Bullets items={e.limits} tone="limit" />
    </article>
  );
}

export function LoadCard({ l }: { l: LoadEntry }) {
  return (
    <article className={card} aria-label={l.name}>
      <div className="flex items-start justify-between gap-3">
        <h3 className="text-sm font-semibold">{l.name}</h3>
        <StatusBadge status={l.status} />
      </div>
      <div className="mt-2">
        <span className={chip}>{l.kind}</span>
      </div>
      <p className="mt-3 text-sm text-slate-600">{l.description}</p>
    </article>
  );
}
