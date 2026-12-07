"""Framework-free API logic. main.py only maps HTTP onto these functions.

Every function takes/returns plain JSON-compatible dicts and raises ApiError for
anything the caller should see. Units in/out are explicit; the solver is SI.
"""
from __future__ import annotations

import json
import math
import time

import femix
from femix.core.plane_builders import cantilever_plate, plate_in_tension
from femix.core.plane_model import PLANE_CONDITIONS
from femix.io import (dump_model_json, element_csv, load_model_json, nodal_csv,
                      reactions_csv, to_vtk)
from femix.solvers.linear_static import SingularSystemError
from femix.solvers.plane_static import solve_plane_static
from femix.units import UnitError, to_si
from femix.validation.checks import ModelValidationError
from femix.validation.plane_checks import validate_plane_model

API_VERSION = "1.0"
MAX_ELEMENTS = 20_000      # protects the server; raise deliberately, not silently
MAX_GRID = 400


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str, details=None):
        super().__init__(message)
        self.status, self.code, self.message, self.details = status, code, message, details

    def to_dict(self) -> dict:
        err = {"code": self.code, "message": self.message}
        if self.details is not None:
            err["details"] = self.details
        return {"error": err}


def _solver_info() -> dict:
    return {"name": "femix-core", "version": femix.__version__}


def health() -> dict:
    return {"status": "ok", "api_version": API_VERSION, "solver": _solver_info(),
            "limits": {"max_elements": MAX_ELEMENTS}}


# ---------------------------------------------------------------- helpers
def _number(params: dict, key: str, default) -> float:
    v = params.get(key, default)
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v):
        raise ApiError(422, "bad_parameter", f"'{key}' must be a finite number.")
    return float(v)


def _int(params: dict, key: str, default: int) -> int:
    v = params.get(key, default)
    if isinstance(v, bool) or not isinstance(v, int):
        if isinstance(v, float) and v.is_integer():
            return int(v)
        raise ApiError(422, "bad_parameter", f"'{key}' must be an integer.")
    return v


def _qty(params: dict, key: str, kind: str, default: tuple) -> tuple:
    """Quantity {'value': x, 'unit': 'mm'} -> (x, 'mm'); unit validated against `kind`."""
    raw = params.get(key, {"value": default[0], "unit": default[1]})
    if not isinstance(raw, dict) or "value" not in raw or "unit" not in raw:
        raise ApiError(422, "bad_parameter", f"'{key}' must be {{\"value\": number, \"unit\": string}}.")
    value, unit = raw["value"], raw["unit"]
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value):
        raise ApiError(422, "bad_parameter", f"'{key}.value' must be a finite number.")
    try:
        to_si(kind, value, unit)
    except UnitError as exc:
        raise ApiError(422, "bad_unit", f"'{key}': {exc}") from None
    return (float(value), unit)


def _stats(model) -> dict:
    return {
        "n_nodes": int(model.n_nodes),
        "n_elements": int(model.n_elements),
        "n_dof": int(model.n_dof),
        "n_supports": len(model.prescribed),
        "n_loads": len(model.loads),
        "condition": model.condition,
        "bbox_m": [model.nodes.min(axis=0).tolist(), model.nodes.max(axis=0).tolist()],
    }


def _load(doc) -> object:
    if not isinstance(doc, dict):
        raise ApiError(400, "bad_request",
                       "Request body must be a JSON object (a femix.plane_model document).")
    try:
        model = load_model_json(json.dumps(doc))
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    if model.n_elements > MAX_ELEMENTS:
        raise ApiError(413, "model_too_large",
                       f"Model has {model.n_elements} elements; the limit is {MAX_ELEMENTS}.")
    return model


def _solve(model):
    t0 = time.perf_counter()
    try:
        result = solve_plane_static(model)
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    except SingularSystemError as exc:
        raise ApiError(422, "singular_system", str(exc)) from None
    return result, time.perf_counter() - t0


