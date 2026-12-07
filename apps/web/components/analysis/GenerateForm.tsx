"use client";

import { useState } from "react";
import type { FormEvent } from "react";
import type { CantileverParams, PlaneCondition, TemplateId, TensionPlateParams } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { MATERIALS, materialById, templateById } from "@/lib/library";
import { useAnalysis } from "./AnalysisProvider";
import type { Prefs } from "./AnalysisProvider";

const input =
  "mt-1 w-full rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500";
const select = "mt-1 w-full rounded-lg border border-slate-300 bg-white px-2 py-1.5 text-sm";

interface FormState {
  template: TemplateId;
  materialId: string; // library id, or "custom"
  length: string;
  height: string;
  thickness: string;
  lengthUnit: string;
  E: string;
  stressUnit: string;
  nu: string;
  force: string;
  forceUnit: string;
  traction: string;
  tractionUnit: string;
  nx: string;
  ny: string;
  condition: PlaneCondition;
}

type Geometry = Pick<FormState, "length" | "height" | "thickness" | "lengthUnit" | "nx" | "ny">;

const GEOMETRY: Record<TemplateId, Geometry> = {
  cantilever: { length: "10", height: "1", thickness: "0.1", lengthUnit: "m", nx: "80", ny: "8" },
  "tension-plate": { length: "2", height: "1", thickness: "0.01", lengthUnit: "m", nx: "20", ny: "10" },
};

const TEMPLATE_LABEL: Record<TemplateId, string> = {
  cantilever: "Cantilever plate",
  "tension-plate": "Plate in tension",
};

const STEEL = materialById("structural-steel");

const INITIAL: FormState = {
  template: "cantilever",
  materialId: "structural-steel",
  ...GEOMETRY.cantilever,
  E: String(STEEL?.E_GPa ?? 200),
  stressUnit: "GPa",
  nu: String(STEEL?.nu ?? 0.3),
  force: "-1000",
  forceUnit: "N",
  traction: "100",
  tractionUnit: "MPa",
  condition: "plane_stress",
};

/** Start from what the user last picked (library or this form), falling back to defaults. */
function initialFrom(prefs: Prefs): FormState {
  let s = INITIAL;
  if (prefs.template) s = { ...s, template: prefs.template, ...GEOMETRY[prefs.template] };
  const m = prefs.materialId ? materialById(prefs.materialId) : undefined;
  if (m) s = { ...s, materialId: m.id, E: String(m.E_GPa), nu: String(m.nu), stressUnit: "GPa" };
  return s;
}

function toNumber(s: string): number {
  return Number(s.trim().replace(",", "."));
}

