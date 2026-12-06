"""Verification of the 1D bar solver against closed-form solutions."""
import math
import unittest

import numpy as np

from femix.assembly import assemble_stiffness
from femix.core import BarModel, uniform_bar
from femix.elements import bar_stiffness
from femix.solvers import solve_linear_static
from femix.units import UnitError, to_si
from femix.validation import ModelValidationError

E, A, L, P = 200e9, 100e-6, 1.0, 10e3   # Pa, m^2, m, N


class TestElement(unittest.TestCase):
    def test_stiffness_matrix(self):
        k = bar_stiffness(E, A, L)
        np.testing.assert_allclose(k, (E * A / L) * np.array([[1, -1], [-1, 1]]))
        self.assertAlmostEqual(np.linalg.det(k), 0.0, places=6)  # rigid-body mode


class TestAssembly(unittest.TestCase):
    def test_symmetric_and_zero_row_sums(self):
        m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), n_elements=7)
        K = assemble_stiffness(m).toarray()
        np.testing.assert_allclose(K, K.T)
        np.testing.assert_allclose(K.sum(axis=1), 0.0, atol=1e-6)

    def test_shared_node_accumulates(self):
        m = BarModel(x=[0, 1, 3], connectivity=[[0, 1], [1, 2]], E=[1, 1], A=[1, 1],
                     prescribed={0: 0.0})
        K = assemble_stiffness(m).toarray()
        self.assertAlmostEqual(K[1, 1], 1.0 / 1 + 1.0 / 2)


class TestAnalytical(unittest.TestCase):
    def test_fixed_free_tip_load(self):
        m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), 1, tip_load=(10, "kN"))
        r = solve_linear_static(m)
        self.assertAlmostEqual(r.displacement[1], P * L / (E * A), delta=1e-15)
        self.assertAlmostEqual(r.stress[0], P / A, delta=1e-3)
        self.assertAlmostEqual(r.reactions[0], -P, delta=1e-6)

    def test_mesh_independence_for_uniform_bar(self):
        # linear elements are exact for a uniform bar with nodal loads
        for n in (1, 2, 5, 50):
            m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), n, tip_load=(10, "kN"))
            r = solve_linear_static(m)
            self.assertAlmostEqual(r.displacement[-1], P * L / (E * A), delta=1e-14)
            np.testing.assert_allclose(r.axial_force, P, rtol=1e-9)

    def test_stepped_bar(self):
        # two segments in series, different area: u_tip = P L1/(E A1) + P L2/(E A2)
        A1, A2, L1, L2 = 200e-6, 100e-6, 0.6, 0.4
        m = BarModel(x=[0, L1, L1 + L2], connectivity=[[0, 1], [1, 2]], E=[E, E],
                     A=[A1, A2], prescribed={0: 0.0}, loads={2: P})
        r = solve_linear_static(m)
        self.assertAlmostEqual(r.displacement[2], P * L1 / (E * A1) + P * L2 / (E * A2),
                               delta=1e-14)
        self.assertAlmostEqual(r.stress[0], P / A1, delta=1e-3)
        self.assertAlmostEqual(r.stress[1], P / A2, delta=1e-3)

    def test_statically_indeterminate_both_ends_fixed(self):
        # load P at distance a from left wall, b from right wall
        a, b = 0.3, 0.7
        m = BarModel(x=[0, a, a + b], connectivity=[[0, 1], [1, 2]], E=[E, E], A=[A, A],
                     prescribed={0: 0.0, 2: 0.0}, loads={1: P})
        r = solve_linear_static(m)
        self.assertAlmostEqual(r.reactions[0], -P * b / (a + b), delta=1e-6)
        self.assertAlmostEqual(r.reactions[2], -P * a / (a + b), delta=1e-6)
        self.assertLess(r.diagnostics["equilibrium_relative"], 1e-12)

    def test_prescribed_displacement(self):
        # support settlement: right end pushed by d, no loads
        d = 1e-3
        m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), 4)
        m = BarModel(m.x, m.connectivity, m.E, m.A, prescribed={0: 0.0, 4: d})
        r = solve_linear_static(m)
        np.testing.assert_allclose(r.strain, d / L, rtol=1e-9)
        self.assertAlmostEqual(r.reactions[4], E * A * d / L, delta=1e-3)
        self.assertAlmostEqual(r.reactions[0], -E * A * d / L, delta=1e-3)

    def test_compression_sign(self):
        m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), 3, tip_load=(-10, "kN"))
        r = solve_linear_static(m)
        self.assertTrue(np.all(r.stress < 0))
        self.assertTrue(r.displacement[-1] < 0)

    def test_result_dict_is_versioned(self):
        m = uniform_bar((1, "m"), (100, "mm2"), (200, "GPa"), 2, tip_load=(10, "kN"))
        d = solve_linear_static(m).to_dict()
        self.assertEqual(d["schema_version"], "1.0")
        self.assertEqual(d["fields"]["stress"]["unit"], "Pa")


class TestValidation(unittest.TestCase):
    def base(self, **kw):
        args = dict(x=[0, 1], connectivity=[[0, 1]], E=[E], A=[A],
                    prescribed={0: 0.0}, loads={1: P})
        args.update(kw)
        return BarModel(**args)

    def test_no_supports(self):
        with self.assertRaises(ModelValidationError):
            solve_linear_static(self.base(prescribed={}))

    def test_unsupported_component(self):
        m = BarModel(x=[0, 1, 2, 3], connectivity=[[0, 1], [2, 3]], E=[E, E], A=[A, A],
                     prescribed={0: 0.0})
        with self.assertRaises(ModelValidationError):
            solve_linear_static(m)

    def test_bad_properties(self):
        for bad in (dict(E=[-1.0]), dict(A=[0.0]), dict(E=[math.nan])):
            with self.assertRaises(ModelValidationError):
                solve_linear_static(self.base(**bad))

    def test_geometry_and_references(self):
        with self.assertRaises(ModelValidationError):
            solve_linear_static(self.base(x=[0, 0]))                # zero length
        with self.assertRaises(ModelValidationError):
            solve_linear_static(self.base(loads={5: 1.0}))          # missing node
        with self.assertRaises(ModelValidationError):
            solve_linear_static(self.base(connectivity=[[0, 7]]))   # bad connectivity

    def test_orphan_node(self):
        with self.assertRaises(ModelValidationError):
            solve_linear_static(self.base(x=[0, 1, 2]))


class TestUnits(unittest.TestCase):
    def test_conversions(self):
        self.assertAlmostEqual(to_si("length", 250, "mm"), 0.25)
        self.assertAlmostEqual(to_si("force", 10, "kN"), 1e4)
        self.assertAlmostEqual(to_si("stress", 200, "GPa"), 2e11)
        self.assertAlmostEqual(to_si("area", 100, "mm2"), 1e-4)

    def test_unknown_unit_is_an_error(self):
        with self.assertRaises(UnitError):
            to_si("force", 1, "lbf")


if __name__ == "__main__":
    unittest.main()
