"""Explicit unit handling. The solver only ever sees SI (m, N, Pa, m^2)."""
from __future__ import annotations

_TO_SI = {
    "length": {"m": 1.0, "cm": 1e-2, "mm": 1e-3},
    "area": {"m2": 1.0, "cm2": 1e-4, "mm2": 1e-6},
    "force": {"N": 1.0, "kN": 1e3, "MN": 1e6},
    "stress": {"Pa": 1.0, "kPa": 1e3, "MPa": 1e6, "GPa": 1e9},
}


class UnitError(ValueError):
    pass


def to_si(quantity: str, value: float, unit: str) -> float:
    """Convert `value` given in `unit` to SI for the given quantity kind."""
    try:
        return float(value) * _TO_SI[quantity][unit]
    except KeyError:
        known = sorted(_TO_SI.get(quantity, {}))
        raise UnitError(
            f"Unsupported {quantity} unit {unit!r}. Supported: {known}"
        ) from None
