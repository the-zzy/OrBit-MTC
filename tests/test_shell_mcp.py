import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from agent import shell_mcp


class GitToolTests(unittest.TestCase):
    def test_git_passes_path_scope(self):
        with patch.object(shell_mcp, "_git_exe", return_value="git.exe"), \
             patch.object(shell_mcp, "_run", return_value="") as run:
            shell_mcp.git("status", path="library/jiban")

        self.assertIn("--", run.call_args.args[1])
        self.assertIn("library/jiban", run.call_args.args[1])

    def test_long_status_is_capped_and_written_to_file(self):
        output = "\n".join(f" M library/jiban/func_{index:05d}/object.json" for index in range(5000))
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(shell_mcp, "GIT_OUT_DIR", Path(folder)):
                capped = shell_mcp._cap_git_output("status", output, "整个仓库")
                saved = list(Path(folder).glob("*.txt"))
                content = saved[0].read_text(encoding="utf-8") if saved else ""

        self.assertLess(len(capped), shell_mcp.MAX_GIT_CHARS)
        self.assertIn("变更条数", capped)
        self.assertIn("M 5000", capped)
        self.assertEqual(len(saved), 1)
        self.assertEqual(content, output)

    def test_short_output_is_returned_as_is(self):
        self.assertEqual(shell_mcp._cap_git_output("status", " M a.txt", "整个仓库"), " M a.txt")
        self.assertEqual(shell_mcp._cap_git_output("diff_check", "", "整个仓库"), "（无输出）")


if __name__ == "__main__":
    unittest.main()
