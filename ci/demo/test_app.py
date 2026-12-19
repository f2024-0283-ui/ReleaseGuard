import unittest
from app import response


class HealthTest(unittest.TestCase):
    def test_health(self):
        self.assertEqual(response("/health"), (200, {"status": "ok"}))

    def test_unknown_path(self):
        self.assertEqual(response("/missing")[0], 404)
