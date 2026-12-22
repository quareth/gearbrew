"""Review a tested Gearbrew ZIP offline. Only an enabled push job may submit it."""
import argparse
from hashlib import sha256
from http.client import HTTPException, HTTPSConnection
from io import BytesIO
import json
import os
from pathlib import Path
import re
from secrets import token_hex
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
# CurseForge's gameVersionTypeID for Forever, distinct from a patch's file API ID.
# https://github.com/BigWigsMods/packager/blob/8b152ed271e91433e57db540a0a333c818b18402/release.sh#L2896-L2916
FOREVER_TYPE = 88568
MAIN = "refs/heads/main"


def main_version(base, number):
    if not re.fullmatch(r"[1-9][0-9]*", number):
        raise ValueError("Expected a positive workflow run number")
    return f"{base}.{number}"


def manifest_patches(lines, target):
    """The TOCs declare compatibility. The source lock identifies the catalog snapshot."""
    declarations = [line.partition(":")[2].strip() for line in lines if line.startswith("## Interface:")]
    if len(declarations) != 1 or not re.fullmatch(r"160[0-9]{2}(?:, *160[0-9]{2})*", declarations[0]):
        raise ValueError("Expected one list of Forever 1.60.x interfaces")
    interfaces = [int(value) for value in declarations[0].split(",")]
    if len(set(interfaces)) != len(interfaces):
        raise ValueError("Duplicate Forever interface")
    if (target["project"] != 18 or target["interface"] not in interfaces
            or target["build"].rsplit(".", 1)[0] != f"1.60.{target['interface'] - 16000}"):
        raise ValueError("The manifest must include the Forever catalog interface")
    return tuple(f"1.60.{number - 16000}" for number in sorted(interfaces, reverse=True))


def review(root, env):
    notes = (root / "release/changelog.md").read_text(encoding="utf-8").strip()
    title, _, changes = notes.partition("\n")
    heading = re.fullmatch(r"# Gearbrew ([0-9]+\.[0-9]+\.[0-9]+) (beta|release)", title)
    if not heading or not changes.strip():
        raise ValueError("Start release/changelog.md with '# Gearbrew X.Y.Z beta' or '# Gearbrew X.Y.Z release' and add notes")
    version, channel = heading.groups()
    if env.get("GITHUB_EVENT_NAME") == "push":
        ref = env.get("GITHUB_REF")
        if ref == MAIN:
            version = main_version(version, env.get("GITHUB_RUN_NUMBER", ""))
            commit = env.get("GITHUB_SHA", "")
            if not re.fullmatch(r"[0-9a-f]{40}", commit):
                raise ValueError("Expected the main commit SHA")
            changes = changes.partition("\n## Also included from ")[0].strip()
            notes = (f"# Gearbrew {version} {channel}\n\n"
                     f"[View changes on GitHub](https://github.com/quareth/gearbrew/commit/{commit})\n\n"
                     f"{changes}")
        elif ref != f"refs/tags/v{version}":
            raise ValueError(f"Expected main or a new v{version} tag for these release notes")

    target = json.loads((root / "tools/forever.json").read_bytes())
    build = target["build"]
    if target["project"] != 18 or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+", build):
        raise ValueError("Review the Forever target before publishing")
    filename = f"Gearbrew-{version}.zip"
    data = (root / "dist" / filename).read_bytes()
    patches = None
    with ZipFile(BytesIO(data)) as archive:
        for folder in ("Gearbrew", "Gearbrew_Catalog"):
            toc = archive.read(f"{folder}/{folder}.toc").decode().splitlines()
            supported = manifest_patches(toc, target)
            if f"## Version: {version}" not in toc or (patches is not None and patches != supported):
                raise ValueError(f"Unexpected version or interface in {folder}")
            patches = supported
    metadata = dict(displayName=f"Gearbrew {version} {channel.title()}", releaseType=channel,
                    changelog=notes, changelogType="markdown")
    return filename, data, patches, metadata


def game_versions(versions, patches):
    """Require one distinct CurseForge ID per supported patch before sending any bytes."""
    if not isinstance(versions, list):
        raise ValueError("Unexpected CurseForge version list. No file sent.")
    ids = []
    for patch in patches:
        matches = [row.get("id") for row in versions if isinstance(row, dict)
                   and row.get("gameVersionTypeID") == FOREVER_TYPE and row.get("name") == patch]
        if len(matches) != 1 or type(matches[0]) is not int or matches[0] <= 0 or matches[0] in ids:
            raise ValueError(f"Expected one unique CurseForge game version for Forever {patch}. No file sent.")
        ids.append(matches[0])
    return ids


