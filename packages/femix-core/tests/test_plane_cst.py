"""Verification of the 2D CST solver: patch tests, closed-form cases, benchmark."""
import json
import math
import os
import tempfile
import unittest

import numpy as np

from femix.assembly.plane import assemble_plane_stiffness
from femix.core.plane_builders import cantilever_plate, plate_in_tension
from femix.core.plane_model import PlaneModel
from femix.elements.cst import cst_geometry, cst_stiffness
from femix.io import (dump_model_json, element_csv, load_model_json, nodal_csv,
                      reactions_csv, to_vtk, write_all)
from femix.materials.isotropic import plane_D
from femix.mesh.structured import rect_tri_mesh
from femix.solvers.plane_static import solve_plane_static
from femix.validation.checks import ModelValidationError

E, NU = 200e9, 0.3


def irregular_patch(condition):
    """3x3 node patch of 8 triangles with a displaced interior node."""
    mesh = rect_tri_mesh(1.0, 1.0, 2, 2)
    nodes = mesh.nodes.copy()
    nodes[4] = (0.55, 0.43)
    return nodes, mesh.elements


class TestElement(unittest.TestCase):
    def test_hand_calculated_right_triangle(self):
        # nodes (0,0),(1,0),(0,1); E=1, nu=0, t=1 plane stress: k00=3/4, k02=-1/2
        nodes = np.array([[0, 0], [1, 0], [0, 1.0]])
        el = np.array([[0, 1, 2]])
        area, B = cst_geometry(nodes, el)
        self.assertAlmostEqual(area[0], 0.5)
        D = plane_D([1.0], [0.0], "plane_stress")
        k = cst_stiffness(B, D, area, np.array([1.0]))[0]
        self.assertAlmostEqual(k[0, 0], 0.75)
        self.assertAlmostEqual(k[0, 2], -0.5)

    def test_symmetric_psd_with_three_rigid_body_modes(self):
        nodes = np.array([[0.1, 0.0], [1.3, 0.2], [0.4, 0.9]])
        el = np.array([[0, 1, 2]])
        area, B = cst_geometry(nodes, el)
        for cond in ("plane_stress", "plane_strain"):
            D = plane_D([E], [NU], cond)
            k = cst_stiffness(B, D, area, np.array([0.01]))[0]
            np.testing.assert_allclose(k, k.T, rtol=1e-12)
            w = np.linalg.eigvalsh(k)
            self.assertEqual(int((w < 1e-9 * w.max()).sum()), 3)
            self.assertTrue(np.all(w > -1e-9 * w.max()))

    def test_constitutive_matrices(self):
        Dps = plane_D([E], [NU], "plane_stress")[0]
        np.testing.assert_allclose(Dps[0, 0], E / (1 - NU**2), rtol=1e-12)
        np.testing.assert_allclose(Dps[2, 2], E / (2 * (1 + NU)), rtol=1e-12)  # = G
        Dpe = plane_D([E], [NU], "plane_strain")[0]
        np.testing.assert_allclose(Dpe[0, 0], E * (1 - NU) / ((1 + NU) * (1 - 2 * NU)),
                                   rtol=1e-12)
        np.testing.assert_allclose(Dpe[2, 2], E / (2 * (1 + NU)), rtol=1e-12)  # = G


class TestGlobal(unittest.TestCase):
    def test_symmetric_and_rigid_body_null_space(self):
        m = plate_in_tension((2, "m"), (1, "m"), (10, "mm"), (200, "GPa"), NU, 4, 2, (1, "MPa"))
        K = assemble_plane_stiffness(m)
        self.assertLess(abs(K - K.T).max(), 1e-6 * abs(K).max())
        x, y = m.nodes[:, 0], m.nodes[:, 1]
        for mode in (np.tile([1.0, 0.0], m.n_nodes),
                     np.tile([0.0, 1.0], m.n_nodes),
                     np.column_stack([-y, x]).ravel()):
            self.assertLess(np.linalg.norm(K @ mode), 1e-6 * abs(K).max())


