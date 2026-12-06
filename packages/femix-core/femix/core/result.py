"""Structured, versioned solver output."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np


@dataclass(frozen=True)
class BarResult:
    schema_version: str
    status: str
    analysis_type: str
    displacement: np.ndarray   # node,    [m]
    strain: np.ndarray         # element, [-]   constant per element
    stress: np.ndarray         # element, [Pa]  raw element value, tension > 0
    axial_force: np.ndarray    # element, [N]   tension > 0
    reactions: dict            # {constrained node: N}  R = K u - F
    diagnostics: dict

    def to_dict(self) -> dict:
        """JSON-friendly form (large arrays belong in binary files later)."""
        return {
            "schema_version": self.schema_version,
            "status": self.status,
            "analysis_type": self.analysis_type,
            "fields": {
                "displacement": {"association": "node", "unit": "m",
                                 "values": self.displacement.tolist()},
                "strain": {"association": "element", "unit": "1",
                           "values": self.strain.tolist()},
                "stress": {"association": "element", "unit": "Pa",
                           "values": self.stress.tolist()},
                "axial_force": {"association": "element", "unit": "N",
                                "values": self.axial_force.tolist()},
            },
            "reactions": {str(k): {"value": v, "unit": "N"}
                          for k, v in self.reactions.items()},
            "diagnostics": self.diagnostics,
        }
