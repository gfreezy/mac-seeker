#!/usr/bin/env python3
"""Cache the pinned Sparkle archive via GitHub's API for Xcode/SwiftPM."""

import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from urllib.parse import quote


def github_api(endpoint, accept="application/vnd.github+json"):
    for attempt in range(3):
        try:
            return subprocess.check_output([
                "gh", "api", endpoint, "--header", f"Accept: {accept}",
            ])
        except subprocess.CalledProcessError:
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)


def manifest_value(manifest, name):
    match = re.search(r'let\s+' + name + r'\s*=\s*"([^"\n]+)"', manifest)
    if match is None:
        raise RuntimeError(f"Sparkle manifest does not define {name}")
    return match.group(1)


def main():
    root = Path(__file__).resolve().parent.parent
    resolved = root / "seeker.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
    pins = json.loads(resolved.read_text())["pins"]
    pin = next(pin for pin in pins if pin["identity"] == "sparkle")
    revision = pin["state"]["revision"]
    manifest = github_api(
        f"repos/sparkle-project/Sparkle/contents/Package.swift?ref={revision}",
        "application/vnd.github.raw+json",
    ).decode()
    tag = manifest_value(manifest, "tag")
    checksum = manifest_value(manifest, "checksum").lower()
    if not re.fullmatch(r"[0-9a-f]{64}", checksum):
        raise RuntimeError("Sparkle manifest does not contain a SHA-256 checksum")
    url = manifest_value(manifest, "url").replace(r"\(tag)", tag)
    expected_url = (
        f"https://github.com/sparkle-project/Sparkle/releases/download/{tag}/"
        "Sparkle-for-Swift-Package-Manager.zip"
    )
    if url != expected_url:
        raise RuntimeError("Unexpected Sparkle binary URL in the pinned manifest")

    # SwiftPM's BinaryArtifactsManager caches archives by the source URL's
    # C99 identifier, then independently verifies the manifest checksum.
    # https://github.com/swiftlang/swift-package-manager/blob/swift-6.2-RELEASE/Sources/Workspace/Workspace%2BBinaryArtifacts.swift
    cache_key = re.sub(r"[^A-Za-z0-9_]", "_", url)
    cache_dir = Path(sys.argv[1]) / "artifacts"
    cache_dir.mkdir(parents=True, exist_ok=True)
    destination = cache_dir / cache_key
    if destination.is_file() and hashlib.sha256(destination.read_bytes()).hexdigest() == checksum:
        print(f"Using verified Sparkle {tag} archive from the package cache")
        return

    release = json.loads(github_api(
        f"repos/sparkle-project/Sparkle/releases/tags/{quote(tag, safe='')}"
    ))
    asset = next(
        asset for asset in release["assets"]
        if asset["name"] == "Sparkle-for-Swift-Package-Manager.zip"
    )
    archive = github_api(
        f"repos/sparkle-project/Sparkle/releases/assets/{asset['id']}",
        "application/octet-stream",
    )
    actual = hashlib.sha256(archive).hexdigest()
    if actual != checksum:
        raise RuntimeError(f"Sparkle checksum mismatch: expected {checksum}, got {actual}")
    with tempfile.NamedTemporaryFile(dir=cache_dir, delete=False) as temporary:
        temporary.write(archive)
        temporary_path = temporary.name
    os.replace(temporary_path, destination)
    print(f"Cached official Sparkle {tag} archive; SHA-256 verified: {checksum}")


if __name__ == "__main__":
    main()
