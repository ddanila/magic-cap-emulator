import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from xml.etree import ElementTree as ET

from tools import check


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.xml = ET.Element("mame")
        for model, rom in check.ROM_NAMES.items():
            machine = ET.SubElement(self.xml, "machine", name=model)
            ET.SubElement(machine, "chip", type="cpu", tag="maincpu", name="Toshiba R3900")
            ET.SubElement(machine, "display", tag="screen", type="lcd", width="480", height="320")
            ET.SubElement(machine, "rom", region="maincpu", name=rom)

    def test_driver_metadata(self):
        check.check_machines(ET.tostring(self.xml))

    def test_missing_machine(self):
        self.xml.remove(self.xml[0])
        with self.assertRaisesRegex(ValueError, "datarover840: missing"):
            check.check_machines(ET.tostring(self.xml))

    def test_invalid_configuration(self):
        for tag in ("chip", "display", "rom"):
            with self.subTest(tag=tag):
                machine = self.xml[0]
                node = machine.find(tag)
                machine.remove(node)
                with self.assertRaisesRegex(ValueError, f"missing {tag}"):
                    check.check_machines(ET.tostring(self.xml))
                machine.append(node)

    @patch("tools.check.shutil.which", return_value=None)
    def test_preflight_reports_multiple_missing_dependencies(self, which):
        with tempfile.TemporaryDirectory() as tmp:
            errors = check.prerequisites("preflight", Path(tmp))
        self.assertIn("pkg-config", errors)
        self.assertIn("make", errors)
        self.assertTrue(any("DataRover driver" in error for error in errors))

    def test_driver_age_is_advisory(self):
        import os
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            driver = root / "src/mame/skeleton/datarover.cpp"
            driver.parent.mkdir(parents=True)
            driver.touch()
            binary = root / "datarover"
            binary.touch()
            os.utime(binary, (1, 1))
            self.assertIn("older than", check.checkout_warnings(root)[0])
            os.utime(driver, (0, 0))
            self.assertEqual(check.checkout_warnings(root), [])

    @patch("tools.check.subprocess.run")
    def test_warn_about_unexpected_branch(self, run):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / ".git").touch()
            run.return_value.stdout = "master\n"
            self.assertIn("master", check.checkout_warnings(root)[0])
            for branch in ("custom\n", ""):
                run.return_value.stdout = branch
                self.assertEqual(check.checkout_warnings(root), [])
