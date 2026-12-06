"""2D cantilever (CST, plane stress) with CSV/VTK export.

Run from packages/femix-core:  python ../../examples/cantilever-beam/run.py
Open the .vtk output in ParaView to view displacement and stress.
"""
import os

from femix.core.plane_builders import cantilever_plate
from femix.io import write_all
from femix.solvers.plane_static import solve_plane_static

L, h, t, E, nu, P = 10.0, 1.0, 0.1, 200e9, 0.3, -1000.0
model = cantilever_plate((L, "m"), (h, "m"), (t, "m"), (200, "GPa"), nu, 80, 8, (P, "N"))
r = solve_plane_static(model)

tip = r.displacement[model.nodes[:, 0] > L - 1e-9, 1].mean()
ref = P * L**3 / (3 * E * (t * h**3 / 12))
print(f"mesh              : {model.n_nodes} nodes, {model.n_elements} CST elements")
print(f"tip deflection    : {tip*1e3:.4f} mm  (Euler-Bernoulli reference {ref*1e3:.4f} mm)")
print(f"max von Mises     : {r.von_mises.max()/1e6:.2f} MPa (raw element value)")
print(f"moment equilibrium: {r.diagnostics['equilibrium']['moment_relative']:.1e} (relative)")

out = os.path.join(os.path.dirname(__file__), "output")
for name, path in write_all(model, r, out).items():
    print("wrote", path)
