"""Tests for the framework-free API layer (the FastAPI wiring is a thin mapping)."""
import json
import unittest

import numpy as np

import femix_api  # noqa: F401  (bootstraps the femix import path)
from femix_api import service
from femix_api.service import ApiError

NU = 0.3


def q(v, u):
    return {"value": v, "unit": u}


class TestHealth(unittest.TestCase):
    def test_health(self):
        h = service.health()
        self.assertEqual(h["status"], "ok")
        self.assertEqual(h["solver"]["name"], "femix-core")
        self.assertEqual(h["limits"]["max_elements"], service.MAX_ELEMENTS)


class TestCantilever(unittest.TestCase):
    def test_defaults_build_a_valid_model(self):
        r = service.make_cantilever(None)
        self.assertEqual(r["stats"]["n_elements"], 2 * 80 * 8)
        self.assertEqual(r["model"]["schema"], "femix.plane_model")
        self.assertTrue(service.validate_model(r["model"])["valid"])
        json.dumps(r)

    def test_units_are_converted_not_assumed(self):
        a = service.make_cantilever({"nx": 4, "ny": 2, "length": q(10, "m"),
                                     "height": q(1, "m"), "thickness": q(0.1, "m")})
        b = service.make_cantilever({"nx": 4, "ny": 2, "length": q(10000, "mm"),
                                     "height": q(1000, "mm"), "thickness": q(100, "mm"),
                                     "E": q(200000, "MPa"), "tip_force": q(-1, "kN")})
        np.testing.assert_allclose(a["model"]["nodes"], b["model"]["nodes"])
        np.testing.assert_allclose(a["model"]["material"]["E"], b["model"]["material"]["E"])
        self.assertEqual(a["model"]["loads"], b["model"]["loads"])

    def test_rejects_bad_parameters(self):
        bad = [{"length": q(10, "furlong")}, {"length": q(-1, "m")}, {"length": 5},
               {"nu": 0.5}, {"nu": "x"}, {"nx": 0}, {"nx": 1.5}, {"nx": True},
               {"condition": "axisymmetric"}, {"E": q(float("nan"), "GPa")}]
        for params in bad:
            with self.assertRaises(ApiError, msg=str(params)) as cm:
                service.make_cantilever(params)
            self.assertIn(cm.exception.status, (413, 422), msg=str(params))

    def test_size_limit(self):
        with self.assertRaises(ApiError) as cm:
            service.make_cantilever({"nx": 200, "ny": 200})       # 80,000 elements
        self.assertEqual((cm.exception.status, cm.exception.code), (413, "model_too_large"))

    def test_body_must_be_object(self):
        with self.assertRaises(ApiError) as cm:
            service.make_cantilever([1, 2])
        self.assertEqual(cm.exception.status, 400)


