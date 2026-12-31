#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Build the same single-file package for a portable or local CPU.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
umask 022
readonly repository='Video-MPEG' module='sample-video-mpeg.so'
readonly directory='/System/Resources/DataTypes/Video'
readonly package="infiltrator-video-mpeg"
readonly common='6c8afb0a16d3aa74ee05d486f06afc63dd8b8ecf'
profile=${1:?expected profile}
output=${2:?expected output directory}
arch=$(dpkg --print-architecture)
version=$(<VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
case $profile in
    portable) [[ $arch == amd64 ]] || { echo 'Portable packages require amd64.' >&2; exit 1; }
              flags='-O2' ;;
    native) flags='-O2 -march=native -mtune=native' ;;
    aggressive) flags='-O3 -march=native -mtune=native -flto' ;;
    *) echo 'Unknown profile.' >&2; exit 2 ;;
esac
[[ $profile == portable ]] || version+='+native1'
revision=$(git rev-parse --verify HEAD)
git diff --quiet HEAD -- || { echo 'Package the committed source tree.' >&2; exit 1; }
SOURCE_DATE_EPOCH=$(git show -s --format=%ct HEAD)
export SOURCE_DATE_EPOCH
make -B --no-print-directory CC=gcc CXX=g++ MODULE_OPT="$flags" check
mkdir -p -- "$output"
output=$(realpath -- "$output")
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
root="$stage/root"
install -d -m 0755 "$root/DEBIAN" "$root$directory"
install -m 0644 "build/$module" "$root$directory/$module"
sha=$(sha256sum "$root$directory/$module" | cut -d' ' -f1)
cat > "$root/DEBIAN/control" <<CONTROL
Package: $package
Version: $version
Architecture: $arch
Section: libs
Priority: optional
Maintainer: Infiltrator Projects <noreply@infiltrator-projects.invalid>
Homepage: https://github.com/Infiltrator-Projects/$repository
X-Infiltrator-Source-Revision: $revision
X-Infiltrator-Common-Revision: $common
X-Infiltrator-Native-Profile: $profile
X-Infiltrator-Resource-SHA256: $sha
Description: InfiltratorOS $repository sample for the Video v1 ABI
 Standalone example module. It recognises synthetic test records only.
CONTROL
deb="${package}_${version}_${arch}.deb"
dpkg-deb --root-owner-group -Zxz --build "$root" "$stage/$deb"
dpkg-deb -x "$stage/$deb" "$stage/check"
cmp "build/$module" "$stage/check$directory/$module"
./build/check "$stage/check$directory/$module"
install -m 0644 "$stage/$deb" "$output/$deb"