class TestPatch(unittest.TestCase):
    def _patch(self, condition, field):
        nodes, el = irregular_patch(condition)
        a0, a1, a2, b0, b1, b2 = field
        uex = a0 + a1 * nodes[:, 0] + a2 * nodes[:, 1]
        vex = b0 + b1 * nodes[:, 0] + b2 * nodes[:, 1]
        pres = {}
        for n in range(9):
            if n != 4:
                pres[(n, 0)] = uex[n]
                pres[(n, 1)] = vex[n]
        m = PlaneModel(nodes, el, E, NU, 0.01, condition, pres, {})
        r = solve_plane_static(m)
        return m, r, uex, vex

    def test_patch_linear_fields_reproduced_exactly(self):
        fields = [(1e-4, 2e-3, -1e-3, -2e-4, 5e-4, 3e-3),    # general
                  (0, 0, 1e-3, 0, 0, 0),                     # pure shear u = gamma*y
                  (0, 1e-3, 0, 0, 0, 0)]                     # uniaxial strain
        for cond in ("plane_stress", "plane_strain"):
            for f in fields:
                m, r, uex, vex = self._patch(cond, f)
                np.testing.assert_allclose(r.displacement[4], [uex[4], vex[4]], atol=1e-14)
                eps = np.array([f[1], f[5], f[2] + f[4]])
                D = plane_D([E], [NU], cond)[0]
                np.testing.assert_allclose(r.strain, np.tile(eps, (8, 1)), atol=1e-12)
                np.testing.assert_allclose(r.stress, np.tile(D @ eps, (8, 1)),
                                           rtol=1e-9, atol=1e-3)

    def test_pure_shear_stress_is_G_gamma(self):
        _, r, _, _ = self._patch("plane_stress", (0, 0, 1e-3, 0, 0, 0))
        G = E / (2 * (1 + NU))
        np.testing.assert_allclose(r.stress[:, 2], G * 1e-3, rtol=1e-9)
        np.testing.assert_allclose(r.stress[:, :2], 0.0, atol=1e-3)


class TestUniaxial(unittest.TestCase):
    sigma, L, h = 100e6, 2.0, 1.0

    def _run(self, cond):
        m = plate_in_tension((self.L, "m"), (self.h, "m"), (10, "mm"), (200, "GPa"), NU,
                             6, 3, (self.sigma, "Pa"), condition=cond)
        r = solve_plane_static(m)
        right = m.nodes[:, 0] > self.L - 1e-9
        return m, r, right

    def test_plane_stress(self):
        m, r, right = self._run("plane_stress")
        np.testing.assert_allclose(r.stress[:, 0], self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.stress[:, 1:], 0.0, atol=1e-2)
        np.testing.assert_allclose(r.displacement[right, 0], self.sigma * self.L / E, rtol=1e-9)
        top = m.nodes[:, 1] > self.h - 1e-9
        bot = m.nodes[:, 1] < 1e-9
        dv = r.displacement[top, 1].mean() - r.displacement[bot, 1].mean()
        self.assertAlmostEqual(dv, -NU * self.sigma / E * self.h, delta=1e-15)
        np.testing.assert_allclose(r.von_mises, self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.sigma_z, 0.0)

    def test_plane_strain(self):
        m, r, right = self._run("plane_strain")
        np.testing.assert_allclose(r.stress[:, 0], self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.displacement[right, 0],
                                   self.sigma * self.L * (1 - NU**2) / E, rtol=1e-9)
        np.testing.assert_allclose(r.sigma_z, NU * self.sigma, rtol=1e-9)
        np.testing.assert_allclose(r.von_mises, self.sigma * math.sqrt(1 - NU + NU**2),
                                   rtol=1e-9)

    def test_reactions_and_equilibrium(self):
        m, r, _ = self._run("plane_stress")
        P = self.sigma * 0.01 * self.h
        rx = sum(v for (n, c), v in r.reactions.items() if c == 0)
        self.assertAlmostEqual(rx, -P, delta=1e-6 * P)
        eq = r.diagnostics["equilibrium"]
        self.assertLess(eq["force_relative"], 1e-12)
        self.assertLess(eq["moment_relative"], 1e-12)


