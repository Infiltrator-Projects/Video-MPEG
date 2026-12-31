#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(<VERSION)
revision=$(git rev-parse --verify HEAD)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $revision =~ ^[0-9a-f]{40}$ ]]
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
bash packaging/package.sh portable "$work"
run="video-mpeg-$version-native-installer.run"
sed -e "s/@REVISION@/$revision/g" -e "s/@VERSION@/$version/g" packaging/installer.in > "$work/$run"
bash -n "$work/$run"
[[ $(wc -c < "$work/$run") -lt 16384 ]]
mkdir -p dist
install -m 0755 "$work/$run" dist/
install -m 0644 "$work/infiltrator-video-mpeg_${version}_amd64.deb" dist/
