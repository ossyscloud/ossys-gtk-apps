#!/usr/bin/env bash
# Boost 1.92.0's headers, for ports written against Boost's header-only parts (AbiWord: shared_ptr, bind, function,
# lexical_cast, format, string algorithms). No library of Boost is compiled. Licence: the Boost Software Licence 1.0
# (LICENSE_1_0.txt, which a program that ships compiled Boost code need not carry). Into
# .cache/ports/dev-threads/include/boost; nothing in the image.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
up_to_date boost && [ -f "$dev/include/boost/version.hpp" ] && exit 0

file="$ports/boost-1.92.0-b2-nodocs.tar.xz"
[ -f "$file" ] || curl -fsSL -o "$file" https://github.com/boostorg/boost/releases/download/boost-1.92.0/boost-1.92.0-b2-nodocs.tar.xz
echo "ea7b982002cc9dfbe59b0b217b206f470dc75f3de0bb2973d844118934d82411  $file" | sha256sum -c - >/dev/null
rm -rf "$dev/include/boost"
# (The headers alone: boost-1.92.0/boost/..., without the sources and tests of every library.)
tar -xf "$file" -C "$dev/include" --strip-components=1 boost-1.92.0/boost
mark_built boost
echo "port: boost 1.92.0 headers -> $(du -sk "$dev/include/boost" | cut -f1) KiB"