class TestCantileverBenchmark(unittest.TestCase):
    """CST is known to be too stiff in bending. We document the error, not hide it.

    Reference: Euler-Bernoulli tip deflection P L^3 / (3 E I). Measured ratios of the
    FE tip deflection to this reference are recorded in docs/validation/cantilever-cst.md.
    """

    L, h, t, P = 10.0, 1.0, 0.1, -1000.0

    def tip_ratio(self, nx, ny):
        m = cantilever_plate((self.L, "m"), (self.h, "m"), (self.t, "m"), (200, "GPa"),
                             NU, nx, ny, (self.P, "N"))
        r = solve_plane_static(m)
        tip = r.displacement[m.nodes[:, 0] > self.L - 1e-9, 1].mean()
        I = self.t * self.h**3 / 12
        self.assertLess(r.diagnostics["equilibrium"]["moment_relative"], 1e-9)
        return tip / (self.P * self.L**3 / (3 * E * I))

    def test_converges_from_below(self):
        ratios = [self.tip_ratio(*n) for n in [(10, 1), (20, 2), (40, 4), (80, 8), (160, 16)]]
        self.assertTrue(all(b > a for a, b in zip(ratios, ratios[1:])))   # monotone
        self.assertTrue(all(r < 1.0 for r in ratios))                     # too stiff
        self.assertTrue(0.20 < ratios[0] < 0.26)                          # coarse: ~77% error
        self.assertTrue(0.98 < ratios[-1] < 1.01)                         # fine: <2% error


class TestValidation(unittest.TestCase):
    def base(self, **kw):
        args = dict(nodes=[[0, 0], [1, 0], [0, 1]], elements=[[0, 1, 2]], E=E, nu=NU,
                    thickness=0.01, condition="plane_stress",
                    prescribed={(0, 0): 0.0, (0, 1): 0.0, (1, 1): 0.0},
                    loads={(2, 0): 1.0})
        args.update(kw)
        return PlaneModel(**args)

    def bad(self, **kw):
        with self.assertRaises(ModelValidationError):
            solve_plane_static(self.base(**kw))

    def test_valid_base_solves(self):
        solve_plane_static(self.base())

    def test_clockwise_and_degenerate(self):
        self.bad(elements=[[0, 2, 1]])
        self.bad(nodes=[[0, 0], [1, 0], [2, 0]])

    def test_material_and_geometry(self):
        self.bad(nu=0.5)
        self.bad(nu=-1.0)
        self.bad(E=-1.0)
        self.bad(thickness=0.0)
        self.bad(condition="axisymmetric")
        self.bad(elements=[[0, 1, 9]])
        self.bad(nodes=[[0, 0], [1, 0], [0, 1], [5, 5]])      # orphan node

    def test_supports(self):
        self.bad(prescribed={})
        self.bad(prescribed={(0, 0): 0.0, (0, 1): 0.0})                  # rotation free
        self.bad(prescribed={(0, 0): 0.0, (0, 1): 0.0, (1, 0): 0.0})     # node1 on x axis
        self.bad(prescribed={(0, 2): 0.0})                               # bad component
        self.bad(loads={(7, 0): 1.0})

    def test_unsupported_component(self):
        nodes = [[0, 0], [1, 0], [0, 1], [5, 5], [6, 5], [5, 6]]
        self.bad(nodes=nodes, elements=[[0, 1, 2], [3, 4, 5]])


