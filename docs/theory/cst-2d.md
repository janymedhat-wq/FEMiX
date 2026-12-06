# 2D constant-strain triangle (CST)

**Element:** 3 nodes (counter-clockwise), 2 DOF per node, `u_e = [u1 v1 u2 v2 u3 v3]`.
Linear displacement field, so strain and stress are **constant** per element.

**Strain-displacement:** `eps = B u_e` with
`b1=y2-y3, b2=y3-y1, b3=y1-y2` and `c1=x3-x2, c2=x1-x3, c3=x2-x1`:

    B = 1/(2A) [ b1  0 b2  0 b3  0 ]
               [  0 c1  0 c2  0 c3 ]
               [ c1 b1 c2 b2 c3 b3 ]

**Strain convention:** `eps = [eps_x, eps_y, gamma_xy]`, with ENGINEERING shear
strain `gamma_xy = du/dy + dv/dx`. Stress: `[sigma_x, sigma_y, tau_xy]`.

**Constitutive matrices**
- Plane stress: `D = E/(1-nu^2) [[1,nu,0],[nu,1,0],[0,0,(1-nu)/2]]`
- Plane strain: `D = E/((1+nu)(1-2nu)) [[1-nu,nu,0],[nu,1-nu,0],[0,0,(1-2nu)/2]]`

**Element stiffness:** `k_e = t A B^T D B` (units N/m). Global assembly by sparse
COO -> CSR. Constraints by free/constrained partitioning
`Kff uf = Ff - Kfc uc` (no penalty). Reactions `R = K u - F`.

**Recovery:** `sigma = D B u_e` (raw element values, **not** averaged or extrapolated).
- Plane stress: `sigma_z = 0`.
- Plane strain: `sigma_z = nu (sigma_x + sigma_y)`.
- Von Mises uses all three normal components:
  `sqrt(0.5[(sx-sy)^2 + (sy-sz)^2 + (sz-sx)^2] + 3 txy^2)`.

**Equilibrium diagnostics:** loads + reactions are checked for force balance in x
and y and for moment balance about the origin (reported in `diagnostics.equilibrium`).

**Known limitations**
- CST is too stiff in bending (see docs/validation/cantilever-cst.md); it needs fine meshes.
- Linear elastic, small displacement, static only.
- Stresses are discontinuous between elements; do not read them as nodal values.
- Meshes must be counter-clockwise triangles; the validator rejects clockwise ones.
