"""Structured, versioned output of a 2D linear static analysis."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

_COMP = ("x", "y")


@dataclass(frozen=True)
class PlaneResult:
    schema_version: str
    status: str
    analysis_type: str
    condition: str
    displacement: np.ndarray   # (n,2) node,    [m]
    strain: np.ndarray         # (m,3) element, [-]  [ex, ey, gamma_xy] (engineering shear)
    stress: np.ndarray         # (m,3) element, [Pa] [sx, sy, txy] raw CST values
    sigma_z: np.ndarray        # (m,)  element, [Pa] 0 in plane stress, nu(sx+sy) in plane strain
    von_mises: np.ndarray      # (m,)  element, [Pa] includes sigma_z
    reactions: dict            # {(node, comp): N}   R = K u - F
    diagnostics: dict

    def to_dict(self) -> dict:
        return {
            "schema_version": self.schema_version,
            "status": self.status,
            "analysis_type": self.analysis_type,
            "condition": self.condition,
            "fields": {
                "displacement": {"association": "node", "components": ["ux", "uy"],
                                 "unit": "m", "values": self.displacement.tolist()},
                "strain": {"association": "element", "components": ["ex", "ey", "gxy"],
                           "unit": "1", "values": self.strain.tolist()},
                "stress": {"association": "element", "components": ["sx", "sy", "txy"],
                           "unit": "Pa", "values": self.stress.tolist()},
                "sigma_z": {"association": "element", "unit": "Pa",
                            "values": self.sigma_z.tolist()},
                "von_mises": {"association": "element", "unit": "Pa",
                              "values": self.von_mises.tolist()},
            },
            "reactions": [
                {"node": int(n), "component": _COMP[c], "value": v, "unit": "N"}
                for (n, c), v in sorted(self.reactions.items())
            ],
            "diagnostics": self.diagnostics,
        }
