"""2D linear static solve (CST). Free/constrained partitioning, no penalty."""
from __future__ import annotations

import warnings

import numpy as np
import scipy.sparse.linalg as spla

from femix.assembly.plane import (assemble_plane_loads, assemble_plane_stiffness,
                                  element_dofs)
from femix.core.plane_model import PlaneModel
from femix.core.plane_result import PlaneResult
from femix.elements.cst import cst_geometry
from femix.materials.isotropic import plane_D
from femix.solvers.linear_static import SingularSystemError
from femix.validation.plane_checks import validate_plane_model


def _min_angle_deg(nodes, elements) -> float:
    p = nodes[elements]
    ang = []
    for a in range(3):
        v1 = p[:, (a + 1) % 3] - p[:, a]
        v2 = p[:, (a + 2) % 3] - p[:, a]
        cosang = (v1 * v2).sum(1) / (np.linalg.norm(v1, axis=1) * np.linalg.norm(v2, axis=1))
        ang.append(np.degrees(np.arccos(np.clip(cosang, -1, 1))))
    return float(np.min(ang))


def solve_plane_static(model: PlaneModel) -> PlaneResult:
    validate_plane_model(model)

    K = assemble_plane_stiffness(model)
    F = assemble_plane_loads(model)
    n = model.n_dof

    keys = sorted(model.prescribed)
    c = np.array([2 * node + comp for node, comp in keys], dtype=int)
    uc = np.array([model.prescribed[k] for k in keys], dtype=float)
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
                    "Stiffness matrix is singular: check supports and mesh connectivity."
                ) from exc
        uf = np.atleast_1d(uf)
        if not np.all(np.isfinite(uf)):
            raise SingularSystemError("Solver returned non-finite displacements.")
        u[free] = uf
        rel_residual = float(np.linalg.norm(Kff @ uf - rhs) / (np.linalg.norm(rhs) or 1.0))
        if rel_residual > 1e-8:
            raise SingularSystemError(
                f"Linear solve is ill-conditioned (relative residual {rel_residual:.2e})."
            )

    # reactions R = K u - F at constrained DOFs
    r = K @ u - F
    rc = np.zeros(n)
    rc[c] = r[c]
    reactions = {k: float(r[2 * k[0] + k[1]]) for k in keys}

    # element recovery: raw CST values (constant per element, not averaged)
    area, B = cst_geometry(model.nodes, model.elements)
    D = plane_D(model.E, model.nu, model.condition)
    ue = u[element_dofs(model)]
    strain = np.einsum("eij,ej->ei", B, ue)
    stress = np.einsum("eij,ej->ei", D, strain)
    sx, sy, txy = stress.T
    sz = model.nu * (sx + sy) if model.condition == "plane_strain" else np.zeros_like(sx)
    vm = np.sqrt(0.5 * ((sx - sy) ** 2 + (sy - sz) ** 2 + (sz - sx) ** 2) + 3.0 * txy**2)

    # global equilibrium: loads + support reactions (forces and moment about origin)
    X = model.nodes[:, 0]
    Y = model.nodes[:, 1]
    sum_fx = F[0::2].sum() + rc[0::2].sum()
    sum_fy = F[1::2].sum() + rc[1::2].sum()
    moment = (X * F[1::2] - Y * F[0::2]).sum() + (X * rc[1::2] - Y * rc[0::2]).sum()
    f_scale = max(np.abs(F).sum(), np.abs(rc).sum(), 1e-30)
    diag_len = float(np.hypot(np.ptp(X), np.ptp(Y))) or 1.0

    return PlaneResult(
        schema_version="1.0",
        status="completed",
        analysis_type="linear_static",
        condition=model.condition,
        displacement=u.reshape(-1, 2),
        strain=strain,
        stress=stress,
        sigma_z=sz,
        von_mises=vm,
        reactions=reactions,
        diagnostics={
            "solver": "scipy_sparse_direct",
            "element_type": "CST_TRIANGLE",
            "converged": True,
            "n_nodes": int(model.n_nodes),
            "n_elements": int(model.n_elements),
            "n_dof": int(n),
            "n_constrained": int(c.size),
            "n_free": int(free.size),
            "nnz": int(K.nnz),
            "relative_residual": rel_residual,
            "equilibrium": {
                "force_residual_x_N": float(sum_fx),
                "force_residual_y_N": float(sum_fy),
                "moment_residual_Nm": float(moment),
                "force_relative": float(max(abs(sum_fx), abs(sum_fy)) / f_scale),
                "moment_relative": float(abs(moment) / (f_scale * diag_len)),
            },
            "mesh_quality": {"min_angle_deg": _min_angle_deg(model.nodes, model.elements)},
            "stress_location": "element (constant, unaveraged)",
            "units": {"length": "m", "force": "N", "stress": "Pa"},
        },
    )