# ---------------------------------------------------------------- endpoints
def _plate_common(params: dict, d: dict) -> dict:
    """Validated parameters shared by the rectangular plate examples."""
    if not isinstance(params, dict):
        raise ApiError(400, "bad_request", "Body must be a JSON object.")
    out = {
        "length": _qty(params, "length", "length", d["length"]),
        "height": _qty(params, "height", "length", d["height"]),
        "thickness": _qty(params, "thickness", "length", d["thickness"]),
        "E": _qty(params, "E", "stress", (200.0, "GPa")),
        "nu": _number(params, "nu", 0.3),
        "nx": _int(params, "nx", d["nx"]),
        "ny": _int(params, "ny", d["ny"]),
        "condition": params.get("condition", "plane_stress"),
    }
    if out["condition"] not in PLANE_CONDITIONS:
        raise ApiError(422, "bad_parameter", f"'condition' must be one of {list(PLANE_CONDITIONS)}.")
    for name in ("length", "height", "thickness", "E"):
        if out[name][0] <= 0:
            raise ApiError(422, "bad_parameter", f"'{name}' must be > 0.")
    nx, ny = out["nx"], out["ny"]
    if not (1 <= nx <= MAX_GRID and 1 <= ny <= MAX_GRID):
        raise ApiError(422, "bad_parameter", f"'nx' and 'ny' must be between 1 and {MAX_GRID}.")
    if 2 * nx * ny > MAX_ELEMENTS:
        raise ApiError(413, "model_too_large",
                       f"{2 * nx * ny} elements requested; the limit is {MAX_ELEMENTS}.")
    return out


def _finish(model) -> dict:
    try:
        validate_plane_model(model)
    except ModelValidationError as exc:
        raise ApiError(422, "invalid_model", str(exc)) from None
    return {"model": json.loads(dump_model_json(model)), "stats": _stats(model)}


def make_cantilever(params: dict | None) -> dict:
    """2D cantilever: left edge clamped, tip force shared over the right edge."""
    params = params or {}
    c = _plate_common(params, {"length": (10.0, "m"), "height": (1.0, "m"),
                               "thickness": (0.1, "m"), "nx": 80, "ny": 8})
    tip = _qty(params, "tip_force", "force", (-1000.0, "N"))
    try:
        model = cantilever_plate(c["length"], c["height"], c["thickness"], c["E"], c["nu"],
                                 c["nx"], c["ny"], tip, c["condition"])
    except ValueError as exc:
        raise ApiError(422, "bad_parameter", str(exc)) from None
    return _finish(model)


def make_tension_plate(params: dict | None) -> dict:
    """Uniform uniaxial tension: ux=0 on the left edge, traction on the right edge.
    The CST solution is exact here: every element carries stress = traction."""
    params = params or {}
    c = _plate_common(params, {"length": (2.0, "m"), "height": (1.0, "m"),
                               "thickness": (0.01, "m"), "nx": 20, "ny": 10})
    traction = _qty(params, "traction", "stress", (100.0, "MPa"))
    try:
        model = plate_in_tension(c["length"], c["height"], c["thickness"], c["E"], c["nu"],
                                 c["nx"], c["ny"], traction, c["condition"])
    except ValueError as exc:
        raise ApiError(422, "bad_parameter", str(exc)) from None
    return _finish(model)


def validate_model(doc) -> dict:
    """Never raises for an invalid model: reports it (HTTP 200, valid=false)."""
    try:
        model = _load(doc)
    except ApiError as exc:
        if exc.code == "invalid_model":
            return {"valid": False, "errors": [exc.message], "stats": None}
        raise
    try:
        validate_plane_model(model)
    except ModelValidationError as exc:
        return {"valid": False, "errors": [str(exc)], "stats": _stats(model)}
    return {"valid": True, "errors": [], "stats": _stats(model)}


def solve_plane(doc) -> dict:
    model = _load(doc)
    result, dt = _solve(model)
    return {
        "api_version": API_VERSION,
        "solver": _solver_info(),
        "timing": {"solve_s": dt},
        "result": result.to_dict(),
        "stats": _stats(model),
    }


_EXPORTS = {
    "nodal_csv": (nodal_csv, "text/csv", "femix_nodal.csv"),
    "elements_csv": (element_csv, "text/csv", "femix_elements.csv"),
    "reactions_csv": (lambda m, r: reactions_csv(r), "text/csv", "femix_reactions.csv"),
    "vtk": (to_vtk, "text/plain", "femix_result.vtk"),
}


def export_file(doc, fmt: str) -> tuple:
    """Solve and render one export. Returns (filename, media_type, text)."""
    if fmt not in _EXPORTS:
        raise ApiError(404, "unknown_format",
                       f"Unknown export format {fmt!r}. Supported: {sorted(_EXPORTS)}.")
    model = _load(doc)
    result, _ = _solve(model)
    render, media, name = _EXPORTS[fmt]
    return name, media, render(model, result)
