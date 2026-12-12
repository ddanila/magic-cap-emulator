import contextlib
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import core_parity


class CoreParityTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.binary = self.root / "datarover"
        self.args = ["--mame", str(self.binary), "--rompath", str(self.root)]

    @patch.object(core_parity, "run_side")
    def test_missing_shim_stops_before_either_boot(self, run_side):
        for contents in (b"SDL2", b"DATAROVER_CORE_DUMP", b"DATAROVER_CORE_FRAMES"):
            with self.subTest(contents=contents):
                self.binary.write_bytes(contents)
                with contextlib.redirect_stderr(io.StringIO()) as errors:
                    self.assertEqual(core_parity.main(self.args), 2)
                self.assertIn("SDL3", errors.getvalue())
                run_side.assert_not_called()

    @patch.object(core_parity, "run_gate", return_value=1)
    def test_shim_build_propagates_comparison_failure(self, run_gate):
        self.binary.write_bytes(b"DATAROVER_CORE_FRAMES\0DATAROVER_CORE_DUMP\0")
        keep = self.root / "results"
        args = self.args + ["--keepdir", str(keep), "--frames", "60", "--timeout", "8"]
        self.assertEqual(core_parity.main(args), 1)
        run_gate.assert_called_once_with(
            self.binary.resolve(), self.root.resolve(), keep.resolve(), 60, 8
        )
