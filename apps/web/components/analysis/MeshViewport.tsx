import { colorAt, gradientCss, isUniform, normalize, range } from "@/lib/colormap";
import { fmtStress } from "@/lib/format";
import { fitView } from "@/lib/geometry";

interface Props {
  nodes: number[][];
  elements: number[][];
  /** One value per element (Pa). Omit to draw the bare mesh. */
  values?: number[];
  label?: string;
}

/** Presentational 2D viewport: triangles coloured by an element field. No hooks, no state. */
export function MeshViewport({ nodes, elements, values, label }: Props) {
  const view = fitView(nodes);
  const [lo, hi] = values ? range(values) : [0, 0];
  const dense = elements.length > 4000;
  const uniform = values ? isUniform(lo, hi) : false;

  const polygons = elements.map((tri, e) => {
    const pts = tri
      .map((i) => {
        const n = nodes[i];
        const [sx, sy] = view.project(n?.[0] ?? 0, n?.[1] ?? 0);
        return `${sx.toFixed(2)},${sy.toFixed(2)}`;
      })
      .join(" ");
    const v = values?.[e];
    const fill = v === undefined ? "#e2e8f0" : colorAt(normalize(v, lo, hi));
    return (
      <polygon
        key={e}
        points={pts}
        fill={fill}
        stroke={dense && v !== undefined ? fill : "rgba(15,23,42,0.35)"}
        strokeWidth={0.4}
        strokeLinejoin="round"
      />
    );
  });

  return (
    <figure className="m-0">
      <svg
        viewBox={`0 0 ${view.width} ${view.height}`}
        role="img"
        aria-label={label ? `Mesh coloured by ${label}` : "Mesh"}
        style={{ width: "100%", height: "auto", display: "block" }}
      >
        {polygons}
      </svg>
      {values && (
        <figcaption className="mt-3">
          <div className="h-3 w-full rounded" style={{ background: gradientCss("to right") }} />
          <div className="mt-1 flex justify-between text-xs text-slate-600">
            <span>{fmtStress(lo)}</span>
            <span className="text-slate-500">{uniform ? `${label} \u00b7 uniform` : label}</span>
            <span>{fmtStress(hi)}</span>
          </div>
          <p className="mt-1 text-xs text-slate-400">
            Element values, constant per element and not averaged (CST).
          </p>
        </figcaption>
      )}
    </figure>
  );
}
