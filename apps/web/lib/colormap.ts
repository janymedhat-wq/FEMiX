/** Blue -> cyan -> green -> yellow -> red, like a classic FEA contour legend. */
const STOPS: [number, [number, number, number]][] = [
  [0.0, [37, 52, 255]],
  [0.25, [0, 200, 255]],
  [0.5, [60, 220, 90]],
  [0.75, [255, 230, 40]],
  [1.0, [235, 40, 30]],
];

export function colorAt(t: number): string {
  const x = Math.min(1, Math.max(0, Number.isFinite(t) ? t : 0));
  for (let i = 1; i < STOPS.length; i++) {
    const hi = STOPS[i];
    const lo = STOPS[i - 1];
    if (!hi || !lo) continue;
    if (x <= hi[0]) {
      const f = (x - lo[0]) / (hi[0] - lo[0]);
      const c = lo[1].map((v, k) => Math.round(v + f * ((hi[1][k] ?? v) - v)));
      return `rgb(${c[0]},${c[1]},${c[2]})`;
    }
  }
  return "rgb(235,40,30)";
}

/** Spreads below this fraction of the field's magnitude are floating-point noise, not variation. */
export const UNIFORM_TOLERANCE = 1e-6;

export function isUniform(min: number, max: number): boolean {
  const scale = Math.max(Math.abs(min), Math.abs(max));
  return !(max - min > UNIFORM_TOLERANCE * scale);
}

/** Map a value into [0,1]. A (numerically) uniform field maps to the middle of the scale. */
export function normalize(v: number, min: number, max: number): number {
  if (isUniform(min, max)) return 0.5;
  return (v - min) / (max - min);
}

export function gradientCss(direction: "to right" | "to top" = "to right"): string {
  const parts = STOPS.map(([t]) => `${colorAt(t)} ${Math.round(t * 100)}%`);
  return `linear-gradient(${direction}, ${parts.join(", ")})`;
}

export function range(values: number[]): [number, number] {
  let lo = Infinity;
  let hi = -Infinity;
  for (const v of values) {
    if (v < lo) lo = v;
    if (v > hi) hi = v;
  }
  return Number.isFinite(lo) ? [lo, hi] : [0, 0];
}
