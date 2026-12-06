"""Input validation for 2D models. Fail early with actionable messages."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components

from femix.core.plane_model import PLANE_CONDITIONS, PlaneModel
from femix.elements.cst import cst_geometry
from femix.validation.checks import ModelValidationError


def _check_keys(name: str, d: dict, n_nodes: int) -> None:
    for key, val in d.items():
        try:
            node, comp = key
        except (TypeError, ValueError):
            raise ModelValidationError(f"{name} key {key!r} must be (node, component).") from None
        if comp not in (0, 1):
            raise ModelValidationError(f"{name} component must be 0 (x) or 1 (y), got {comp!r}.")
        if not (0 <= node < n_nodes):
            raise ModelValidationError(f"{name} targets missing node {node}.")
        if not np.isfinite(val):
            raise ModelValidationError(f"{name} at node {node} is not finite.")


def validate_plane_model(m: PlaneModel) -> None:
    n, ne = m.n_nodes, m.n_elements
    if n < 3 or ne < 1:
        raise ModelValidationError("Model needs at least 3 nodes and 1 triangle.")
    if m.condition not in PLANE_CONDITIONS:
        raise ModelValidationError(f"condition must be one of {PLANE_CONDITIONS}.")
    if not np.all(np.isfinite(m.nodes)):
        raise ModelValidationError("Node coordinates must be finite.")
    for name in ("E", "nu", "thickness"):
        arr = getattr(m, name)
        if arr.size != ne:
            raise ModelValidationError(f"{name} must be a scalar or have one value per element.")
        if not np.all(np.isfinite(arr)):
            raise ModelValidationError(f"{name} must be finite.")
    if not np.all(m.E > 0):
        raise ModelValidationError("Young's modulus must be > 0.")
    if not np.all(m.thickness > 0):
        raise ModelValidationError("Thickness must be > 0.")
    if not (np.all(m.nu > -1.0) and np.all(m.nu < 0.5)):
        raise ModelValidationError("Poisson's ratio must satisfy -1 < nu < 0.5.")

    e = m.elements
    if e.min() < 0 or e.max() >= n:
        raise ModelValidationError("Connectivity references a node that does not exist.")
    if np.any((e[:, 0] == e[:, 1]) | (e[:, 1] == e[:, 2]) | (e[:, 0] == e[:, 2])):
        raise ModelValidationError("A triangle repeats a node.")
    area, _ = cst_geometry(m.nodes, e)
    scale = max(np.ptp(m.nodes[:, 0]), np.ptp(m.nodes[:, 1]), 1e-300) ** 2
    bad = np.flatnonzero(np.abs(area) <= 1e-12 * scale)
    if bad.size:
        raise ModelValidationError(f"Element {int(bad[0])} is degenerate (zero area).")
    bad = np.flatnonzero(area < 0)
    if bad.size:
        raise ModelValidationError(
            f"Element {int(bad[0])} has negative area: its nodes are clockwise. "
            "List triangle nodes counter-clockwise."
        )
    used = np.zeros(n, dtype=bool)
    used[e.ravel()] = True
    if not used.all():
        raise ModelValidationError(f"Node {int(np.flatnonzero(~used)[0])} is not used by any element.")

    _check_keys("prescribed displacement", m.prescribed, n)
    _check_keys("load", m.loads, n)
    if not m.prescribed:
        raise ModelValidationError(
            "No supports defined: the body can move as a rigid body. "
            "Constrain enough DOFs to remove translation and rotation."
        )

    # each connected piece must have its 3 rigid-body modes removed
    ii = np.concatenate([e[:, 0], e[:, 1], e[:, 2]])
    jj = np.concatenate([e[:, 1], e[:, 2], e[:, 0]])
    adj = sp.coo_matrix((np.ones(ii.size), (ii, jj)), shape=(n, n))
    n_comp, labels = connected_components(adj, directed=False)
    for comp in range(n_comp):
        members = np.flatnonzero(labels == comp)
        centre = m.nodes[members].mean(axis=0)
        rows = []
        for (node, c) in m.prescribed:
            if labels[node] != comp:
                continue
            x, y = m.nodes[node] - centre
            rows.append([1.0, 0.0, -y] if c == 0 else [0.0, 1.0, x])
        rank = np.linalg.matrix_rank(np.array(rows)) if rows else 0
        if rank < 3:
            raise ModelValidationError(
                f"The part of the body containing node {int(members[0])} is under-constrained "
                f"(supports remove {rank} of 3 rigid-body motions: x, y, rotation)."
            )
