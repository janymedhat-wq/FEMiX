"""Global sparse assembly via COO triplets -> CSR (never a dense matrix)."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp

from femix.core.model import BarModel


def assemble_stiffness(model: BarModel) -> sp.csr_matrix:
    """K = sum_e K^(e). Shared-node contributions are summed by COO->CSR."""
    i = model.connectivity[:, 0]
    j = model.connectivity[:, 1]
    k = model.E * model.A / model.lengths          # EA/L per element
    rows = np.concatenate([i, i, j, j])
    cols = np.concatenate([i, j, i, j])
    vals = np.concatenate([k, -k, -k, k])
    n = model.n_nodes
    return sp.coo_matrix((vals, (rows, cols)), shape=(n, n)).tocsr()


def assemble_loads(model: BarModel) -> np.ndarray:
    F = np.zeros(model.n_nodes)
    for node, value in model.loads.items():
        F[node] += value
    return F
