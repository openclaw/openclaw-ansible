import importlib.util
import os
from contextlib import chdir
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("release", Path(__file__).with_name("release-preflight.py"))
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class ReleasePreflightTests(unittest.TestCase):
    def test_notes_require_unique_dated_nonempty_section(self):
        notes = "## 1.2.3 - 2026-10-12\n\n- Fix\n"
        self.assertEqual(release.notes_for(notes + "\n## 1.2.2 - 2026-10-11\n- Old\n", "1.2.3"), "- Fix\n")
        for text in ("## 1.2.3 - Unreleased\n- Fix", "## 1.2.3 - 2026-10-12\n", notes * 2):
            with self.subTest(text=text), self.assertRaises(ValueError):
                release.notes_for(text, "1.2.3")

    def test_pull_request_checks_cannot_satisfy_push_gate(self):
        head = "a" * 40
        environment = {
            "DRY_RUN": "true",
            "VERSION": "1.2.3",
            "GITHUB_REPOSITORY": "owner/repo",
            "GITHUB_REF": "refs/heads/main",
            "CI_WORKFLOWS": "ci.yml",
        }

        def api(path):
            if path.endswith("/branches/main"):
                return {"protected": True}
            return {"workflow_runs": [{"head_sha": head, "event": "pull_request", "conclusion": "success"}]}

        with tempfile.TemporaryDirectory() as directory, chdir(directory):
            Path("CHANGELOG.md").write_text("## 1.2.3 - 2026-10-12\n- Fix\n")
            with (
                patch.dict(os.environ, environment, clear=True),
                patch.object(release, "git", return_value=head),
                patch.object(release, "api", side_effect=api),
                self.assertRaisesRegex(ValueError, "no green push"),
            ):
                release.main()


if __name__ == "__main__":
    unittest.main()
