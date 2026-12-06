"""Two-node axial bar element.  k = (EA/L) [[1,-1],[-1,1]]"""
from __future__ import annotations

import numpy as np


def bar_stiffness(E: float, A: float, L: float) -> np.ndarray:
    """Local 2x2 stiffness matrix [N/m]."""
    if L <= 0:
        raise ValueError("Element length must be positive")
    return (E * A / L) * np.array([[1.0, -1.0], [-1.0, 1.0]])
