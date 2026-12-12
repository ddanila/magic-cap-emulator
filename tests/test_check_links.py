import tempfile
import unittest
from pathlib import Path

from tools.check_links import errors


class LinkTests(unittest.TestCase):
    def test_local_files_anchors_and_ignored_examples(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            guide = root / "docs" / "guide.md"
            guide.parent.mkdir()
            guide.write_text("# A `code` example!\n# A code example\n")
            page = root / "README.md"
            page.write_text(
                "[ok](docs/guide.md#a-code-example-1) [web](https://example.org)\n"
                "`[example](missing)`\n```md\n[x](missing)\n```\n"
                "![image](missing.png)\n[x](docs/guide.md#unknown)\n"
            )
            self.assertEqual(list(errors(root, [page, guide])), [
                "README.md:6: missing local target: missing.png",
                "README.md:7: missing heading: docs/guide.md#unknown",
            ])
