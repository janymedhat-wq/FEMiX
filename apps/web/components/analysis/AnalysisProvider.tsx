"use client";

import { createContext, useCallback, useContext, useMemo, useState } from "react";
import type { ModelStats, PlaneModelDoc, SolveResponse, TemplateId } from "@femix/shared-types";
import { api, ApiRequestError } from "@/lib/api";

export type ModelSource = "example" | "import";

/** What the user last picked in the library / model form. Persists while the app is open. */
export interface Prefs {
  template?: TemplateId;
  materialId?: string;
}

interface State {
  model: PlaneModelDoc | null;
  stats: ModelStats | null;
  source: ModelSource | null;
  label: string | null;
  run: SolveResponse | null;
  solving: boolean;
  error: string | null;
}

interface AnalysisApi extends State {
  prefs: Prefs;
  /** Merge into the remembered selection (never clears the other field). */
  setPrefs: (p: Prefs) => void;
  setModel: (model: PlaneModelDoc, stats: ModelStats, source: ModelSource, label: string) => void;
  /** Solve the current model. Resolves true on success. */
  solve: () => Promise<boolean>;
}

const EMPTY: State = {
  model: null,
  stats: null,
  source: null,
  label: null,
  run: null,
  solving: false,
  error: null,
};

const Ctx = createContext<AnalysisApi | null>(null);

/**
 * In-memory workspace: the current model and its latest run.
 * Nothing is persisted yet (projects and storage arrive with the database), so a
 * page refresh clears it. Results always come from the API, never from this file.
 */
export function AnalysisProvider({ children }: { children: React.ReactNode }) {
  const [state, setState] = useState<State>(EMPTY);
  const [prefs, setPrefsState] = useState<Prefs>({});
  const setPrefs = useCallback((p: Prefs) => setPrefsState((cur) => ({ ...cur, ...p })), []);

  const setModel = useCallback<AnalysisApi["setModel"]>((model, stats, source, label) => {
    // a new model invalidates any previous run
    setState({ ...EMPTY, model, stats, source, label });
  }, []);

  const model = state.model;
  const solve = useCallback(async () => {
    if (!model) return false;
    setState((s) => ({ ...s, solving: true, error: null }));
    try {
      const run = await api.solvePlane(model);
      setState((s) => ({ ...s, run, solving: false }));
      return true;
    } catch (e) {
      const message = e instanceof ApiRequestError ? e.message : "Unexpected error while solving.";
      setState((s) => ({ ...s, run: null, solving: false, error: message }));
      return false;
    }
  }, [model]);

  const value = useMemo<AnalysisApi>(
    () => ({ ...state, prefs, setPrefs, setModel, solve }),
    [state, prefs, setPrefs, setModel, solve],
  );
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useAnalysis(): AnalysisApi {
  const v = useContext(Ctx);
  if (!v) throw new Error("useAnalysis must be used inside <AnalysisProvider>");
  return v;
}
