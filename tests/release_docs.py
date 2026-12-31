"""Exercise the same release path used for private staging, without --evidence."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import package


class ReleaseDocs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        compiler = Path(sys.argv[1]).resolve()
        _, cls.version, cls.host = subprocess.check_output([compiler, "--version"], text=True).split()
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.staged = Path(temp.name).resolve() / "files"
        cls.command = [sys.executable, "-B", "tools/package.py", "--compiler", compiler, "--output"]
        options = ["--working-tree"] if (ROOT / ".git").exists() else []
        subprocess.run([*cls.command, cls.staged, *options], cwd=ROOT, check=True)
        cls.downloads = {path.name for path in cls.staged.iterdir()}

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.work = Path(temp.name).resolve()
        with zipfile.ZipFile(self.staged / f"hellfire-{self.version}-source.zip") as archive:
            archive.extractall(self.work)
        self.tree = self.work / "hellfire"
        self.assertFalse((self.tree / "build").exists())

    def test_examples(self):
        version = self.version
        status = "prerelease" if "-" in version else "release"
        package.check_docs(self.tree, version, self.downloads)
        for page, old, bad in (
            ("README.md", f"**{version}**", "**9.9.9-stale**"),
            ("README.md", f"** {status}]", "** draft]"),
            ("README.md", "/releases/tag/", "/releases/latest/"),
            ("README.md", "/releases/download/", "/download/"),
            ("README.md", "-macos-arm64]", "-macos-arm64.zip]"),
            ("README.md", "-windows-x64.exe)", "-windows-x64)"),
            ("README.md", "[SHA256SUMS]", "[CHECKSUMS]"),
            ("README.md", "mkdir -p build\n", ""),
            ("README.md", "routes.hellfire --prove", "routes.gi --prove"),
            ("README.md", "routes.hellfire --prove", "routes.hellfire --wrong"),
            ("docs/guide.md", "#install", "#missing"),
            ("docs/guide.md", "add 2 3", "add 2 4"),
            ("docs/guide.md", "examples/battery.hellfire", "examples/gone.hellfire"),
            ("docs/guide.md", "${TMPDIR:-/tmp}", "build"),
            ("docs/development.md", "# Developing Hellfire", "Hellfire is in development."),
            ("docs/development.md", "build add.hellfire", "build add.gi"),
            ("docs/verification.md", version, "9.9.9-stale"),
            ("hellfire", "README.md", "the 9.9.9-stale release"),
        ):
            with self.subTest(page=page, bad=bad):
                path = self.tree / page
                text = path.read_text(encoding="utf-8")
                self.assertIn(old, text)
                path.write_text(text.replace(old, bad, 1), encoding="utf-8")
                try:
                    with self.assertRaises(ValueError):
                        package.check_docs(self.tree, version, self.downloads)
                finally:
                    path.write_text(text, encoding="utf-8")

    def test_stale_package(self):
        # Keep the source inventory valid so only the documentation check fails.
        with (self.tree / "README.md").open("a", encoding="utf-8") as file:
            file.write("\nHellfire is unreleased.\n")
        manifest = self.tree / "SOURCE.sha256"
        names = [line[66:] for line in manifest.read_text().splitlines()]
        manifest.write_bytes(package.inventory(self.tree, names))
        output = self.work / "failed"
        result = subprocess.run([*self.command, output], cwd=self.tree, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Obsolete release guidance in README.md", result.stderr)
        self.assertFalse(output.exists())

    def test_files(self):
        staged = self.work / "files"
        shutil.copytree(self.staged, staged)
        (staged / "SHA256SUMS").write_bytes(b"bad\n")
        with self.assertRaisesRegex(ValueError, "SHA256SUMS"):
            package.check_release(staged, self.version, self.host)
        (staged / package.executable(self.version, self.host)).unlink()
        with self.assertRaisesRegex(ValueError, "Missing staged file"):
            package.check_release(staged, self.version, self.host)

    @unittest.skipUnless(os.name == "posix", "POSIX checkout launcher")
    def test_launcher(self):
        for action in ("--version", "test"):
            result = subprocess.run(["/bin/sh", "hellfire", action], cwd=self.tree, capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)
            self.assertIn("Install in README.md", result.stderr)
        (self.tree / "build").mkdir()
        shutil.copy2(self.staged / package.executable(self.version, self.host), self.tree / "build/hellfire")
        result = subprocess.check_output(["/bin/sh", "hellfire", "--version"], cwd=self.tree, text=True)
        self.assertEqual(result.split(), ["hellfire", self.version, self.host])


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]])
