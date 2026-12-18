"""Release checks use fake GitHub events and a fake HTTPS connection only."""
from contextlib import redirect_stdout
from email import policy
from email.parser import BytesParser
from hashlib import sha256
from io import StringIO
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from zipfile import ZipFile

from tools import curseforge as cf


class CurseForgeTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for folder in ("release", "dist", "tools"):
            (self.root / folder).mkdir()
        self.notes = self.root / "release/changelog.md"
        self.notes.write_text("# Gearbrew 2.0.1 beta\n\nGiant bonuses → more clues.\n")
        (self.root / "tools/forever.json").write_text(json.dumps(
            dict(build="1.60.1.71427", project=18, interface=16001)))
        self.zip = self.root / "dist/Gearbrew-2.0.1.zip"
        with ZipFile(self.zip, "w") as archive:
            for name in ("Gearbrew", "Gearbrew_Catalog"):
                archive.writestr(f"{name}/{name}.toc", "## Version: 2.0.1\n## Interface: 16001\n")
        self.env = dict(GITHUB_ACTIONS="true", GITHUB_EVENT_NAME="push", GITHUB_RUN_ATTEMPT="1",
                        GITHUB_REF="refs/tags/v2.0.1", CURSEFORGE_PUBLISH="true",
                        CURSEFORGE_PROJECT_ID="123", CF_API_KEY="test-key",
                        EXPECTED_SHA256=sha256(self.zip.read_bytes()).hexdigest())
        https = patch.object(cf, "HTTPSConnection")
        self.http = https.start()
        self.addCleanup(https.stop)
        self.connection = self.http.return_value
        self.response = self.connection.getresponse.return_value
        self.response.status = 200
        self.versions = [
            dict(id=11, gameVersionTypeID=517, name="1.60.1"),
            dict(id=12, gameVersionTypeID=88568, name="1.60.2"),
            dict(id=13, gameVersionTypeID=88568, name="1.60.1"),
        ]

    def test_manual_check_never_connects_even_with_upload_configuration(self):
        path = self.root / "output"
        env = self.env | dict(GITHUB_EVENT_NAME="workflow_dispatch", GITHUB_OUTPUT=str(path))
        with patch.object(cf, "ROOT", self.root), patch.dict(os.environ, env, clear=True), \
                patch.object(sys, "argv", ["curseforge.py"]), redirect_stdout(StringIO()):
            cf.main()
        self.http.assert_not_called()
        self.assertIn("filename=Gearbrew-2.0.1.zip", path.read_text())
        self.assertIn("digest=" + self.env["EXPECTED_SHA256"], path.read_text())

    def test_tag_notes_and_both_manifests_must_agree(self):
        for ref in ("refs/heads/main", "refs/tags/v2.0.2", "refs/tags/v2.0.1-rc"):
            with self.assertRaisesRegex(ValueError, "tag"):
                cf.review(self.root, self.env | dict(GITHUB_REF=ref))
        self.notes.write_text("# Gearbrew 2.0.1\n\nMissing channel")
        with self.assertRaisesRegex(ValueError, "changelog"):
            cf.review(self.root, self.env)
        self.notes.write_text("# Gearbrew 2.0.1 release\n\nLive checks passed")
        self.assertEqual(cf.review(self.root, self.env)[3]["releaseType"], "release")
        with ZipFile(self.zip, "w") as archive:
            for name, version in (("Gearbrew", "2.0.1"), ("Gearbrew_Catalog", "2.0.0")):
                archive.writestr(f"{name}/{name}.toc", f"## Version: {version}\n## Interface: 16001\n")
        with self.assertRaisesRegex(ValueError, "Gearbrew_Catalog"):
            cf.review(self.root, self.env)
        self.http.assert_not_called()

    def test_upload_fails_closed_before_network(self):
        reviewed = cf.review(self.root, self.env)
        for key, value in (("GITHUB_ACTIONS", ""), ("GITHUB_RUN_ATTEMPT", "2"),
                           ("GITHUB_REF", "refs/heads/main"), ("GITHUB_EVENT_NAME", "workflow_dispatch"),
                           ("CURSEFORGE_PUBLISH", ""), ("CURSEFORGE_PUBLISH", "false"),
                           ("CURSEFORGE_PROJECT_ID", "../123"), ("CURSEFORGE_PROJECT_ID", "0"),
                           ("EXPECTED_SHA256", "0"*64), ("CF_API_KEY", "")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                cf.submit(self.env | {key: value}, *reviewed)
        self.http.assert_not_called()

    def test_no_fallback_to_retail_nearby_or_ambiguous_patch(self):
        for invalid in (self.versions[:2], self.versions * 2, [], [self.versions[2] | dict(id=0)]):
            self.connection.reset_mock()
            self.response.read.return_value = json.dumps(invalid).encode()
            with self.assertRaisesRegex(ValueError, "Forever 1.60.1"):
                cf.submit(self.env, *cf.review(self.root, self.env))
            self.assertEqual(self.connection.request.call_count, 1)
            self.assertEqual(self.connection.request.call_args.args[0], "GET")

    def test_upload_uses_exact_artifact_and_only_the_forever_patch_id(self):
        self.response.read.side_effect = [json.dumps(self.versions).encode(), b'{"id": 345}']
        self.assertEqual(cf.submit(self.env, *cf.review(self.root, self.env)), 345)
        lookup, upload = self.connection.request.call_args_list
        self.assertEqual(lookup.args, ("GET", "/api/game/wow/versions"))
        self.assertEqual(upload.args, ("POST", "/api/projects/123/upload-file"))
        for call in self.http.call_args_list:
            self.assertEqual(call.args[0], "wow.curseforge.com")
        headers = upload.kwargs["headers"]
        self.assertEqual(headers["X-Api-Token"], "test-key")
        body = upload.kwargs["body"]
        self.assertNotIn(b"test-key", body)
        parts = BytesParser(policy=policy.default).parsebytes(
            ("Content-Type: " + headers["Content-Type"] + "\r\n\r\n").encode() + body)
        fields = {p.get_param("name", header="content-disposition"): p for p in parts.iter_parts()}
        self.assertEqual(fields["file"].get_filename(), self.zip.name)
        self.assertEqual(fields["file"].get_payload(decode=True), self.zip.read_bytes())
        metadata = json.loads(fields["metadata"].get_payload(decode=True))
        self.assertEqual(metadata, dict(displayName="Gearbrew 2.0.1 Beta", releaseType="beta",
                                        gameVersions=[13], changelogType="markdown",
                                        changelog=self.notes.read_text().strip()))

    def test_reject_redirects_and_do_not_repeat_uncertain_upload(self):
        self.response.status = 302
        with self.assertRaisesRegex(ValueError, "HTTP 302"):
            cf.submit(self.env, *cf.review(self.root, self.env))
        self.assertEqual(self.connection.request.call_count, 1)
        self.connection.reset_mock()
        self.response.status = 200
        self.response.read.side_effect = [json.dumps(self.versions).encode(), TimeoutError("test-key")]
        with self.assertRaisesRegex(ValueError, "Files tab") as error:
            cf.submit(self.env, *cf.review(self.root, self.env))
        self.assertNotIn("test-key", str(error.exception))
        self.assertEqual(self.connection.request.call_count, 2)
