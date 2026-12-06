"use client";

import { useState } from "react";
import type { ChangeEvent } from "react";
import Link from "next/link";
import type { PlaneModelDoc, ValidateResponse } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";
import { useAnalysis } from "./AnalysisProvider";

const MAX_BYTES = 20 * 1024 * 1024;

export function ImportPanel() {
  const { setModel, label } = useAnalysis();
  const [picked, setPicked] = useState<{ name: string; doc: unknown; res: ValidateResponse } | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loaded, setLoaded] = useState(false);

  async function onFile(e: ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setError(null);
    setPicked(null);
    setLoaded(false);
    if (file.size > MAX_BYTES) {
      setError("File is larger than 20 MB.");
      return;
    }
    let doc: unknown;
    try {
      doc = JSON.parse(await file.text());
    } catch {
      setError("That file is not valid JSON.");
      return;
    }
    try {
      setPicked({ name: file.name, doc, res: await api.validateModel(doc) });
    } catch (err) {
      setError(err instanceof ApiRequestError ? err.message : "Could not validate the file.");
    }
  }

  function useModel() {
    if (!picked?.res.valid || !picked.res.stats) return;
    setModel(picked.doc as PlaneModelDoc, picked.res.stats, "import", picked.name);
    setLoaded(true);
  }

  return (
    <section className="rounded-xl border border-slate-200 p-5">
      <h2 className="text-sm font-semibold">FEMIX plane model (.json)</h2>
      <p className="mt-1 text-xs text-slate-500">
        Schema <code>femix.plane_model</code> v1.0, SI units only. Files in other units are rejected,
        never converted silently. The file is validated by the API before it is accepted.
      </p>
      <input
        type="file"
        accept=".json,application/json"
        onChange={onFile}
        className="mt-4 block w-full text-sm text-slate-600 file:mr-3 file:rounded-lg file:border-0 file:bg-slate-900 file:px-3 file:py-1.5 file:text-sm file:text-white"
      />
      {error && <p className="mt-3 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
      {picked && (
        <div className="mt-4 text-sm">
          {picked.res.valid && picked.res.stats ? (
            <div className="rounded-lg bg-emerald-50 px-3 py-2 text-emerald-800">
              <p className="font-medium">{picked.name} is a valid model.</p>
              <p className="mt-1 text-xs">
                {picked.res.stats.n_nodes} nodes, {picked.res.stats.n_elements} triangles,{" "}
                {picked.res.stats.condition.replace("_", " ")}.
              </p>
            </div>
          ) : (
            <div className="rounded-lg bg-red-50 px-3 py-2 text-red-800">
              <p className="font-medium">{picked.name} was rejected.</p>
              <ul className="mt-1 list-disc pl-5 text-xs">
                {picked.res.errors.map((m) => (
                  <li key={m}>{m}</li>
                ))}
              </ul>
            </div>
          )}
          {picked.res.valid && (
            <button
              onClick={useModel}
              className="mt-3 rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white"
            >
              Use this model
            </button>
          )}
        </div>
      )}
      {loaded && (
        <p className="mt-3 text-sm text-slate-600">
          Loaded {label}. Continue to{" "}
          <Link href="/run" className="font-medium text-blue-600 underline">
            Run Analysis
          </Link>
          .
        </p>
      )}
    </section>
  );
}
