"""P5–P7 and L1, L4–L6. Verify the public download and separate listing files."""
from pathlib import Path
import re
import struct
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from tools import check


class ReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.version, cls.files = check.manifests()
        cls.payload = check.package_files(cls.files)

    def test_install_layout(self):
        expected = {"Gearbrew/LICENSE", "Gearbrew/docs/player.md", "Gearbrew/docs/credits.md",
                    "Gearbrew/Media/Gearbrew.tga", "Gearbrew/Media/Folio.tga"}
        for folder in ("Gearbrew", "Gearbrew_Catalog"):
            toc = f"{folder}/{folder}.toc"
            expected.add(toc)
            for line in self.payload[toc].decode().splitlines():
                if line and not line.startswith("#"):
                    expected.add(f"{folder}/{line}")
        self.assertEqual(set(self.payload), expected)
        for unwanted in ("data/coverage.json", "Gearbrew-v1.md", "release/Gearbrew.png"):
            with self.assertRaises(SystemExit):
                check.package_files(self.files + [check.ROOT / unwanted])

    def test_reproducible_download(self):
        with TemporaryDirectory() as work:
            one, two = (Path(work) / name for name in ("a.zip", "b.zip"))
            check.write_archive(one, self.payload)
            check.write_archive(two, dict(reversed(self.payload.items())))
            self.assertEqual(one.read_bytes(), two.read_bytes())
            with ZipFile(one) as archive:
                self.assertIsNone(archive.testzip())
                self.assertEqual(archive.namelist(), sorted(self.payload))
                for name, content in self.payload.items():
                    self.assertEqual(archive.read(name), content)

    def test_installed_guide_and_credits(self):
        license_text = self.payload["Gearbrew/LICENSE"]
        self.assertEqual(license_text, (check.ROOT / "LICENSE").read_bytes())
        self.assertTrue(license_text.startswith(b"MIT License"))
        self.assertIn(b"Gearbrew contributors", license_text)
        guide = self.payload["Gearbrew/docs/player.md"].decode()
        credits = self.payload["Gearbrew/docs/credits.md"].decode()
        self.assertIn(f"Gearbrew-{self.version}.zip", guide)
        for document in (guide, credits):
            for path in re.findall(r'\]\(([^ )]+)', document):
                if not path.startswith(("https://", "#")):
                    self.assertIn("Gearbrew/docs/" + path, self.payload)
        for credit in ("https://efficient.games", "https://creativecommons.org/licenses/by/4.0/",
                       "Danpiel", "Rothirr", "AllTheThings", "OpenMap", "wowsims team", "Spotnick2",
                       "Spyglass", "Copyright (c) 2026 Karl-HeinzSchneider",
                       "Permission is hereby granted", "THE SOFTWARE IS PROVIDED"):
            self.assertIn(credit, credits)

    def test_consistent_release_version(self):
        filename = f"Gearbrew-{self.version}.zip"
        for doc in ("README.md", "docs/player.md", "docs/curseforge.md"):
            text = (check.ROOT / doc).read_text()
            self.assertEqual(set(re.findall(r"Gearbrew-[\d.]+\.zip", text)), {filename}, doc)
        credits = self.payload["Gearbrew/docs/credits.md"].decode()
        self.assertIn(f"Gearbrew {self.version} targets", credits)
        changelog = (check.ROOT / "release/changelog.md").read_text()
        self.assertIn(changelog.splitlines()[0], (f"# Gearbrew {self.version} beta",
                                                f"# Gearbrew {self.version} release"))

    def test_listing(self):
        release = check.ROOT / "release"
        logo = (release / "Gearbrew.png").read_bytes()
        self.assertEqual(logo[:8], bytes.fromhex("89504e470d0a1a0a"))
        self.assertEqual(struct.unpack_from(">II", logo, 16), (512, 512))
        self.assertIn(self.version, (release / "changelog.md").read_text())
        self.assertIn("71427", (release / "description.md").read_text())
        self.assertIn(f"Gearbrew-{self.version}.zip", (check.ROOT / "docs/curseforge.md").read_text())
