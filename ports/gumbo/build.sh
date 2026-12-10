#!/usr/bin/env bash
# gumbo-parser 0.14.1, the HTML5 parser (C99) Claws Mail's HTML viewer (litehtml_viewer, ../claws-mail) reads
# messages with, as a static library. Licence: Apache-2.0 (doc/COPYING). Unpatched. Threads only, as the GTK stack
# is (components/ossys-lgpl/ports/gtk3/NOTES.md): built with ossys-cc -pthread into .cache/ports/dev-threads, with gumbo.pc;
# nothing in the image.
#
# Its release is a tag of its repository (Codeberg's archive of it, saved under a name of its own). The library is
# its twelve C files (the list in its meson.build), compiled here directly: its gperf tables come made, and its build
# systems would add nothing for a static library.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
m_up_to_date gumbo && [ -f "$dev/lib/libgumbo.a" ] && exit 0

file="$ports/gumbo-parser-0.14.1.tar.gz"
[ -f "$file" ] || curl -fsSL -o "$file" https://codeberg.org/gumbo-parser/gumbo-parser/archive/0.14.1.tar.gz
echo "ba5d13b9b508ec693613b3b61518163aced38f8e885f7e28dc047348a4e61365  $file" | sha256sum -c - >/dev/null
src="$ports/gumbo-parser-0.14.1"
rm -rf "$src" && mkdir -p "$src/obj" && tar -xf "$file" -C "$src" --strip-components=1
cd "$src"
for f in attribute char_ref char_ref_gperf error parser string_buffer string_piece tag tokenizer utf8 util vector; do
  "$CC" -pthread -O2 -std=c99 -Isrc -c "src/$f.c" -o "obj/$f.o" || exit 1
done
rm -f "$dev/lib/libgumbo.a"
"$AR" rcs "$dev/lib/libgumbo.a" obj/*.o
install -m 644 src/gumbo.h src/tag_enum.h "$dev/include/"
cat > "$dev/lib/pkgconfig/gumbo.pc" <<EOT
prefix=$dev
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: Gumbo
Description: A fully-compliant HTML5 parser.
Version: 0.14.1
Libs: -L\${libdir} -lgumbo
Cflags: -I\${includedir}
EOT
mark_built gumbo
echo "port: gumbo 0.14.1 (threads) -> $(( $(stat -c %s "$dev/lib/libgumbo.a") / 1024 )) KiB"
