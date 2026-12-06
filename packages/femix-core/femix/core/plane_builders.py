"""Convenience constructors for standard 2D problems (inputs carry units)."""
from __future__ import annotations

import numpy as np

from femix.core.plane_model import PlaneModel
from femix.mesh.structured import rect_tri_mesh
from femix.units import to_si


def _edge_weights(n_nodes: int) -> np.ndarray:
    """Tributary weights along an edge of equal segments: 1/2 at the ends, 1 inside."""
    w = np.ones(n_nodes)
    w[0] = w[-1] = 0.5
    return w / w.sum()


def cantilever_plate(length, height, thickness, E, nu, nx, ny, tip_force=None,
                     condition="plane_stress") -> PlaneModel:
    """Rectangle clamped on its left edge (ux=uy=0 on every left node).

    tip_force = (value, unit): total vertical force on the right edge (+y),
    distributed uniformly over the right-edge nodes (trapezoid weights).
    """
    L, h = to_si("length", *length), to_si("length", *height)
    mesh = rect_tri_mesh(L, h, nx, ny)
    prescribed = {(n, c): 0.0 for n in mesh.sets["left"] for c in (0, 1)}
    loads = {}
    if tip_force:
        P = to_si("force", *tip_force)
        right = mesh.sets["right"]
        for n, w in zip(right, _edge_weights(len(right))):
            loads[(n, 1)] = P * w
    return PlaneModel(mesh.nodes, mesh.elements, to_si("stress", *E), nu,
                      to_si("length", *thickness), condition, prescribed, loads)


def plate_in_tension(length, height, thickness, E, nu, nx, ny, traction,
                     condition="plane_stress") -> PlaneModel:
    """Uniaxial tension: ux=0 on the left edge, uy=0 at the bottom-left node,
    uniform traction (value, unit stress) on the right edge as consistent nodal loads."""
    L, h = to_si("length", *length), to_si("length", *height)
    t = to_si("length", *thickness)
    mesh = rect_tri_mesh(L, h, nx, ny)
    prescribed = {(n, 0): 0.0 for n in mesh.sets["left"]}
    prescribed[(mesh.sets["left"][0], 1)] = 0.0
    sigma = to_si("stress", *traction)
    right = mesh.sets["right"]
    loads = {(n, 0): sigma * t * h * w for n, w in zip(right, _edge_weights(len(right)))}
    return PlaneModel(mesh.nodes, mesh.elements, to_si("stress", *E), nu, t,
                      condition, prescribed, loads)
