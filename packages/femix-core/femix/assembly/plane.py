"""Sparse global assembly for CST meshes (COO triplets -> CSR)."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp

from femix.core.plane_model import PlaneModel
from femix.elements.cst import cst_geometry, cst_stiffness
from femix.materials.isotropic import plane_D


def element_dofs(model: PlaneModel) -> np.ndarray:
    """(m,6) global DOF indices [2i,2i+1,2j,2j+1,2k,2k+1]."""
    e = model.elements
    return np.stack([2 * e[:, 0], 2 * e[:, 0] + 1,
                     2 * e[:, 1], 2 * e[:, 1] + 1,
                     2 * e[:, 2], 2 * e[:, 2] + 1], axis=1)


def assemble_plane_stiffness(model: PlaneModel) -> sp.csr_matrix:
    area, B = cst_geometry(model.nodes, model.elements)
    D = plane_D(model.E, model.nu, model.condition)
    Ke = cst_stiffness(B, D, area, model.thickness)
    edofs = element_dofs(model)
    rows = np.repeat(edofs[:, :, None], 6, axis=2).ravel()
    cols = np.repeat(edofs[:, None, :], 6, axis=1).ravel()
    n = model.n_dof
    return sp.coo_matrix((Ke.ravel(), (rows, cols)), shape=(n, n)).tocsr()


def assemble_plane_loads(model: PlaneModel) -> np.ndarray:
    F = np.zeros(model.n_dof)
    for (node, comp), value in model.loads.items():
        F[2 * node + comp] += value
    return F
