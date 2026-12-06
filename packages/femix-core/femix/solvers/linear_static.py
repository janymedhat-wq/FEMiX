"""Linear static solve with explicit free/constrained partitioning.

    [Kff Kfc][uf]   [Ff]
    [Kcf Kcc][uc] = [Fc + Rc]      Kff uf = Ff - Kfc uc      R = K u - F
"""
from __future__ import annotations

import warnings

import numpy as np
import scipy.sparse as sp
import scipy.sparse.linalg as spla

from femix.assembly import assemble_loads, assemble_stiffness
from femix.core.model import BarModel
from femix.core.result import BarResult
from femix.validation import validate_model


class SingularSystemError(RuntimeError):
    pass


def solve_linear_static(model: BarModel) -> BarResult:
    validate_model(model)

    K = assemble_stiffness(model)
    F = assemble_loads(model)
    n = model.n_nodes

    c = np.array(sorted(model.prescribed), dtype=int)
    uc = np.array([model.prescribed[i] for i in c], dtype=float)
    free = np.setdiff1d(np.arange(n), c)

    u = np.zeros(n)
    u[c] = uc
    rel_residual = 0.0
    if free.size:
        Kff = K[free][:, free].tocsc()
        Kfc = K[free][:, c]
        rhs = F[free] - Kfc @ uc
        with warnings.catch_warnings():
            warnings.simplefilter("error", spla.MatrixRankWarning)
            try:
                uf = spla.spsolve(Kff, rhs)
            except spla.MatrixRankWarning as exc:
                raise SingularSystemError(
                    "Stiffness matrix is singular: check supports and connectivity."
                ) from exc
        uf = np.atleast_1d(uf)
        if not np.all(np.isfinite(uf)):
            raise SingularSystemError("Solver returned non-finite displacements.")
        u[free] = uf
        denom = np.linalg.norm(rhs) or 1.0
        rel_residual = float(np.linalg.norm(Kff @ uf - rhs) / denom)
        if rel_residual > 1e-8:
            raise SingularSystemError(
                f"Linear solve is ill-conditioned (relative residual {rel_residual:.2e})."
            )

    # reactions: R = K u - F, reported at constrained DOFs
    R_all = K @ u - F
    reactions = {int(i): float(R_all[i]) for i in c}

    # element recovery (raw element values, not averaged)
    i, j = model.connectivity[:, 0], model.connectivity[:, 1]
    strain = (u[j] - u[i]) / (model.x[j] - model.x[i])   # elongation / length
    stress = model.E * strain
    axial_force = stress * model.A

    # global equilibrium: applied loads + support reactions must sum to zero
    sum_F = float(F.sum())
    sum_R = float(sum(reactions.values()))
    scale = max(np.abs(F).sum(), np.abs(list(reactions.values())).sum(), 1e-30)
    eq_residual = abs(sum_F + sum_R)

    return BarResult(
        schema_version="1.0",
        status="completed",
        analysis_type="linear_static",
        displacement=u,
        strain=strain,
        stress=stress,
        axial_force=axial_force,
        reactions=reactions,
        diagnostics={
            "solver": "scipy_sparse_direct",
            "converged": True,
            "n_dof": int(n),
            "n_constrained": int(c.size),
            "n_free": int(free.size),
            "nnz": int(K.nnz),
            "relative_residual": rel_residual,
            "equilibrium_residual_N": eq_residual,
            "equilibrium_relative": eq_residual / scale,
            "units": {"length": "m", "force": "N", "stress": "Pa"},
        },
    )