def request(method, path, token, body=None, content_type=None):
    # A fixed HTTPS origin. Never follow redirects, retry a POST, or log an API response.
    connection = HTTPSConnection("wow.curseforge.com", timeout=35)
    headers = {"X-Api-Token": token, "User-Agent": "Gearbrew-publisher", "Accept": "application/json"}
    if content_type:
        headers["Content-Type"] = content_type
    try:
        connection.request(method, path, body=body, headers=headers)
        response = connection.getresponse()
        if response.status not in (200, 201):
            raise ValueError(f"CurseForge {method} returned HTTP {response.status}")
        return json.loads(response.read(2_000_000))
    except (HTTPException, OSError, json.JSONDecodeError, UnicodeError):
        raise ValueError(f"Could not confirm CurseForge {method} result. Check the project's Files tab.") from None
    finally:
        connection.close()


def submit(env, filename, data, patches, metadata):
    version = filename.removeprefix("Gearbrew-").removesuffix(".zip")
    ref, mode = env.get("GITHUB_REF"), env.get("CURSEFORGE_PUBLISH")
    # Keep the original 'true' setting tag-only. Switching existing installations
    # to continuous delivery requires an explicit change to 'main'.
    tag = mode == "true" and ref == f"refs/tags/v{version}"
    main = (mode == "main" and ref == MAIN
            and re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+\.[1-9][0-9]*", version)
            and version.rsplit(".", 1)[1] == env.get("GITHUB_RUN_NUMBER"))
    if (env.get("GITHUB_ACTIONS") != "true" or env.get("GITHUB_EVENT_NAME") != "push"
            or env.get("GITHUB_RUN_ATTEMPT") != "1" or not (tag or main)):
        raise ValueError("Upload requires the first run of an enabled main or version tag push")
    if sha256(data).hexdigest() != env.get("EXPECTED_SHA256"):
        raise ValueError("ZIP differs from the tested artifact")
    project = env.get("CURSEFORGE_PROJECT_ID", "")
    if not re.fullmatch(r"[1-9][0-9]*", project):
        raise ValueError("Set CURSEFORGE_PROJECT_ID to the numeric Gearbrew project ID")
    token = env.get("CF_API_KEY", "")
    if not re.fullmatch(r"[!-~]+", token):
        raise ValueError("Check the CF_API_KEY environment secret")
    versions = request("GET", "/api/game/wow/versions", token)
    payload = dict(metadata, gameVersions=game_versions(versions, patches))
    boundary = token_hex(24)
    body = (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
            f'Content-Type: application/json\r\n\r\n{json.dumps(payload)}\r\n'
            f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{filename}"\r\n'
            'Content-Type: application/zip\r\n\r\n').encode() + data + f"\r\n--{boundary}--\r\n".encode()
    result = request("POST", f"/api/projects/{project}/upload-file", token, body,
                     f"multipart/form-data; boundary={boundary}")
    if not isinstance(result, dict) or type(result.get("id")) is not int or result["id"] <= 0:
        raise ValueError("Missing CurseForge file ID. Check Files before attempting another upload.")
    return result["id"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--upload", action="store_true", help="Submit the verified GitHub Actions artifact")
    args = parser.parse_args()
    env = os.environ
    filename, data, patches, metadata = review(ROOT, env)
    digest = sha256(data).hexdigest()
    description = f"{metadata['displayName']} · Forever {', '.join(patches)}"
    message = f"{description} · {filename}\n\nSHA-256 {digest}"
    if args.upload:
        file_id = submit(env, filename, data, patches, metadata)
        print(f"::notice title=CurseForge submission::{description} · File {file_id}")
        message += f"\n\nSubmitted CurseForge file {file_id}. Check moderation status in Files."
    else:
        message += "\n\nPackage checked offline. Only an enabled push has a separate upload job."
        if env.get("GITHUB_OUTPUT"):
            with open(env["GITHUB_OUTPUT"], "a") as out:
                print(f"filename={filename}\ndigest={digest}", file=out)
    print(message)
    if env.get("GITHUB_STEP_SUMMARY"):
        with open(env["GITHUB_STEP_SUMMARY"], "a") as out:
            print(message, file=out)


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        raise SystemExit(str(error)) from None
