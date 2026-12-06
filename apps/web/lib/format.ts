function trim(x: number, digits: number): string {
  if (x === 0 || !Number.isFinite(x)) return String(x === 0 ? 0 : x);
  const s = Number(x.toPrecision(digits)).toString();
  return s;
}

export function fmtStress(pa: number, digits = 4): string {
  const a = Math.abs(pa);
  if (a >= 1e9) return `${trim(pa / 1e9, digits)} GPa`;
  if (a >= 1e6) return `${trim(pa / 1e6, digits)} MPa`;
  if (a >= 1e3) return `${trim(pa / 1e3, digits)} kPa`;
  return `${trim(pa, digits)} Pa`;
}

export function fmtLength(m: number, digits = 4): string {
  const a = Math.abs(m);
  if (a === 0) return "0 m";
  if (a >= 1) return `${trim(m, digits)} m`;
  if (a >= 1e-5) return `${trim(m * 1e3, digits)} mm`;   // structural deflections read in mm down to 0.01 mm
  return `${trim(m * 1e6, digits)} \u00b5m`;
}

export function fmtForce(n: number, digits = 4): string {
  return Math.abs(n) >= 1e3 ? `${trim(n / 1e3, digits)} kN` : `${trim(n, digits)} N`;
}

export function fmtSci(x: number, digits = 1): string {
  return x === 0 ? "0" : x.toExponential(digits);
}

export function fmtSeconds(s: number): string {
  return s < 1 ? `${Math.round(s * 1000)} ms` : `${s.toFixed(2)} s`;
}
