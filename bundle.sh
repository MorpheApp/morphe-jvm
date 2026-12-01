#!/bin/bash
# Lays out the runtime Morphe embeds from the packages Termux built for one architecture: the JDK,
# with the libraries of Termux it links against in its lib/ under their sonames and their notices
# in legal/<package>/, packed as openjdk-<arch>.tar.xz.
#
# Usage: bundle.sh <directory of the built packages> <arch> <output directory> <library package>...

set -euo pipefail

packages=$(realpath "$1")
arch=$2
mkdir -p "$3"
output=$(realpath "$3")
shift 3

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
prefix=data/data/com.termux/files/usr

# The one package of a name, as its subpackages, such as zlib-static, share the start of it
extract() {
    local deb
    deb=$(find "$packages" -maxdepth 1 -name "${1}_[0-9]*_$arch.deb")
    [ "$(wc -l <<< "$deb")" = 1 ] && [ -n "$deb" ] || { echo "No single package $1 for $arch in $packages" >&2; exit 1; }
    dpkg-deb -x "$deb" "$work/$1"
}

runtime=$work/runtime/openjdk-25
extract openjdk-25
mkdir -p "$(dirname "$runtime")"
cp -a "$work/openjdk-25/$prefix/lib/jvm/java-25-openjdk" "$runtime"
# What only a JDK installed in Termux uses. cacerts links to the certificates of Termux
rm -rf "$runtime/demo" "$runtime/etc" "$runtime/include" "$runtime/man" "$runtime/lib/src.zip" "$runtime/lib/security/cacerts"

for package in "$@"; do
    extract "$package"
    root=$work/$package/$prefix
    # Each library under its soname, the name the runtime asks the dynamic linker for, or under its
    # file name without one, which the linker then goes by
    find "$root/lib" -maxdepth 1 -type f -name '*.so*' | while read -r library; do
        soname=$(readelf -d "$library" | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')
        cp "$library" "$runtime/lib/${soname:-$(basename "$library")}"
    done
    # The notices the licenses ask to go with the library. Some link to the texts of licenses Termux
    # ships apart, which leaves nothing to copy
    if [ -d "$root/share/doc/$package" ]; then
        mkdir -p "$runtime/legal/$package"
        find "$root/share/doc/$package" -maxdepth 1 -type f -exec cp {} "$runtime/legal/$package/" \;
        rmdir --ignore-fail-on-non-empty "$runtime/legal/$package"
    fi
done

# Every library the launcher and the modules the app links (java.base, java.management) need is the
# runtime's own or one of Android, as a library it lacks only shows once the JVM fails to start on
# a device. The libraries of the desktop modules need X11 and the like, which Android has not
system=" libc.so libdl.so libm.so liblog.so "
pending=(bin/java lib/libjli.so lib/server/libjvm.so lib/libjava.so lib/libjimage.so lib/libzip.so
    lib/libnet.so lib/libnio.so lib/libverify.so lib/libsyslookup.so lib/libmanagement.so)
checked=" "
while [ ${#pending[@]} -gt 0 ]; do
    file=${pending[0]}
    pending=("${pending[@]:1}")
    for needed in $(readelf -d "$runtime/$file" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
        case "$system$checked" in *" $needed "*) continue ;; esac
        checked="$checked$needed "
        found=$(find "$runtime" -name "$needed" -print -quit)
        [ -n "$found" ] || { echo "The runtime lacks $needed, which $file links against" >&2; exit 1; }
        pending+=("${found#"$runtime"/}")
    done
done

tar -C "$work/runtime" -c openjdk-25 | xz -T0 -9 > "$output/openjdk-$arch.tar.xz"