class TestExportImport(unittest.TestCase):
    def setUp(self):
        self.m = cantilever_plate((2, "m"), (1, "m"), (10, "mm"), (200, "GPa"), NU, 4, 2,
                                  (-1, "kN"))
        self.r = solve_plane_static(self.m)

    def test_csv(self):
        n = nodal_csv(self.m, self.r).strip().split("\n")
        e = element_csv(self.m, self.r).strip().split("\n")
        rc = reactions_csv(self.r).strip().split("\n")
        self.assertEqual(len(n), 1 + self.m.n_nodes)
        self.assertEqual(len(e), 1 + self.m.n_elements)
        self.assertEqual(len(rc), 1 + len(self.r.reactions))
        self.assertEqual(n[0], "node,x_m,y_m,ux_m,uy_m")

    def test_csv_values_match_result(self):
        row = nodal_csv(self.m, self.r).strip().split("\n")[1 + 7].split(",")
        self.assertEqual(float(row[4]), self.r.displacement[7, 1])

    def test_vtk_structure(self):
        lines = to_vtk(self.m, self.r).strip().split("\n")
        n, k = self.m.n_nodes, self.m.n_elements
        self.assertEqual(lines[0], "# vtk DataFile Version 3.0")
        self.assertIn(f"POINTS {n} double", lines)
        self.assertIn(f"CELLS {k} {4 * k}", lines)
        self.assertIn(f"CELL_TYPES {k}", lines)
        self.assertIn(f"POINT_DATA {n}", lines)
        self.assertIn(f"CELL_DATA {k}", lines)
        p0 = lines.index(f"POINTS {n} double") + 1
        pts = np.array([[float(v) for v in ln.split()] for ln in lines[p0:p0 + n]])
        np.testing.assert_allclose(pts[:, :2], self.m.nodes)
        d0 = lines.index("VECTORS displacement_m double") + 1
        disp = np.array([[float(v) for v in ln.split()] for ln in lines[d0:d0 + n]])
        np.testing.assert_allclose(disp[:, :2], self.r.displacement)
        c0 = lines.index(f"CELLS {k} {4 * k}") + 1
        cells = np.array([[int(v) for v in ln.split()] for ln in lines[c0:c0 + k]])
        np.testing.assert_array_equal(cells[:, 1:], self.m.elements)
        i = lines.index("SCALARS von_mises_Pa double 1")
        vm = [float(v) for v in lines[i + 2:i + 2 + k]]
        np.testing.assert_allclose(vm, self.r.von_mises)

    def test_all_csv_cells_parse_as_numbers(self):
        for text in (nodal_csv(self.m, self.r), element_csv(self.m, self.r)):
            for line in text.strip().split("\n")[1:]:
                [float(v) for v in line.split(",")]
        for line in reactions_csv(self.r).strip().split("\n")[1:]:
            node, comp, val = line.split(",")
            int(node), float(val)
            self.assertIn(comp, ("x", "y"))

    def test_write_all(self):
        with tempfile.TemporaryDirectory() as d:
            paths = write_all(self.m, self.r, d)
            self.assertEqual(set(paths), {"nodal.csv", "elements.csv", "reactions.csv",
                                          "result.vtk"})
            self.assertTrue(all(os.path.getsize(p) > 0 for p in paths.values()))

    def test_model_json_round_trip(self):
        m2 = load_model_json(dump_model_json(self.m))
        np.testing.assert_array_equal(m2.nodes, self.m.nodes)
        np.testing.assert_array_equal(m2.elements, self.m.elements)
        self.assertEqual(m2.prescribed, self.m.prescribed)
        self.assertEqual(m2.loads, self.m.loads)
        r2 = solve_plane_static(m2)
        np.testing.assert_allclose(r2.displacement, self.r.displacement)

    def test_model_json_rejects_bad_files(self):
        good = json.loads(dump_model_json(self.m))
        for mutate in (lambda d: d.update(units={"length": "mm", "force": "N", "stress": "Pa"}),
                       lambda d: d.update(schema_version="9.9"),
                       lambda d: d.update(schema="other"),
                       lambda d: d.pop("nodes")):
            d = json.loads(json.dumps(good))
            mutate(d)
            with self.assertRaises(ModelValidationError):
                load_model_json(json.dumps(d))
        with self.assertRaises(ModelValidationError):
            load_model_json("not json")

    def test_result_dict_is_versioned_and_json_safe(self):
        d = self.r.to_dict()
        self.assertEqual(d["schema_version"], "1.0")
        self.assertEqual(d["fields"]["stress"]["unit"], "Pa")
        json.dumps(d)


if __name__ == "__main__":
    unittest.main()
