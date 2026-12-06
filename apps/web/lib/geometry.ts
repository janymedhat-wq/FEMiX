export interface ViewBox {
  width: number;
  height: number;
  /** model (x, y) -> svg (sx, sy), +y pointing up */
  project: (x: number, y: number) => [number, number];
}

/** Fit a node cloud into an SVG of fixed width, choosing the height from the aspect ratio. */
export function fitView(nodes: number[][], width = 900, pad = 24, minHeight = 140, maxHeight = 520): ViewBox {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const n of nodes) {
    const x = n[0] ?? 0;
    const y = n[1] ?? 0;
    if (x < x0) x0 = x;
    if (x > x1) x1 = x;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
  }
  if (!Number.isFinite(x0)) {
    return { width, height: minHeight, project: (x, y) => [x, y] };
  }
  const dx = Math.max(x1 - x0, 1e-12);
  const dy = Math.max(y1 - y0, 1e-12);
  let scale = (width - 2 * pad) / dx;
  let height = dy * scale + 2 * pad;
  if (height > maxHeight) {
    height = maxHeight;
    scale = (maxHeight - 2 * pad) / dy;
  }
  height = Math.max(height, minHeight);
  const ox = (width - dx * scale) / 2;
  const oy = (height - dy * scale) / 2;
  return {
    width,
    height,
    project: (x, y) => [ox + (x - x0) * scale, height - oy - (y - y0) * scale],
  };
}
