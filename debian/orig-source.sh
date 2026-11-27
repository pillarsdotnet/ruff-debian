#!/bin/bash
# Fetch the upstream tarball, verify it against upstream's published sum, and
# put it where dpkg-buildpackage expects the orig tarball.
#
# THIS IS WHERE THE AUTHORITATIVE CHECK HAPPENS. ruff publishes a .sha256
# alongside each release artifact, covering the TARBALL. dpkg-source unpacks
# the orig before debian/rules runs, so the build can never see the tarball to
# check it - which is why this step exists rather than being folded into rules.
# rules verifies the extracted binary separately; see the note there.
#
# uscan could almost do this, and debian/watch is written so that
# "uscan --report" notices new versions, but uscan's checksum support expects a
# signature or a single sums file rather than one .sha256 per artifact.
set -euo pipefail

version="${1:?usage: $0 <upstream-version>}"
here="$(cd "$(dirname "$0")" && pwd)"
target="ruff-x86_64-unknown-linux-musl.tar.gz"
base="https://github.com/astral-sh/ruff/releases/download/${version}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cd "$work"
echo "fetching $target and its .sha256" >&2
curl -fsSL -o "$target" "${base}/${target}"
curl -fsSL -o "${target}.sha256" "${base}/${target}.sha256"

echo "verifying against upstream's published sum" >&2
sha256sum --check --strict "${target}.sha256"

# Record what was verified, so the packaging carries upstream's own sum rather
# than one this script invented.
cp "${target}.sha256" "$here/upstream/checksums"

# dpkg-source wants the orig tarball beside the source directory. The contents
# are already a single top-level directory, which it strips on unpack.
cp "$target" "$here/../../ruff_${version}.orig.tar.gz"
echo "wrote ../ruff_${version}.orig.tar.gz" >&2

echo "NOTE: debian/upstream/binary-sha256 is NOT updated by this script." >&2
echo "After unpacking the new orig, refresh it with:" >&2
echo "  sha256sum ruff > debian/upstream/binary-sha256" >&2
