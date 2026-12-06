"""Convenience constructors that accept explicit units."""
from __future__ import annotations

import numpy as np

from femix.units import to_si
from .model import BarModel


def uniform_bar(
    length: tuple[float, str],
    area: tuple[float, str],
    E: tuple[float, str],
    n_elements: int = 1,
    fixed_left: bool = True,
    tip_load: tuple[float, str] | None = None,
) -> BarModel:
    """Uniform bar from x=0 to x=length. Inputs are (value, unit) pairs."""
    if n_elements < 1:
        raise ValueError("n_elements must be >= 1")
    L = to_si("length", *length)
    x = np.linspace(0.0, L, n_elements + 1)
    conn = np.column_stack([np.arange(n_elements), np.arange(1, n_elements + 1)])
    return BarModel(
        x=x,
        connectivity=conn,
        E=np.full(n_elements, to_si("stress", *E)),
        A=np.full(n_elements, to_si("area", *area)),
        prescribed={0: 0.0} if fixed_left else {},
        loads={n_elements: to_si("force", *tip_load)} if tip_load else {},
    )
