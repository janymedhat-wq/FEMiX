"""Analysis input for 1D axial bar problems. All values are SI."""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np


@dataclass(frozen=True)
class BarModel:
    """Chain/tree of 2-node axial bar elements along the x axis.

    x             (n_nodes,)   node coordinates [m]
    connectivity  (n_elem, 2)  node indices (0-based)
    E             (n_elem,)    Young's modulus [Pa]
    A             (n_elem,)    cross-section area [m^2]
    prescribed    {node: u}    prescribed displacements [m] (0.0 = fixed)
    loads         {node: F}    nodal axial forces [N], +x positive
    DOF convention: one DOF per node, dof index == node index.
    """

    x: np.ndarray
    connectivity: np.ndarray
    E: np.ndarray
    A: np.ndarray
    prescribed: dict[int, float] = field(default_factory=dict)
    loads: dict[int, float] = field(default_factory=dict)

    def __post_init__(self):
        object.__setattr__(self, "x", np.asarray(self.x, dtype=float).ravel())
        object.__setattr__(
            self, "connectivity", np.asarray(self.connectivity, dtype=int).reshape(-1, 2)
        )
        object.__setattr__(self, "E", np.asarray(self.E, dtype=float).ravel())
        object.__setattr__(self, "A", np.asarray(self.A, dtype=float).ravel())

    @property
    def n_nodes(self) -> int:
        return self.x.size

    @property
    def n_elements(self) -> int:
        return self.connectivity.shape[0]

    @property
    def lengths(self) -> np.ndarray:
        c = self.connectivity
        return np.abs(self.x[c[:, 1]] - self.x[c[:, 0]])
