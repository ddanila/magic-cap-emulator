import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch

from tools.etherlink_startup import check


class StartupTests(unittest.TestCase):
    @patch("tools.etherlink_startup.subprocess.run")
    def test_requires_card_and_new_save_even_on_clean_exit(self, run):
        for marker, saved in ((False, True), (True, False), (True, True)):
            with self.subTest(marker=marker, saved=saved):
                def boot(command, *, cwd, **kwargs):
                    self.assertEqual(command[command.index("-pccard1") + 1], "3c589")
                    self.assertEqual(command[command.index("-networkprovider") + 1], "none")
                    state = cwd / "sta/datarover840/auto.sta"
                    self.assertFalse(state.exists())
                    if saved:
                        state.parent.mkdir(parents=True)
                        state.write_bytes(b"checkpoint")
                    return subprocess.CompletedProcess(command, 0, b"CARD_READY" if marker else b"")

                run.side_effect = boot
                if marker and saved:
                    check(Path("datarover"), Path("roms"))
                else:
                    with self.assertRaises(RuntimeError):
                        check(Path("datarover"), Path("roms"))
