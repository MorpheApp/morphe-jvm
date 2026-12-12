#!/bin/bash
# Adds an openjdk-28 recipe to a termux-packages checkout, which Termux has none of: a copy of its
# openjdk-25 recipe under the new name, without the patches of 25, then the changes of this
# repository in openjdk-28/*.diff and the patches of the OpenJDK sources in openjdk-28/*.patch,
# the patches of Termux rebased onto 28 and the morphe-* ones, which apply last.
#
# Usage: prepare.sh <termux-packages directory>

set -euo pipefail

root=$(realpath "$(dirname "$0")")
packages=$(realpath "$1")
base=$packages/packages/openjdk-25
recipe=$packages/packages/openjdk-28
[ -f "$base/build.sh" ] || { echo "No openjdk-25 recipe at $base" >&2; exit 1; }

rm -rf "$recipe"
cp -R "$base" "$recipe"
# 28 needs no tmpdir-path-length.diff: its perf memory takes a buffer of PATH_MAX, and patch 0023
# has the temporary directory of Termux returned by os::get_temp_directory()
rm -f "$recipe"/*.patch "$recipe/tmpdir-path-length.diff"
for file in "$recipe"/openjdk-25*; do
    mv "$file" "${file/openjdk-25/openjdk-28}"
done
sed -i 's/openjdk-25/openjdk-28/g; s/java-25-openjdk/java-28-openjdk/g' "$recipe"/*
# jrunscript is gone in 28
sed -i '/jrunscript/d' "$recipe/openjdk-28.alternatives"

# Fails on a recipe that changed where a diff applies, rather than building without the change
for diff in "$root"/openjdk-28/*.diff; do
    patch -p1 --forward --fuzz=0 -d "$packages" < "$diff"
done

cp "$root"/openjdk-28/*.patch "$recipe/"
