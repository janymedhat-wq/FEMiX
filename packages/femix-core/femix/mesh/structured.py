"""Structured triangular mesh of a rectangle (each cell split into 2 CCW triangles)."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np


@dataclass(frozen=True)
class RectMesh:
    nodes: np.ndarray            # (n,2) [m]
    elements: np.ndarray         # (m,3) CCW
    sets: dict                   # name -> sorted node indices: left,right,bottom,top
    nx: int
    ny: int


def rect_tri_mesh(Lx: float, Ly: float, nx: int, ny: int, origin=(0.0, 0.0)) -> RectMesh:
    if nx < 1 or ny < 1:
        raise ValueError("nx and ny must be >= 1")
    if Lx <= 0 or Ly <= 0:
        raise ValueError("Lx and Ly must be > 0")
    xs = np.linspace(0.0, Lx, nx + 1) + origin[0]
    ys = np.linspace(0.0, Ly, ny + 1) + origin[1]
    X, Y = np.meshgrid(xs, ys)                     # node index = j*(nx+1) + i
    nodes = np.column_stack([X.ravel(), Y.ravel()])
    tris = []
    for j in range(ny):
        for i in range(nx):
            n00 = j * (nx + 1) + i
            n10, n01 = n00 + 1, n00 + nx + 1
            n11 = n01 + 1
            tris.append((n00, n10, n11))
            tris.append((n00, n11, n01))
    idx = np.arange(nodes.shape[0]).reshape(ny + 1, nx + 1)
    sets = {
        "left": idx[:, 0].tolist(),
        "right": idx[:, -1].tolist(),
        "bottom": idx[0, :].tolist(),
        "top": idx[-1, :].tolist(),
    }
    return RectMesh(nodes, np.array(tris, dtype=int), sets, nx, ny)
