#!/bin/bash
# Adds the changes of this repository to the openjdk-25 recipe of a termux-packages checkout: the
# changes of the recipe itself in openjdk-25/*.diff, and the patches of the OpenJDK sources in
# openjdk-25/*.patch, which the recipe applies after its own.
#
# Usage: prepare.sh <termux-packages directory>

set -euo pipefail

root=$(realpath "$(dirname "$0")")
packages=$(realpath "$1")
recipe=$packages/packages/openjdk-25
[ -f "$recipe/build.sh" ] || { echo "No openjdk-25 recipe at $recipe" >&2; exit 1; }

# Fails on a recipe that changed where a diff applies, rather than building without the change
for diff in "$root"/openjdk-25/*.diff; do
    patch -p1 --forward --fuzz=0 -d "$packages" < "$diff"
done

# Named morphe-*, after every patch of Termux, so they apply last and never take the name of one
cp "$root"/openjdk-25/*.patch "$recipe/"