export function GenerateForm() {
  const { setModel, prefs, setPrefs } = useAnalysis();
  const [f, setF] = useState<FormState>(() => initialFrom(prefs));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = <K extends keyof FormState>(k: K, v: FormState[K]) => setF((s) => ({ ...s, [k]: v }));

  function chooseTemplate(t: TemplateId) {
    setF((s) => ({ ...s, template: t, ...GEOMETRY[t] }));
    setPrefs({ template: t });
    setError(null);
  }

  function chooseMaterial(id: string) {
    const m = materialById(id);
    if (!m) {
      set("materialId", "custom");
      return;
    }
    setF((s) => ({ ...s, materialId: m.id, E: String(m.E_GPa), nu: String(m.nu), stressUnit: "GPa" }));
    setPrefs({ materialId: m.id });
  }

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    const loadValue = f.template === "cantilever" ? f.force : f.traction;
    const nums = [f.length, f.height, f.thickness, f.E, f.nu, loadValue, f.nx, f.ny].map(toNumber);
    if (nums.some((n) => !Number.isFinite(n))) {
      setError("Every field must be a number.");
      return;
    }
    const [length, height, thickness, E, nu, load, nx, ny] = nums as [
      number, number, number, number, number, number, number, number,
    ];
    if (!Number.isInteger(nx) || !Number.isInteger(ny)) {
      setError("Mesh divisions must be whole numbers.");
      return;
    }
    const common = {
      length: { value: length, unit: f.lengthUnit },
      height: { value: height, unit: f.lengthUnit },
      thickness: { value: thickness, unit: f.lengthUnit },
      E: { value: E, unit: f.stressUnit },
      nu,
      nx,
      ny,
      condition: f.condition,
    };
    setBusy(true);
    setError(null);
    try {
      const r =
        f.template === "cantilever"
          ? await api.createCantilever({ ...common, tip_force: { value: load, unit: f.forceUnit } } satisfies CantileverParams)
          : await api.createTensionPlate({ ...common, traction: { value: load, unit: f.tractionUnit } } satisfies TensionPlateParams);
      const mat = materialById(f.materialId)?.name ?? "custom material";
      setModel(r.model, r.stats, "example", `${TEMPLATE_LABEL[f.template]} \u00b7 ${mat}`);
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not generate the model.");
    } finally {
      setBusy(false);
    }
  }

  const tpl = templateById(f.template);
  const isCantilever = f.template === "cantilever";

  return (
    <form onSubmit={onSubmit} className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Model from template</h2>
      <div className="mt-3 inline-flex rounded-lg border border-slate-300 p-0.5" role="group" aria-label="Template">
        {(Object.keys(TEMPLATE_LABEL) as TemplateId[]).map((t) => (
          <button
            key={t}
            type="button"
            onClick={() => chooseTemplate(t)}
            aria-pressed={f.template === t}
            className={`rounded-md px-3 py-1.5 text-sm transition-colors ${
              f.template === t ? "bg-slate-900 text-white" : "text-slate-700 hover:bg-slate-100"
            }`}
          >
            {TEMPLATE_LABEL[t]}
          </button>
        ))}
      </div>
      {tpl && <p className="mt-2 text-xs text-slate-500">{tpl.summary} {tpl.expect}</p>}

      <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
        <label className="col-span-2 text-xs text-slate-500">Material preset
          <select className={select} value={f.materialId} onChange={(e) => chooseMaterial(e.target.value)} aria-label="Material preset">
            {MATERIALS.map((m) => (
              <option key={m.id} value={m.id}>{m.name}</option>
            ))}
            <option value="custom">Custom</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Young&apos;s modulus E
          <input className={input} value={f.E} aria-label="Young's modulus" onChange={(e) => setF((s) => ({ ...s, E: e.target.value, materialId: "custom" }))} />
        </label>
        <label className="text-xs text-slate-500">Stress unit
          <select className={select} value={f.stressUnit} onChange={(e) => set("stressUnit", e.target.value)}>
            <option value="GPa">GPa</option>
            <option value="MPa">MPa</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Poisson&apos;s ratio {"\u03bd"}
          <input className={input} value={f.nu} aria-label="Poisson's ratio" onChange={(e) => setF((s) => ({ ...s, nu: e.target.value, materialId: "custom" }))} />
        </label>
        <label className="text-xs text-slate-500">Formulation
          <select className={select} value={f.condition} onChange={(e) => set("condition", e.target.value as PlaneCondition)}>
            <option value="plane_stress">Plane stress</option>
            <option value="plane_strain">Plane strain</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Length
          <input className={input} value={f.length} aria-label="Length" onChange={(e) => set("length", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Height
          <input className={input} value={f.height} aria-label="Height" onChange={(e) => set("height", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Thickness
          <input className={input} value={f.thickness} aria-label="Thickness" onChange={(e) => set("thickness", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Length unit
          <select className={select} value={f.lengthUnit} onChange={(e) => set("lengthUnit", e.target.value)}>
            <option value="m">m</option>
            <option value="mm">mm</option>
          </select>
        </label>
        {isCantilever ? (
          <>
            <label className="text-xs text-slate-500">Tip force (+y up)
              <input className={input} value={f.force} aria-label="Tip force" onChange={(e) => set("force", e.target.value)} />
            </label>
            <label className="text-xs text-slate-500">Force unit
              <select className={select} value={f.forceUnit} onChange={(e) => set("forceUnit", e.target.value)}>
                <option value="N">N</option>
                <option value="kN">kN</option>
              </select>
            </label>
          </>
        ) : (
          <>
            <label className="text-xs text-slate-500">Edge traction (+x pulls)
              <input className={input} value={f.traction} aria-label="Edge traction" onChange={(e) => set("traction", e.target.value)} />
            </label>
            <label className="text-xs text-slate-500">Traction unit
              <select className={select} value={f.tractionUnit} onChange={(e) => set("tractionUnit", e.target.value)}>
                <option value="MPa">MPa</option>
                <option value="kPa">kPa</option>
                <option value="GPa">GPa</option>
              </select>
            </label>
          </>
        )}
        <label className="text-xs text-slate-500">Divisions along length
          <input className={input} value={f.nx} aria-label="Divisions along length" onChange={(e) => set("nx", e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Divisions through height
          <input className={input} value={f.ny} aria-label="Divisions through height" onChange={(e) => set("ny", e.target.value)} />
        </label>
      </div>
      {error && <p className="mt-3 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
      <button
        type="submit"
        disabled={busy}
        className="mt-4 rounded-lg border border-slate-300 px-4 py-2 text-sm font-medium hover:bg-slate-50 disabled:opacity-50"
      >
        {busy ? "Generating..." : "Generate model"}
      </button>
    </form>
  );
}
