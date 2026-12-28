#!/usr/bin/env python3
"""Generate and verify a deterministic SPDX 2.3 package-level SBOM."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


def read_inventory(path: Path) -> list[dict[str, str]]:
    inventory: list[dict[str, str]] = []
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw_line:
            continue
        fields = raw_line.split("\t")
        if len(fields) != 4:
            raise ValueError(f"{path}:{line_number}: expected four tab-separated fields")
        name, version, architecture, status = fields
        if not name or not version or not architecture or not status.startswith("ii"):
            raise ValueError(f"{path}:{line_number}: invalid installed-package record")
        inventory.append(
            {
                "name": name,
                "version": version,
                "architecture": architecture,
                "status": status,
            }
        )
    if not inventory:
        raise ValueError(f"{path}: package inventory is empty")
    inventory.sort(key=lambda package: (package["name"], package["architecture"]))
    return inventory


def snapshot_datetime(snapshot_id: str) -> str:
    parsed = datetime.strptime(snapshot_id, "%Y%m%dT%H%M%SZ").replace(tzinfo=timezone.utc)
    return parsed.strftime("%Y-%m-%dT%H:%M:%SZ")


def build_document(name: str, snapshot_id: str, inventory: list[dict[str, str]], lock_sha256: str) -> dict[str, Any]:
    package_records: list[dict[str, Any]] = []
    relationships: list[dict[str, str]] = []
    described: list[str] = []

    for index, item in enumerate(inventory, 1):
        spdx_id = f"SPDXRef-Package-{index:06d}"
        described.append(spdx_id)
        package_records.append(
            {
                "name": item["name"],
                "SPDXID": spdx_id,
                "versionInfo": item["version"],
                "downloadLocation": "NOASSERTION",
                "filesAnalyzed": False,
                "licenseConcluded": "NOASSERTION",
                "licenseDeclared": "NOASSERTION",
                "copyrightText": "NOASSERTION",
                "sourceInfo": (
                    f"dpkg architecture: {item['architecture']}; "
                    f"dpkg status: {item['status']}"
                ),
                "comment": "Package-level inventory record; file-level analysis and license conclusion are not asserted.",
            }
        )
        relationships.append(
            {
                "spdxElementId": "SPDXRef-DOCUMENT",
                "relationshipType": "DESCRIBES",
                "relatedSpdxElement": spdx_id,
            }
        )

    namespace = (
        "https://percentlinux.org/spdx/"
        f"{re.sub(r'[^A-Za-z0-9.-]+', '-', name).strip('-').lower()}/"
        f"{snapshot_id}/{lock_sha256}"
    )
    return {
        "spdxVersion": "SPDX-2.3",
        "dataLicense": "CC0-1.0",
        "SPDXID": "SPDXRef-DOCUMENT",
        "name": name,
        "documentNamespace": namespace,
        "creationInfo": {
            "creators": ["Tool: Percent SBOM Generator 1.0"],
            "created": snapshot_datetime(snapshot_id),
            "comment": (
                "Deterministic package-level inventory generated from the installed dpkg database. "
                "License conclusions and file-level analysis are intentionally marked NOASSERTION/false."
            ),
        },
        "documentDescribes": described,
        "packages": package_records,
        "relationships": relationships,
    }


def verify_document(
    document: dict[str, Any],
    name: str,
    snapshot_id: str,
    inventory: list[dict[str, str]],
    lock_sha256: str,
) -> None:
    if document.get("spdxVersion") != "SPDX-2.3":
        raise ValueError("SBOM is not SPDX-2.3")
    if document.get("name") != name:
        raise ValueError("SBOM name does not match the release")
    if document.get("documentNamespace", "").endswith(lock_sha256) is False:
        raise ValueError("SBOM namespace does not match the package-lock checksum")
    if document.get("creationInfo", {}).get("created") != snapshot_datetime(snapshot_id):
        raise ValueError("SBOM creation time does not match the pinned Debian snapshot")
    actual = [
        (
            package.get("name"),
            package.get("versionInfo"),
            package.get("sourceInfo", ""),
        )
        for package in document.get("packages", [])
    ]
    expected = [
        (
            package["name"],
            package["version"],
            f"dpkg architecture: {package['architecture']}; dpkg status: {package['status']}",
        )
        for package in inventory
    ]
    if actual != expected:
        raise ValueError("SBOM package inventory does not match packages.lock.tsv")
    if len(document.get("relationships", [])) != len(inventory):
        raise ValueError("SBOM DESCRIBES relationships are incomplete")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package-lock", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--name", required=True)
    parser.add_argument("--snapshot-id", required=True)
    parser.add_argument("--check", action="store_true", help="verify an existing SBOM instead of writing one")
    args = parser.parse_args()

    try:
        if not re.fullmatch(r"\d{8}T\d{6}Z", args.snapshot_id):
            raise ValueError("snapshot ID must use YYYYMMDDTHHMMSSZ")
        inventory = read_inventory(args.package_lock)
        lock_sha256 = hashlib.sha256(args.package_lock.read_bytes()).hexdigest()
        expected = build_document(args.name, args.snapshot_id, inventory, lock_sha256)

        if args.check:
            existing = json.loads(args.output.read_text(encoding="utf-8"))
            verify_document(existing, args.name, args.snapshot_id, inventory, lock_sha256)
            if existing != expected:
                raise ValueError("SBOM document differs from the deterministic SPDX document expected from packages.lock.tsv")
            print(f"SBOM verified: {len(inventory)} installed packages")
        else:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(
                json.dumps(expected, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                encoding="utf-8",
            )
            print(f"SBOM generated: {len(inventory)} installed packages")
        return 0
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"SBOM error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
