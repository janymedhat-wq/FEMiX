import { SUPPORTED_ASSUMPTIONS } from "@femix/shared-types";
import { Library } from "@/components/library/Library";
import { CurrentModelCard } from "@/components/workspace/CurrentModelCard";

const ELEMENT_LABEL = { bar_1d: "1D axial bar", cst_triangle: "2D CST triangle" } as const;

export default function Home() {
  const a = SUPPORTED_ASSUMPTIONS;
  const rows: [string, string][] = [
    ["Analysis", a.analysisType.replaceAll("_", " ")],
    ["Material", a.material.replaceAll("_", " ")],
    ["Deformation", a.deformation.replaceAll("_", " ")],
    ["Elements", a.elements.map((e) => ELEMENT_LABEL[e]).join(", ")],
    ["2D formulations", a.planeConditions.map((c) => c.replaceAll("_", " ")).join(", ")],
    ["Internal units", `${a.internalUnits.length}, ${a.internalUnits.force}, ${a.internalUnits.stress}`],
  ];
  return (
    <div className="mx-auto max-w-6xl px-8 py-8">
      <header className="border-b border-slate-200 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight">Workspace</h1>
        <p className="mt-1 text-sm text-slate-500">
          Finite element modeling for linear static structural analysis.
        </p>
      </header>

      <div className="mt-6 grid gap-5 lg:grid-cols-[1fr_18rem]">
        <CurrentModelCard />
        <aside className="self-start rounded-xl border border-slate-200 p-5 text-sm">
          <h2 className="font-semibold">Supported assumptions</h2>
          <dl className="mt-3 space-y-3 text-slate-600">
            {rows.map(([k, v]) => (
              <div key={k}>
                <dt className="text-xs uppercase text-slate-400">{k}</dt>
                <dd>{v}</dd>
              </div>
            ))}
          </dl>
        </aside>
      </div>

      <div className="mt-10">
        <Library />
      </div>
    </div>
  );
}