class TestSolve(unittest.TestCase):
    def test_matches_direct_solver_and_beam_theory_trend(self):
        built = service.make_cantilever({"nx": 40, "ny": 4})
        r = service.solve_plane(built["model"])
        res = r["result"]
        self.assertEqual(r["api_version"], "1.0")
        self.assertEqual(res["status"], "completed")
        self.assertEqual(res["condition"], "plane_stress")
        # tip deflection / Euler-Bernoulli = 0.827 for 40x4 (docs/validation)
        nodes = np.array(built["model"]["nodes"])
        disp = np.array(res["fields"]["displacement"]["values"])
        tip = disp[nodes[:, 0] > 10 - 1e-9, 1].mean()
        eb = -1000.0 * 10**3 / (3 * 200e9 * (0.1 * 1**3 / 12))
        self.assertAlmostEqual(tip / eb, 0.8268, places=3)
        self.assertLess(res["diagnostics"]["equilibrium"]["moment_relative"], 1e-9)
        self.assertGreater(r["timing"]["solve_s"], 0)
        json.dumps(r)

    def test_reactions_listed(self):
        built = service.make_cantilever({"nx": 4, "ny": 2})
        rx = service.solve_plane(built["model"])["result"]["reactions"]
        self.assertEqual(len(rx), 2 * 3)                      # clamped left edge: 3 nodes x 2
        self.assertAlmostEqual(sum(e["value"] for e in rx if e["component"] == "y"), 1000.0,
                               places=6)

    def test_invalid_models_become_422(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["supports"] = []
        with self.assertRaises(ApiError) as cm:
            service.solve_plane(doc)
        self.assertEqual((cm.exception.status, cm.exception.code), (422, "invalid_model"))
        with self.assertRaises(ApiError) as cm:
            service.solve_plane([1])
        self.assertEqual(cm.exception.status, 400)
        with self.assertRaises(ApiError) as cm:
            service.solve_plane({"schema": "nope"})
        self.assertEqual(cm.exception.code, "invalid_model")


class TestValidate(unittest.TestCase):
    def test_valid(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        v = service.validate_model(doc)
        self.assertTrue(v["valid"])
        self.assertEqual(v["stats"]["n_elements"], 4)

    def test_invalid_is_reported_not_raised(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["elements"][0] = list(reversed(doc["elements"][0]))   # clockwise
        v = service.validate_model(doc)
        self.assertFalse(v["valid"])
        self.assertIn("clockwise", v["errors"][0])
        self.assertIsNotNone(v["stats"])

    def test_wrong_units_file_reported(self):
        doc = service.make_cantilever({"nx": 2, "ny": 1})["model"]
        doc["units"] = {"length": "mm", "force": "N", "stress": "Pa"}
        v = service.validate_model(doc)
        self.assertFalse(v["valid"])
        self.assertIn("units", v["errors"][0])
        self.assertIsNone(v["stats"])

    def test_non_object_is_400(self):
        with self.assertRaises(ApiError) as cm:
            service.validate_model("text")
        self.assertEqual(cm.exception.status, 400)


class TestExport(unittest.TestCase):
    def setUp(self):
        self.doc = service.make_cantilever({"nx": 4, "ny": 2})["model"]

    def test_all_formats(self):
        for fmt, header in (("nodal_csv", "node,x_m,y_m,ux_m,uy_m"),
                            ("elements_csv", "element,n1,n2,n3"),
                            ("reactions_csv", "node,component,reaction_N"),
                            ("vtk", "# vtk DataFile Version 3.0")):
            name, media, text = service.export_file(self.doc, fmt)
            self.assertTrue(text.startswith(header), msg=fmt)
            self.assertTrue(name.startswith("femix_"))
            self.assertNotIn("np.float64", text)

    def test_unknown_format(self):
        with self.assertRaises(ApiError) as cm:
            service.export_file(self.doc, "pdf")
        self.assertEqual((cm.exception.status, cm.exception.code), (404, "unknown_format"))


class TestTensionPlate(unittest.TestCase):
    def test_defaults_and_exact_solution(self):
        built = service.make_tension_plate(None)
        self.assertEqual(built["stats"]["n_elements"], 2 * 20 * 10)
        r = service.solve_plane(built["model"])["result"]
        stress = np.array(r["fields"]["stress"]["values"])
        np.testing.assert_allclose(stress[:, 0], 100e6, rtol=1e-9)        # sx = applied traction
        np.testing.assert_allclose(r["fields"]["von_mises"]["values"], 100e6, rtol=1e-9)
        nodes = np.array(built["model"]["nodes"])
        disp = np.array(r["fields"]["displacement"]["values"])
        np.testing.assert_allclose(disp[nodes[:, 0] > 2 - 1e-9, 0], 100e6 * 2 / 200e9, rtol=1e-9)

    def test_units_and_material(self):
        a = service.make_tension_plate({"nx": 4, "ny": 2, "traction": q(100, "MPa"),
                                        "E": q(68.9, "GPa"), "nu": 0.33})
        b = service.make_tension_plate({"nx": 4, "ny": 2, "traction": q(100000, "kPa"),
                                        "E": q(68900, "MPa"), "nu": 0.33,
                                        "thickness": q(10, "mm")})
        self.assertEqual(a["model"]["loads"], b["model"]["loads"])
        np.testing.assert_allclose(a["model"]["material"]["E"], b["model"]["material"]["E"])

    def test_plane_strain_changes_the_answer(self):
        base = {"nx": 4, "ny": 2}
        ps = service.solve_plane(service.make_tension_plate(base)["model"])["result"]
        pe = service.solve_plane(service.make_tension_plate({**base, "condition": "plane_strain"})["model"])["result"]
        self.assertEqual(pe["condition"], "plane_strain")
        sz = np.array(pe["fields"]["sigma_z"]["values"])
        np.testing.assert_allclose(sz, 0.3 * 100e6, rtol=1e-9)             # sigma_z = nu*sigma_x
        self.assertTrue(np.allclose(ps["fields"]["sigma_z"]["values"], 0.0))

    def test_bad_parameters(self):
        for params in ({"traction": q(100, "psi")}, {"traction": 5}, {"length": q(0, "m")},
                       {"nx": 0}, {"nu": 0.5}):
            with self.assertRaises(ApiError, msg=str(params)):
                service.make_tension_plate(params)
        with self.assertRaises(ApiError) as cm:
            service.make_tension_plate({"nx": 300, "ny": 300})
        self.assertEqual(cm.exception.status, 413)


if __name__ == "__main__":
    unittest.main()
