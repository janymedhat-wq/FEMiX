"""3-node constant-strain triangle (CST).

DOF order per element: [u1, v1, u2, v2, u3, v3]; nodes must be counter-clockwise.
B is constant:  eps = B u_e,  and  k_e = t * A * B^T D B.
"""
from __future__ import annotations

import numpy as np


def cst_geometry(nodes: np.ndarray, elements: np.ndarray):
    """Return (signed_area (m,), B (m,3,6))."""
    x = nodes[elements, 0]
    y = nodes[elements, 1]
    area = 0.5 * ((x[:, 1] - x[:, 0]) * (y[:, 2] - y[:, 0])
                  - (x[:, 2] - x[:, 0]) * (y[:, 1] - y[:, 0]))
    b = np.column_stack([y[:, 1] - y[:, 2], y[:, 2] - y[:, 0], y[:, 0] - y[:, 1]])
    c = np.column_stack([x[:, 2] - x[:, 1], x[:, 0] - x[:, 2], x[:, 1] - x[:, 0]])
    B = np.zeros((elements.shape[0], 3, 6))
    for a in range(3):
        B[:, 0, 2 * a] = b[:, a]
        B[:, 1, 2 * a + 1] = c[:, a]
        B[:, 2, 2 * a] = c[:, a]
        B[:, 2, 2 * a + 1] = b[:, a]
    with np.errstate(divide="ignore", invalid="ignore"):
        B /= (2.0 * area)[:, None, None]
    return area, B


def cst_stiffness(B: np.ndarray, D: np.ndarray, area: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Element stiffness matrices (m,6,6) [N/m]: t*A * B^T D B."""
    return (t * area)[:, None, None] * np.einsum("eji,ejk,ekl->eil", B, D, B)
