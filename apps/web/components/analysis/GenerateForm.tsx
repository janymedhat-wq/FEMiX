"use client";

import { useState } from "react";
import type { FormEvent } from "react";
import type { CantileverParams, PlaneCondition } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { useAnalysis } from "./AnalysisProvider";

const input =
  "mt-1 w-full rounded-lg border border-slate-300 px-3 py-1.5 text-sm outline-none focus:border-blue-500";
const select = "mt-1 w-full rounded-lg border border-slate-300 bg-white px-2 py-1.5 text-sm";

function toNumber(s: string): number {
  return Number(s.trim().replace(",", "."));
}

export function GenerateForm() {
  const { setModel } = useAnalysis();
  const [f, setF] = useState({
    length: "10", height: "1", thickness: "0.1", lengthUnit: "m",
    E: "200", stressUnit: "GPa", nu: "0.3",
    force: "-1000", forceUnit: "N",
    nx: "80", ny: "8", condition: "plane_stress" as PlaneCondition,
  });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = (k: keyof typeof f) => (v: string) => setF((s) => ({ ...s, [k]: v }));

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    const nums = [f.length, f.height, f.thickness, f.E, f.nu, f.force, f.nx, f.ny].map(toNumber);
    if (nums.some((n) => !Number.isFinite(n))) {
      setError("Every field must be a number.");
      return;
    }
    const [length, height, thickness, E, nu, force, nx, ny] = nums as [
      number, number, number, number, number, number, number, number,
    ];
    if (!Number.isInteger(nx) || !Number.isInteger(ny)) {
      setError("Mesh divisions must be whole numbers.");
      return;
    }
    const params: CantileverParams = {
      length: { value: length, unit: f.lengthUnit },
      height: { value: height, unit: f.lengthUnit },
      thickness: { value: thickness, unit: f.lengthUnit },
      E: { value: E, unit: f.stressUnit },
      nu,
      nx,
      ny,
      tip_force: { value: force, unit: f.forceUnit },
      condition: f.condition,
    };
    setBusy(true);
    setError(null);
    try {
      const r = await api.createCantilever(params);
      setModel(r.model, r.stats, "example", "Cantilever");
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not generate the model.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={onSubmit} className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">Cantilever example</h2>
      <p className="mt-1 text-xs text-slate-500">
        Left edge clamped, vertical force shared over the right edge. CST needs fine meshes in bending.
      </p>
      <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
        <label className="text-xs text-slate-500">Length
          <input className={input} value={f.length} onChange={(e) => set("length")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Height
          <input className={input} value={f.height} onChange={(e) => set("height")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Thickness
          <input className={input} value={f.thickness} onChange={(e) => set("thickness")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Length unit
          <select className={select} value={f.lengthUnit} onChange={(e) => set("lengthUnit")(e.target.value)}>
            <option value="m">m</option>
            <option value="mm">mm</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Young&apos;s modulus E
          <input className={input} value={f.E} onChange={(e) => set("E")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Stress unit
          <select className={select} value={f.stressUnit} onChange={(e) => set("stressUnit")(e.target.value)}>
            <option value="GPa">GPa</option>
            <option value="MPa">MPa</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Poisson&apos;s ratio {"\u03bd"}
          <input className={input} value={f.nu} onChange={(e) => set("nu")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Formulation
          <select className={select} value={f.condition} onChange={(e) => set("condition")(e.target.value)}>
            <option value="plane_stress">Plane stress</option>
            <option value="plane_strain">Plane strain</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Tip force (+y up)
          <input className={input} value={f.force} onChange={(e) => set("force")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Force unit
          <select className={select} value={f.forceUnit} onChange={(e) => set("forceUnit")(e.target.value)}>
            <option value="N">N</option>
            <option value="kN">kN</option>
          </select>
        </label>
        <label className="text-xs text-slate-500">Divisions along length
          <input className={input} value={f.nx} onChange={(e) => set("nx")(e.target.value)} />
        </label>
        <label className="text-xs text-slate-500">Divisions through height
          <input className={input} value={f.ny} onChange={(e) => set("ny")(e.target.value)} />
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
