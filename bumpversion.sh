#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -lt 3 ]]; then
  >&2 echo "Usage: $0 <current version> <next version> <release type>"
  exit 1
fi

next_version=$2
version_file="Sources/match/MatchCLI.swift"

sed -E "s/version: \"[0-9]+\.[0-9]+\.[0-9]+\"/version: \"${next_version}\"/" "$version_file" > "$version_file.next"
mv -f "$version_file.next" "$version_file"
