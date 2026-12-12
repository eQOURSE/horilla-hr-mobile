"""CI/CD publisher for signed eQOURSE Work release AABs on Google Play Console.

Compares existing Play bundle and track versions before allocating a build number.

Never prints, logs, or commits service-account JSON contents.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import zipfile
from pathlib import Path

import google_auth_httplib2
import httplib2
from google.oauth2 import service_account
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError
from googleapiclient.http import MediaFileUpload

PACKAGE_NAME = "com.eqourse.work"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
ALL_TRACKS = ("internal", "alpha", "beta", "production")


def resolve_key_path(explicit: Path | None) -> Path:
    if explicit is not None:
        return explicit
    env_path = os.environ.get("PLAY_PUBLISHER_JSON_FILE")
    if env_path:
        return Path(env_path)
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        return Path(local_app_data) / "eQOURSE" / "Signing" / "play-publisher.json"
    raise RuntimeError("Set --key-file or PLAY_PUBLISHER_JSON_FILE.")


def default_pubspec_path() -> Path:
    return Path(__file__).resolve().parents[1] / "pubspec.yaml"


def default_aab_path() -> Path:
    return (
        Path(__file__).resolve().parents[1]
        / "build"
        / "app"
        / "outputs"
        / "bundle"
        / "release"
        / "app-release.aab"
    )


def parse_pubspec_version(pubspec_path: Path) -> tuple[str, int]:
    text = pubspec_path.read_text(encoding="utf-8")
    match = re.search(r"(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$", text)
    if not match:
        raise RuntimeError(f"Could not parse version: X.Y.Z+BUILD in {pubspec_path}")
    return match.group(1), int(match.group(2))


def verify_aab_is_signed(aab_path: Path) -> None:
    if not aab_path.is_file():
        raise FileNotFoundError(f"AAB not found: {aab_path}")
    with zipfile.ZipFile(aab_path, "r") as zf:
        sig_files = [
            name
            for name in zf.namelist()
            if name.startswith("META-INF/")
            and name.upper().endswith((".RSA", ".DSA", ".EC"))
        ]
    if not sig_files:
        raise RuntimeError(f"AAB appears unsigned (no META-INF signature): {aab_path}")


def build_client(key_path: Path):
    if not key_path.is_file():
        raise FileNotFoundError(f"Play publisher key file not found: {key_path}")
    creds = service_account.Credentials.from_service_account_file(
        str(key_path),
        scopes=[SCOPE],
    )
    ca_bundle = os.environ.get("SSL_CERT_FILE") or os.environ.get("REQUESTS_CA_BUNDLE")
    if ca_bundle and Path(ca_bundle).is_file():
        authed_http = google_auth_httplib2.AuthorizedHttp(
            creds,
            http=httplib2.Http(ca_certs=ca_bundle),
        )
        return build("androidpublisher", "v3", http=authed_http, cache_discovery=False)
    return build("androidpublisher", "v3", credentials=creds, cache_discovery=False)


def max_play_version_code(service, package_name: str, edit_id: str) -> int:
    bundles = service.edits().bundles().list(packageName=package_name, editId=edit_id).execute()
    highest = max((int(item["versionCode"]) for item in bundles.get("bundles", [])), default=0)
    for track in ALL_TRACKS:
        try:
            track_data = (
                service.edits()
                .tracks()
                .get(packageName=package_name, editId=edit_id, track=track)
                .execute()
            )
        except HttpError as exc:
            if getattr(exc.resp, "status", None) == 404:
                continue
            raise
        for rel in track_data.get("releases") or []:
            for code in rel.get("versionCodes") or []:
                try:
                    highest = max(highest, int(code))
                except (TypeError, ValueError):
                    pass
    return highest


def next_version_code(key_path: Path, pubspec_path: Path) -> int:
    _, pubspec_code = parse_pubspec_version(pubspec_path)
    service = build_client(key_path)
    edit = service.edits().insert(packageName=PACKAGE_NAME, body={}).execute()
    edit_id = edit["id"]
    try:
        play_max = max_play_version_code(service, PACKAGE_NAME, edit_id)
    finally:
        try:
            service.edits().delete(packageName=PACKAGE_NAME, editId=edit_id).execute()
        except Exception:
            pass
    return max(pubspec_code, play_max + 1)


def upload_release(
    *,
    key_path: Path,
    aab_path: Path,
    track: str,
    release_status: str,
    release_notes: str | None,
) -> int:
    if track not in ALL_TRACKS:
        raise ValueError(f"track must be one of {ALL_TRACKS}")
    if release_status not in ("completed", "draft"):
        raise ValueError("release_status must be 'completed' or 'draft'.")

    verify_aab_is_signed(aab_path)
    service = build_client(key_path)
    edit = service.edits().insert(packageName=PACKAGE_NAME, body={}).execute()
    edit_id = edit["id"]
    committed = False

    try:
        print(f"Uploading AAB to track '{track}': {aab_path.name}")
        media = MediaFileUpload(
            str(aab_path),
            mimetype="application/octet-stream",
            resumable=True,
        )
        bundle = (
            service.edits()
            .bundles()
            .upload(packageName=PACKAGE_NAME, editId=edit_id, media_body=media)
            .execute()
        )
        version_code = bundle["versionCode"]
        print(f"Uploaded bundle versionCode={version_code}, sha256={bundle.get('sha256', 'n/a')}")

        release_entry: dict = {
            "versionCodes": [str(version_code)],
            "status": release_status,
        }
        if release_notes:
            release_entry["releaseNotes"] = [
                {"language": "en-GB", "text": release_notes[:500]}
            ]

        service.edits().tracks().update(
            packageName=PACKAGE_NAME,
            editId=edit_id,
            track=track,
            body={"track": track, "releases": [release_entry]},
        ).execute()

        commit_res = (
            service.edits()
            .commit(packageName=PACKAGE_NAME, editId=edit_id)
            .execute()
        )
        committed = True
        print(
            f"Committed edit {commit_res.get('id')} -> "
            f"track='{track}', versionCode={version_code}, status={release_status}"
        )
        return 0
    finally:
        if not committed:
            try:
                service.edits().delete(packageName=PACKAGE_NAME, editId=edit_id).execute()
            except Exception:
                pass


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Google Play Console CI publisher")
    parser.add_argument("--key-file", type=Path, default=None)
    parser.add_argument("--pubspec", type=Path, default=default_pubspec_path())
    parser.add_argument("--aab", type=Path, default=default_aab_path())
    parser.add_argument("--track", choices=ALL_TRACKS, default="internal")
    parser.add_argument("--status", choices=("completed", "draft"), default="completed")
    parser.add_argument("--notes", default=None)
    parser.add_argument(
        "--next-version-code",
        action="store_true",
        help="Print max(pubspec build number, highest Play versionCode + 1) and exit.",
    )
    args = parser.parse_args(argv)

    try:
        key_path = resolve_key_path(args.key_file)
        if args.next_version_code:
            print(next_version_code(key_path, args.pubspec))
            return 0
        return upload_release(
            key_path=key_path,
            aab_path=args.aab,
            track=args.track,
            release_status=args.status,
            release_notes=args.notes,
        )
    except HttpError as exc:
        status_code = getattr(exc.resp, "status", "unknown")
        details = exc.error_details if hasattr(exc, "error_details") else str(exc)
        print(f"Play API error (HTTP {status_code}): {details}", file=sys.stderr)
        return 1
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
