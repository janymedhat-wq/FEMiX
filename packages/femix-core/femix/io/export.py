"""Result export: CSV and legacy-VTK (ASCII). Units are in the column names / header."""
from __future__ import annotations

import os

from femix.core.plane_model import PlaneModel
from femix.core.plane_result import PlaneResult

_COMP = ("x", "y")


def _f(v) -> str:
    """Plain-Python float text (NumPy 2 reprs would print 'np.float64(...)')."""
    return repr(float(v))


def nodal_csv(model: PlaneModel, result: PlaneResult) -> str:
    lines = ["node,x_m,y_m,ux_m,uy_m"]
    for i, ((x, y), (ux, uy)) in enumerate(zip(model.nodes, result.displacement)):
        lines.append(f"{i},{_f(x)},{_f(y)},{_f(ux)},{_f(uy)}")
    return "\n".join(lines) + "\n"


def element_csv(model: PlaneModel, result: PlaneResult) -> str:
    lines = ["element,n1,n2,n3,sx_Pa,sy_Pa,txy_Pa,sz_Pa,von_mises_Pa,ex,ey,gxy"]
    for e in range(model.n_elements):
        n1, n2, n3 = model.elements[e]
        sx, sy, txy = result.stress[e]
        ex, ey, gxy = result.strain[e]
        lines.append(f"{e},{int(n1)},{int(n2)},{int(n3)},{_f(sx)},{_f(sy)},{_f(txy)},"
                     f"{_f(result.sigma_z[e])},{_f(result.von_mises[e])},"
                     f"{_f(ex)},{_f(ey)},{_f(gxy)}")
    return "\n".join(lines) + "\n"


def reactions_csv(result: PlaneResult) -> str:
    lines = ["node,component,reaction_N"]
    for (n, c), v in sorted(result.reactions.items()):
        lines.append(f"{n},{_COMP[c]},{_f(v)}")
    return "\n".join(lines) + "\n"


def to_vtk(model: PlaneModel, result: PlaneResult) -> str:
    n, m = model.n_nodes, model.n_elements
    out = [
        "# vtk DataFile Version 3.0",
        f"FEMIX linear static {result.condition} CST; units m, Pa; stress is raw per element",
        "ASCII",
        "DATASET UNSTRUCTURED_GRID",
        f"POINTS {n} double",
    ]
    out += [f"{_f(x)} {_f(y)} 0.0" for x, y in model.nodes]
    out.append(f"CELLS {m} {4 * m}")
    out += [f"3 {int(a)} {int(b)} {int(c)}" for a, b, c in model.elements]
    out.append(f"CELL_TYPES {m}")
    out += ["5"] * m                       # VTK_TRIANGLE
    out.append(f"POINT_DATA {n}")
    out.append("VECTORS displacement_m double")
    out += [f"{_f(ux)} {_f(uy)} 0.0" for ux, uy in result.displacement]
    out.append(f"CELL_DATA {m}")
    fields = {
        "sx_Pa": result.stress[:, 0], "sy_Pa": result.stress[:, 1],
        "txy_Pa": result.stress[:, 2], "sz_Pa": result.sigma_z,
        "von_mises_Pa": result.von_mises,
    }
    for name, arr in fields.items():
        out.append(f"SCALARS {name} double 1")
        out.append("LOOKUP_TABLE default")
        out += [_f(v) for v in arr]
    return "\n".join(out) + "\n"


def write_all(model: PlaneModel, result: PlaneResult, directory: str) -> dict:
    """Write nodal.csv, elements.csv, reactions.csv and result.vtk into `directory`."""
    os.makedirs(directory, exist_ok=True)
    files = {
        "nodal.csv": nodal_csv(model, result),
        "elements.csv": element_csv(model, result),
        "reactions.csv": reactions_csv(result),
        "result.vtk": to_vtk(model, result),
    }
    paths = {}
    for name, text in files.items():
        paths[name] = os.path.join(directory, name)
        with open(paths[name], "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    return paths
