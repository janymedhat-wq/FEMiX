"""Fixed-free steel bar, 10 kN tip load. Compare with hand calculation."""
from femix.core import uniform_bar
from femix.solvers import solve_linear_static

m = uniform_bar(length=(1.0, "m"), area=(100, "mm2"), E=(200, "GPa"),
                n_elements=4, tip_load=(10, "kN"))
r = solve_linear_static(m)
print(f"tip displacement : {r.displacement[-1]*1e3:.4f} mm   (hand: {10e3*1/(200e9*100e-6)*1e3:.4f} mm)")
print(f"axial stress     : {r.stress[0]/1e6:.2f} MPa   (hand: {10e3/100e-6/1e6:.2f} MPa)")
print(f"reaction at wall : {r.reactions[0]/1e3:.3f} kN")
print(f"equilibrium resid: {r.diagnostics['equilibrium_residual_N']:.2e} N")
