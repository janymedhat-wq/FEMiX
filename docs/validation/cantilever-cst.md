# Benchmark: cantilever, CST, plane stress

Setup (examples/cantilever-beam, tests/test_plane_cst.py::TestCantileverBenchmark):
L = 10 m, h = 1 m, t = 0.1 m, E = 200 GPa, nu = 0.3, tip force P = 1 kN total,
distributed over the right-edge nodes (trapezoid weights), left edge fully clamped.

Reference: Euler-Bernoulli `delta = P L^3 / (3 E I)`, `I = t h^3 / 12` -> 0.2 mm.
(Shear deformation adds roughly 1% for this slenderness, so the exact 2D elasticity
answer is slightly larger than the reference.)

| Mesh (nx x ny) | Triangles | tip deflection / reference |
|---------------:|----------:|---------------------------:|
| 10 x 1   |    20 | 0.231 |
| 20 x 2   |    80 | 0.542 |
| 40 x 4   |   320 | 0.827 |
| 80 x 8   |  1280 | 0.954 |
| 160 x 16 |  5120 | 0.992 |

Findings
- The solution converges monotonically **from below**: CST is too stiff in bending.
- A coarse mesh is badly wrong (about 77% too stiff with one element through the depth).
  Do not trust CST results on coarse meshes for bending-dominated problems.
- Moment equilibrium of loads + reactions holds to round-off at every refinement.

Exact-solution checks (to round-off): linear patch tests (irregular mesh, plane stress
and plane strain), uniaxial tension, pure shear.
