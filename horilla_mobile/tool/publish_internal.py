"""Publish signed eQOURSE Work release AAB builds to Play Console internal testing only.

Reads service-account credentials solely from %LOCALAPPDATA%/eQOURSE/Signing/play-publisher.json
without printing, copying, or logging secret fields.
"""

from __future__ import annotations

import argparse
import os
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
ALLOWED_TRACK = "internal"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def default_key_path() -> Path:
    local_app_data = os.environ.get("LOCALAPPDATA")
    if not local_app_data:
        raise RuntimeError("LOCALAPPDATA environment variable is not set.")
    return Path(local_app_data) / "eQOURSE" / "Signing" / "play-publisher.json"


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


def verify_aab_is_signed(aab_path: Path) -> None:
    """Ensure the AAB exists and contains a JAR signature block before upload."""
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
        raise RuntimeError(
            f"AAB appears unsigned (no META-INF signature block): {aab_path}"
        )


def build_client(key_path: Path):
    if not key_path.is_file():
        raise FileNotFoundError(f"Play publishing key file not found: {key_path}")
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
        return build(
            "androidpublisher",
            "v3",
            http=authed_http,
            cache_discovery=False,
        )
    return build("androidpublisher", "v3", credentials=creds, cache_discovery=False)


def print_track_summary(service, package_name: str, edit_id: str) -> list[dict]:
    track_data = (
        service.edits()
        .tracks()
        .get(packageName=package_name, editId=edit_id, track=ALLOWED_TRACK)
        .execute()
    )
    releases = track_data.get("releases") or []
    print(f"Track '{ALLOWED_TRACK}' current releases ({len(releases)}):")
    for rel in releases:
        codes = rel.get("versionCodes", [])
        status = rel.get("status", "unknown")
        name = rel.get("name", "")
        print(f"  - versionCodes={codes}, status={status}, name={name!r}")
    return releases


def upload_to_internal(
    *,
    key_path: Path,
    aab_path: Path,
    release_status: str,
    release_notes: str | None,
    check_only: bool,
) -> int:
    if release_status not in ("completed", "draft"):
        raise ValueError("release_status must be 'completed' or 'draft'.")

    service = build_client(key_path)
    edit = service.edits().insert(packageName=PACKAGE_NAME, body={}).execute()
    edit_id = edit["id"]
    committed = False

    try:
        print_track_summary(service, PACKAGE_NAME, edit_id)
        if check_only:
            return 0

        verify_aab_is_signed(aab_path)
        print(f"Uploading AAB to track '{ALLOWED_TRACK}': {aab_path.name}")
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
                {"language": "en-GB", "text": release_notes}
            ]

        service.edits().tracks().update(
            packageName=PACKAGE_NAME,
            editId=edit_id,
            track=ALLOWED_TRACK,
            body={"track": ALLOWED_TRACK, "releases": [release_entry]},
        ).execute()

        commit_res = (
            service.edits()
            .commit(packageName=PACKAGE_NAME, editId=edit_id)
            .execute()
        )
        committed = True
        print(
            f"Committed edit {commit_res.get('id')} -> "
            f"track='{ALLOWED_TRACK}', versionCode={version_code}, status={release_status}"
        )
        return 0
    finally:
        if not committed:
            try:
                service.edits().delete(packageName=PACKAGE_NAME, editId=edit_id).execute()
            except Exception:
                pass


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(
        description="Upload signed AAB to Google Play Internal Testing only."
    )
    parser.add_argument(
        "--aab",
        type=Path,
        default=default_aab_path(),
        help="Path to signed release .aab file.",
    )
    parser.add_argument(
        "--status",
        choices=("completed", "draft"),
        default="completed",
        help="Release status on the internal track (default: completed).",
    )
    parser.add_argument(
        "--notes",
        default=None,
        help="Optional en-GB release notes for this internal build.",
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Verify credentials and print current internal track releases without uploading.",
    )
    args = parser.parse_args(argv)

    try:
        return upload_to_internal(
            key_path=default_key_path(),
            aab_path=args.aab,
            release_status=args.status,
            release_notes=args.notes,
            check_only=args.check_only,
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
