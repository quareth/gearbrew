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

from tools import check, curseforge as cf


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
                archive.writestr(f"{name}/{name}.toc", "## Version: 2.0.1\n## Interface: 16001, 16002\n")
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
            dict(id=14, gameVersionTypeID=517, name="1.60.2"),
            dict(id=15, gameVersionTypeID=88568, name="1.61.0"),
            dict(id=16, gameVersionTypeID=88568, name="1.60.3"),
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
        for ref in ("refs/heads/dev", "refs/tags/v2.0.2", "refs/tags/v2.0.1-rc"):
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

    def main_build(self, number="42"):
        with ZipFile(self.zip) as archive:
            payload = {name: archive.read(name) for name in archive.namelist()}
        version = check.stamp_build(payload, "2.0.1", number)
        path = self.zip.parent / f"Gearbrew-{version}.zip"
        check.write_archive(path, payload)
        env = self.env | dict(GITHUB_REF="refs/heads/main", GITHUB_RUN_NUMBER=number,
                              GITHUB_SHA="a"*40, CURSEFORGE_PUBLISH="main",
                              EXPECTED_SHA256=sha256(path.read_bytes()).hexdigest())
        return env, cf.review(self.root, env)

    def test_main_build_is_distinct_without_source_version_changes(self):
        original = self.zip.read_bytes()
        env, first = self.main_build()
        _, second = self.main_build("43")
        self.assertEqual(self.zip.read_bytes(), original)
        self.assertEqual(first[0], "Gearbrew-2.0.1.42.zip")
        self.assertEqual(second[0], "Gearbrew-2.0.1.43.zip")
        self.assertNotEqual(first[1], second[1])
        self.assertEqual(first[3]["displayName"], "Gearbrew 2.0.1.42 Beta")
        self.assertEqual(first[3]["releaseType"], "beta")
        self.assertIn("/commit/" + env["GITHUB_SHA"], first[3]["changelog"])
        self.assertIn("Giant bonuses", first[3]["changelog"])
        self.response.read.side_effect = [json.dumps(self.versions).encode(), b'{"id": 402}']
        self.assertEqual(cf.submit(env, *first), 402)
        self.assertEqual(self.connection.request.call_count, 2)
        self.assertIn(first[1], self.connection.request.call_args.kwargs["body"])

    def test_main_push_only_accepts_its_own_enabled_build(self):
        env, reviewed = self.main_build()
        for key, value in (("GITHUB_REF", "refs/heads/main-test"), ("GITHUB_RUN_NUMBER", "43"),
                           ("GITHUB_EVENT_NAME", "pull_request"), ("GITHUB_EVENT_NAME", "workflow_dispatch"),
                           ("GITHUB_RUN_ATTEMPT", "2"), ("CURSEFORGE_PUBLISH", "true"),
                           ("CURSEFORGE_PUBLISH", "false"), ("CURSEFORGE_PUBLISH", ""),
                           ("CF_API_KEY", ""), ("EXPECTED_SHA256", "0"*64)):
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                cf.submit(env | {key: value}, *reviewed)
        tag = cf.review(self.root, self.env)
        with self.assertRaises(ValueError):
            cf.submit(self.env | dict(CURSEFORGE_PUBLISH="main"), *tag)
        with self.assertRaises(ValueError):
            cf.submit(env | dict(EXPECTED_SHA256=self.env["EXPECTED_SHA256"]), *tag)
        self.http.assert_not_called()

    def test_main_rejects_bad_run_numbers_commits_and_manifests(self):
        env, reviewed = self.main_build()
        for number in ("", "0", "03", "1.2", "../1"):
            with self.assertRaisesRegex(ValueError, "run number"):
                cf.review(self.root, env | dict(GITHUB_RUN_NUMBER=number))
        with self.assertRaisesRegex(ValueError, "SHA"):
            cf.review(self.root, env | dict(GITHUB_SHA="invalid"))
        (self.zip.parent / reviewed[0]).write_bytes(self.zip.read_bytes())
        with self.assertRaisesRegex(ValueError, "version or interface"):
            cf.review(self.root, env)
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

    def test_reject_partial_or_mixed_manifest_compatibility(self):
        for interfaces in ("16001", "16002", "16001, 16001", "16001, 11507", "16001, 16100", "16001,"):
            with ZipFile(self.zip, "w") as archive:
                for folder, versions in (("Gearbrew", "16001, 16002"), ("Gearbrew_Catalog", interfaces)):
                    archive.writestr(f"{folder}/{folder}.toc", f"## Version: 2.0.1\n## Interface: {versions}\n")
            with self.subTest(interfaces=interfaces), self.assertRaises(ValueError):
                cf.review(self.root, self.env)
        self.http.assert_not_called()

    def test_all_declared_forever_versions_follow_the_manifests(self):
        target = dict(build="1.60.1.71542", interface=16001, project=18)
        patches = cf.manifest_patches(["## Interface: 16002, 16001, 16003"], target)
        self.assertEqual(patches, ("1.60.3", "1.60.2", "1.60.1"))
        self.assertEqual(cf.game_versions(self.versions[::-1], patches), [16, 12, 13])
        self.assertEqual(cf.game_versions(self.versions, ("1.60.1",)), [13])

    def test_no_fallback_to_retail_nearby_or_ambiguous_patch(self):
        two, one = self.versions[1:3]
        for invalid in (self.versions[:2], self.versions[2:], self.versions * 2, [],
                        [one, two | dict(id=0)], [one, two | dict(id=True)],
                        [one, two | dict(id=one["id"])], [two, one, one]):
            self.connection.reset_mock()
            self.response.read.return_value = json.dumps(invalid).encode()
            with self.assertRaisesRegex(ValueError, r"Forever 1\.60\.[12]"):
                cf.submit(self.env, *cf.review(self.root, self.env))
            self.assertEqual(self.connection.request.call_count, 1)
            self.assertEqual(self.connection.request.call_args.args[0], "GET")

    def test_main_release_submits_one_zip_for_both_patches(self):
        self.notes.write_text("# Gearbrew 2.0.1 release\n\nBoth Forever patches.\n")
        env, reviewed = self.main_build()
        self.response.read.side_effect = [json.dumps(self.versions).encode(), b'{"id": 459}']
        with patch.object(cf, "ROOT", self.root), patch.dict(os.environ, env, clear=True), \
                patch.object(sys, "argv", ["curseforge.py", "--upload"]), redirect_stdout(StringIO()) as log:
            cf.main()
        self.assertIn("Gearbrew 2.0.1.42 Release · Forever 1.60.2, 1.60.1 · File 459", log.getvalue())
        self.assertNotIn("test-key", log.getvalue())
        lookup, upload = self.connection.request.call_args_list
        self.assertEqual(lookup.args[0], "GET")
        self.assertEqual(upload.args[0], "POST")
        self.assertIn(b'"releaseType": "release"', upload.kwargs["body"])
        self.assertIn(b'"gameVersions": [12, 13]', upload.kwargs["body"])
        self.assertIn(b'Gearbrew 2.0.1.42 Release', upload.kwargs["body"])
        self.assertIn(reviewed[1], upload.kwargs["body"])

    def test_upload_uses_exact_artifact_and_only_the_forever_patch_ids(self):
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
                                        gameVersions=[12, 13], changelogType="markdown",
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
