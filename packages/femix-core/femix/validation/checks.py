"""Input validation. Fail early with messages a user can act on."""
from __future__ import annotations

import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components

from femix.core.model import BarModel


class ModelValidationError(ValueError):
    pass


def validate_model(m: BarModel) -> None:
    n, ne = m.n_nodes, m.n_elements
    if n < 2 or ne < 1:
        raise ModelValidationError("Model needs at least 2 nodes and 1 element.")
    if not np.all(np.isfinite(m.x)):
        raise ModelValidationError("Node coordinates must be finite.")
    if m.E.size != ne or m.A.size != ne:
        raise ModelValidationError("E and A must have one value per element.")
    if not (np.all(np.isfinite(m.E)) and np.all(m.E > 0)):
        raise ModelValidationError("Young's modulus must be finite and > 0.")
    if not (np.all(np.isfinite(m.A)) and np.all(m.A > 0)):
        raise ModelValidationError("Cross-section area must be finite and > 0.")

    c = m.connectivity
    if c.min() < 0 or c.max() >= n:
        raise ModelValidationError("Connectivity references a node that does not exist.")
    if np.any(c[:, 0] == c[:, 1]):
        raise ModelValidationError("An element connects a node to itself.")
    if not np.all(m.lengths > 0):
        raise ModelValidationError("Zero-length element (coincident nodes).")
    used = np.zeros(n, dtype=bool)
    used[c.ravel()] = True
    if not used.all():
        orphan = int(np.flatnonzero(~used)[0])
        raise ModelValidationError(f"Node {orphan} is not used by any element.")

    for name, d in (("prescribed displacement", m.prescribed), ("load", m.loads)):
        for node, val in d.items():
            if not (0 <= node < n):
                raise ModelValidationError(f"{name} targets missing node {node}.")
            if not np.isfinite(val):
                raise ModelValidationError(f"{name} at node {node} is not finite.")

    if not m.prescribed:
        raise ModelValidationError(
            "No supports defined: the structure can move as a rigid body "
            "(singular stiffness matrix). Fix at least one node."
        )

    # every connected piece of the structure needs its own support
    adj = sp.coo_matrix((np.ones(ne), (c[:, 0], c[:, 1])), shape=(n, n))
    n_comp, labels = connected_components(adj, directed=False)
    supported = {labels[node] for node in m.prescribed}
    for comp in range(n_comp):
        if comp not in supported:
            node = int(np.flatnonzero(labels == comp)[0])
            raise ModelValidationError(
                f"The part of the structure containing node {node} has no "
                "support and would move as a rigid body."
            )
