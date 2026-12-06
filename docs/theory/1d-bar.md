# 1D axial bar: formulation and hand check (Phase 0 exit criterion)

**Element:** two nodes, one axial DOF each, linear displacement field.
`k = (EA/L) [[1, -1], [-1, 1]]`  (units: N/m)

**System:** `K u = F + R`, assembled as `K = sum_e K^(e)` (sparse, COO -> CSR).
Constraints by partitioning: `Kff uf = Ff - Kfc uc`. Reactions: `R = K u - F`.

**Recovery (raw element values, tension positive):**
`strain = (u_j - u_i)/(x_j - x_i)`, `stress = E * strain`, `N = A * stress`.

**Hand check** (examples/1d-bar/run.py): steel E = 200 GPa, A = 100 mm^2,
L = 1 m, P = 10 kN at the free end.
- `u_tip = P L / (E A) = 10e3 * 1 / (200e9 * 100e-6) = 0.5 mm`
- `sigma = P / A = 100 MPa`
- `R_wall = -P = -10 kN`

**Assumptions / limits:** linear elastic, small displacement, static, axial
only, SI internally (m, N, Pa). Not a beam/bending element.

**Verification:** tests/test_bar1d.py (uniform, stepped, statically
indeterminate, prescribed displacement, mesh independence, validation).
