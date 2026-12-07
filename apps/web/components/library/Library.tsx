"use client";

import { useState } from "react";
import {
  ELEMENTS, LOADS, MATERIALS, MATERIALS_DISCLAIMER, TEMPLATES, matches,
} from "@/lib/library";
import { ElementCard, LoadCard, MaterialCard, TemplateCard } from "./Cards";

type Tab = "templates" | "materials" | "elements" | "loads";

const TABS: { id: Tab; label: string }[] = [
  { id: "templates", label: "Templates" },
  { id: "materials", label: "Materials" },
  { id: "elements", label: "Elements" },
  { id: "loads", label: "Loads & Supports" },
];

export function Library() {
  const [tab, setTab] = useState<Tab>("templates");
  const [q, setQ] = useState("");

  const templates = TEMPLATES.filter((t) => matches(q, [t.name, t.id, t.summary, ...t.tags]));
  const materials = MATERIALS.filter((m) => matches(q, [m.name, m.id, m.category, m.note]));
  const elements = ELEMENTS.filter((e) => matches(q, [e.name, e.id, e.dimension, e.summary]));
  const loads = LOADS.filter((l) => matches(q, [l.name, l.id, l.kind, l.description]));
  const count: Record<Tab, number> = {
    templates: templates.length, materials: materials.length, elements: elements.length, loads: loads.length,
  };

  const empty = (
    <p className="col-span-full rounded-xl border border-dashed border-slate-300 p-8 text-center text-sm text-slate-500">
      Nothing matches &ldquo;{q}&rdquo;.
    </p>
  );

  return (
    <section id="library" className="scroll-mt-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h2 className="text-lg font-semibold tracking-tight">Library</h2>
          <p className="text-sm text-slate-500">Templates, materials, elements, loads and supports.</p>
        </div>
        <input
          type="search"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          placeholder="Search the library"
          aria-label="Search the library"
          className="w-64 rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500"
        />
      </div>

      <div role="tablist" aria-label="Library sections" className="mt-4 flex gap-1 border-b border-slate-200">
        {TABS.map((t) => (
          <button
            key={t.id}
            role="tab"
            aria-selected={tab === t.id}
            onClick={() => setTab(t.id)}
            className={`-mb-px border-b-2 px-3 py-2 text-sm transition-colors ${
              tab === t.id
                ? "border-slate-900 font-semibold text-slate-900"
                : "border-transparent text-slate-500 hover:text-slate-800"
            }`}
          >
            {t.label} <span className="ml-1 text-xs text-slate-400">{count[t.id]}</span>
          </button>
        ))}
      </div>

      {tab === "materials" && <p className="mt-3 text-xs text-slate-500">{MATERIALS_DISCLAIMER}</p>}

      <div role="tabpanel" className="mt-4 grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {tab === "templates" && (templates.length ? templates.map((t) => <TemplateCard key={t.id} t={t} />) : empty)}
        {tab === "materials" && (materials.length ? materials.map((m) => <MaterialCard key={m.id} m={m} />) : empty)}
        {tab === "elements" && (elements.length ? elements.map((e) => <ElementCard key={e.id} e={e} />) : empty)}
        {tab === "loads" && (loads.length ? loads.map((l) => <LoadCard key={l.id} l={l} />) : empty)}
      </div>
    </section>
  );
}
