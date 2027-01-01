#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Exercise both delivery paths in a disposable dpkg root.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
readonly pkg=video-mpeg version=$(<VERSION)
readonly directory='/System/Libraries/Video'
readonly target="$directory/MPEG.so"
portable="dist/${pkg}_${version}_amd64.deb"
run="dist/video-mpeg-$version-native-installer.run"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
root=$work/root
database=(dpkg --force-not-root --log="$work/dpkg.log" --root="$root")
query=(dpkg-query --admindir="$root/var/lib/dpkg")
"$run" --help | grep -F "Installs $target"
"$run" --build-only --system-package-mode --profile aggressive --jobs 2 --output "$work/native"
native="$work/native/${pkg}_${version}+native1_amd64.deb"
mkdir -p "$root$directory" "$root/var/lib/dpkg"
# The package archive itself is checked for 0/0 ownership below. A rootless
# test namespace may map only the current uid, so use a test-only override.
if ((EUID != 0)); then
    dpkg-statoverride --force-not-root --root="$root" --add "#$(id -u)" "#$(id -g)" 0644 "$target"
fi
echo keep > "$root$directory/Other.so"
for kind in portable aggressive; do
    if [[ $kind == portable ]]; then
        deb=$portable; expected=$version
    else
        deb=$native; expected=$version+native1
    fi
    [[ $(dpkg-deb -f "$deb" Package) == "$pkg" ]]
    [[ $(dpkg-deb -f "$deb" Version) == "$expected" ]]
    [[ $(dpkg-deb -f "$deb" Architecture) == amd64 ]]
    [[ $(dpkg-deb -f "$deb" X-Infiltrator-Source-Revision) == "$(git rev-parse HEAD)" ]]
    [[ $(dpkg-deb -f "$deb" X-Infiltrator-Native-Profile) == "$kind" ]]
    [[ -z $(dpkg-deb -f "$deb" Depends Pre-Depends Recommends Suggests Enhances Provides Replaces Conflicts Breaks) ]]
    [[ $target == "/System/Libraries/Video/MPEG.so" ]]
    dpkg-deb -e "$deb" "$work/control-$kind"
    [[ $(find "$work/control-$kind" -mindepth 1 -printf '%P\n') == control ]]
    dpkg-deb --fsys-tarfile "$deb" | tar --numeric-owner -tvf - > "$work/contents"
    awk -v target=".$target" '
        $2 != "0/0" {bad=1}
        $1 == "drwxr-xr-x" && index(target,$6) == 1 {next}
        $1 == "-rw-r--r--" && $6 == target {files++; next}
        {bad=1}
        END {exit (bad || files!=1)}' "$work/contents"
    "${database[@]}" --install "$deb"
    [[ $("${query[@]}" --search "$target") == "$pkg: $target" ]]
    [[ $("${query[@]}" -W -f='${Version}' "$pkg") == "$expected" ]]
    [[ $(sha256sum "$root$target" | cut -d' ' -f1) == "$(dpkg-deb -f "$deb" X-Infiltrator-Resource-SHA256)" ]]
    ./build/check "$root$target"
    printf 'PASS %s installed %s\n' "$kind" "$target"
done
"${database[@]}" --purge "$pkg"
[[ ! -e $root$target && $(<"$root$directory/Other.so") == keep ]]
