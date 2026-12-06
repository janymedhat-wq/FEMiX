"""Linear elastic isotropic constitutive matrices (2D).

Strain vector convention: [eps_x, eps_y, gamma_xy] with ENGINEERING shear
strain gamma_xy = du/dy + dv/dx. Stress vector: [sigma_x, sigma_y, tau_xy].
"""
from __future__ import annotations

import numpy as np


def plane_D(E, nu, condition: str) -> np.ndarray:
    """Per-element D matrices, shape (m, 3, 3). E [Pa], nu [-] are (m,) arrays."""
    E = np.atleast_1d(np.asarray(E, dtype=float))
    nu = np.atleast_1d(np.asarray(nu, dtype=float))
    D = np.zeros((E.size, 3, 3))
    if condition == "plane_stress":
        c = E / (1.0 - nu**2)
        D[:, 0, 0] = D[:, 1, 1] = c
        D[:, 0, 1] = D[:, 1, 0] = c * nu
        D[:, 2, 2] = c * (1.0 - nu) / 2.0
    elif condition == "plane_strain":
        c = E / ((1.0 + nu) * (1.0 - 2.0 * nu))
        D[:, 0, 0] = D[:, 1, 1] = c * (1.0 - nu)
        D[:, 0, 1] = D[:, 1, 0] = c * nu
        D[:, 2, 2] = c * (1.0 - 2.0 * nu) / 2.0
    else:
        raise ValueError(f"Unknown condition {condition!r}")
    return D
