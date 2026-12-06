"""Analysis input for 2D CST problems. All values are SI (m, N, Pa)."""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

PLANE_CONDITIONS = ("plane_stress", "plane_strain")


def _per_element(v, m: int) -> np.ndarray:
    a = np.asarray(v, dtype=float).ravel()
    return np.full(m, a[0]) if a.size == 1 else a


@dataclass(frozen=True)
class PlaneModel:
    """Triangular mesh + isotropic linear elastic material.

    nodes        (n,2)   coordinates [m]
    elements     (m,3)   node indices, counter-clockwise
    E, nu, thickness     scalar or (m,) arrays [Pa, -, m]
    condition            "plane_stress" | "plane_strain"
    prescribed   {(node, comp): u}  prescribed displacement [m]; comp 0=x, 1=y
    loads        {(node, comp): F}  nodal force [N]
    DOF numbering: dof = 2*node + comp.
    """

    nodes: np.ndarray
    elements: np.ndarray
    E: np.ndarray
    nu: np.ndarray
    thickness: np.ndarray
    condition: str = "plane_stress"
    prescribed: dict = field(default_factory=dict)
    loads: dict = field(default_factory=dict)

    def __post_init__(self):
        nodes = np.asarray(self.nodes, dtype=float).reshape(-1, 2)
        elements = np.asarray(self.elements, dtype=int).reshape(-1, 3)
        m = elements.shape[0]
        object.__setattr__(self, "nodes", nodes)
        object.__setattr__(self, "elements", elements)
        for name in ("E", "nu", "thickness"):
            object.__setattr__(self, name, _per_element(getattr(self, name), m))

    @property
    def n_nodes(self) -> int:
        return self.nodes.shape[0]

    @property
    def n_elements(self) -> int:
        return self.elements.shape[0]

    @property
    def n_dof(self) -> int:
        return 2 * self.n_nodes
