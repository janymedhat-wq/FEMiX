"""FEMIX plane model <-> JSON. The file declares SI units; anything else is rejected."""
from __future__ import annotations

import json

import numpy as np

from femix.core.plane_model import PlaneModel
from femix.validation.checks import ModelValidationError

SCHEMA = "femix.plane_model"
VERSION = "1.0"
_UNITS = {"length": "m", "force": "N", "stress": "Pa"}
_COMP = ("x", "y")


def dump_model_json(model: PlaneModel) -> str:
    doc = {
        "schema": SCHEMA,
        "schema_version": VERSION,
        "units": _UNITS,
        "condition": model.condition,
        "nodes": model.nodes.tolist(),
        "elements": model.elements.tolist(),
        "material": {"E": model.E.tolist(), "nu": model.nu.tolist()},
        "thickness": model.thickness.tolist(),
        "supports": [{"node": int(n), "component": _COMP[c], "value": v}
                     for (n, c), v in sorted(model.prescribed.items())],
        "loads": [{"node": int(n), "component": _COMP[c], "value": v}
                  for (n, c), v in sorted(model.loads.items())],
    }
    return json.dumps(doc, indent=2)


def load_model_json(text: str) -> PlaneModel:
    try:
        d = json.loads(text)
        if d.get("schema") != SCHEMA:
            raise ModelValidationError(f"Not a {SCHEMA} file.")
        if d.get("schema_version") != VERSION:
            raise ModelValidationError(
                f"Unsupported schema_version {d.get('schema_version')!r} (expected {VERSION}).")
        if d.get("units") != _UNITS:
            raise ModelValidationError(
                f"File units must be exactly {_UNITS}; FEMIX never converts silently.")

        def bc(items):
            return {(int(i["node"]), _COMP.index(i["component"])): float(i["value"])
                    for i in items}

        return PlaneModel(
            nodes=np.array(d["nodes"], dtype=float),
            elements=np.array(d["elements"], dtype=int),
            E=d["material"]["E"], nu=d["material"]["nu"], thickness=d["thickness"],
            condition=d["condition"], prescribed=bc(d["supports"]), loads=bc(d["loads"]),
        )
    except ModelValidationError:
        raise
    except (KeyError, ValueError, TypeError, AttributeError) as exc:
        raise ModelValidationError(f"Malformed model file: {exc}") from exc
