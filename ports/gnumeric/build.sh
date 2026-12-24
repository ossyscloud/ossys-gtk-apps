#!/usr/bin/env bash
# Gnumeric 1.12.62, the GTK 3 spreadsheet, as the application /apps/Office/!Gnumeric, and its command-line tools
# (ssconvert, ssindex, ssgrep, ssdiff) as /usr/bin links to the same program (multicall.c). The program and its
# data are staged under .cache/ports/out/apps/Office/!Gnumeric, which `pnpm image` packs beside
# components/ossys-gtk-apps/apps/Office/!Gnumeric (its !Boot, !Run and sprite); the links under .cache/ports/out/usr/bin.
#
# Gnumeric and GOffice are GPL (Gnumeric GPL-2.0-only or GPL-3.0-only; GOffice GPL-2.0 or GPL-3.0): separate programs
# built here from their own sources and shipped with their licences and a note of the source (doc/, with this recipe
# and its files); nothing of them is linked into or copied into OSSys's code. The program links GOffice (components/ossys-gtk-apps/ports/goffice), libgsf (components/ossys-lgpl/ports/libgsf) and the
# GTK stack (components/ossys-lgpl/ports/gtk3) statically, with fpcast as every GTK program (../gtk3/link.sh), and since
# 24 Dec 2026 without Asyncify: -ossys-sjlj, as Geany (../geany), with the cairo and gdk-pixbuf flavours for it, and
# Asyncify only on the functions at its waits (gnumeric.freeze, recorded as its header says), so that a suspend
# freezes it there; elsewhere it is started again.
#
# Plugins are compiled into the program, Gnumeric's here and GOffice's in its recipe (../goffice/plugins.sh); this
# program's dlopen (staticdl.c) serves them from a table, and each plugin directory holds an empty <module>.so,
# which GModule opens. Gnumeric itself is unpatched. Left out: the Python and Perl plugin loaders and their
# plugins, Applix (the release lacks the source of its saver, applix-write.c), GDA and GNOME-DB (databases), psiconv (Psion), paradox (pxlib), the goffice component (embedding
# Gnumeric in AbiWord), the help files, introspection and translations. intltool and gettext are not on the
# build machine: ../goffice/intltool.sh stands in for them. Its configuration is GOffice's key file
# (~/.config/gnumeric), not GSettings.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
source "$(port geany)/gtk-libraries.sh"
here="$(port gnumeric)"
source "$(port goffice)/plugins.sh"
app="/apps/Office/!Gnumeric"
stage="$out$app"
tools=(ssconvert ssindex ssgrep ssdiff)
skip_plugins=" applix python-loader py-func perl-loader perl-func gda gnome-db psiconv paradox sample_datasource uihello gnome-glossary "
"$(port cairo-sjlj)/build.sh"
"$(port gdk-pixbuf-sjlj)/build.sh"
build="$ports/gnumeric-build"
# (The program as linked, names kept, is given its wait-path list on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$build/gnumeric-linked" "$here/gnumeric.freeze" "$1"; }
m_up_to_date gnumeric goffice libgsf gtk3 cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" "$here/staticdl.c" "$here/multicall.c" "$(port common)/logto.c" "$gtk3/link.sh" \
  "$(port geany)/plugins.ts" "$(port goffice)/plugins.sh" "$(port geany)/gtk-libraries.sh" \
  && [ -f "$stage/gnumeric" ] && [ -f "$build/gnumeric-linked" ] \
  && { freeze "$stage/gnumeric"; [ -f "$here/gnumeric.freeze" ] && install -m 644 "$here/gnumeric.freeze" "$stage/doc/ossys/"; exit 0; }
source "$(port goffice)/intltool.sh"
export PATH="$native/bin:$PATH" PKG_CONFIG="$pkgconfig"
gores="GLIB_COMPILE_RESOURCES=$native/bin/glib-compile-resources"

rm -rf "$build" && mkdir -p "$build/plugins"
destdir="$build/destdir"
url=https://download.gnome.org/sources/gnumeric/1.12/gnumeric-1.12.62.tar.xz sha=89331121321b9bad72d37af5a6d13a0a636f0fbb0880f0ea1f2cf8b7ab9ae631
src="$(fetch "$url" "$sha")"
# (configure asks for bison, itstool and xmllint, which the build machine has not got: the expression parser bison makes,
# src/parser.c, comes made in the release, newer than its grammar, so make never runs it; the others are for the help
# (doc/), not built. Stand-ins that refuse.)
for t in bison itstool xmllint; do
  printf '#!/bin/sh\necho "%s: not on the build machine (components/ossys-gtk-apps/ports/gnumeric/build.sh)" >&2\nexit 1\n' "$t" > "$build/no-$t"
  chmod +x "$build/no-$t"
done
cd "$src"
quietly "$build/configure.log" ./configure "${host_args[@]}" --prefix="$app" --enable-static --disable-shared \
  --disable-nls --disable-introspection --disable-gtk-doc --disable-component --disable-schemas-compile \
  --without-perl --without-python --without-gda --without-psiconv --without-paradox --with-zlib="$dev" \
  YACC="$build/no-bison" ITSTOOL="$build/no-itstool" XMLLINT="$build/no-xmllint" CFLAGS="-O2 -pthread" LDFLAGS="-pthread"
# (What src/'s BUILT_SOURCES names first, as `make all` would: the library is all that is wanted of src/.)
quietly "$build/built-sources.log" make -C src gnm-marshalers.c gnm-marshalers.h gnmresources.c gnmresources.h gnumeric-paths.h "$gores"
quietly "$build/build.log" nice make -j4 -C src libspreadsheet.la "$gores"
libss="$src/src/.libs/libspreadsheet.a"
[ -f "$libss" ] || { echo "port: gnumeric: no libspreadsheet.a" >&2; exit 1; }

# ---- The programs' mains, renamed for multicall.c.
cd "$src/src"
cppflags="$(sed -n 's/^CPPFLAGS = //p' Makefile)"
for m in gnumeric:main-application "${tools[@]/%/:}"; do
  name="${m%%:*}" file="${m#*:}"; file="${file:-$name}"
  rm -f "$file.o"
  quietly "$build/main-$name.log" make "$file.o" "$gores" CPPFLAGS="$cppflags -Dmain=ossys_${name}_main" CFLAGS="-O2 -pthread -Wno-missing-prototypes"
  cp "$file.o" "$build/main-$name.o"
done
quietly "$build/io-context.log" make io-context-gtk.o "$gores"
cd "$src"

# ---- The plugins, each compiled twice (../goffice/plugins.sh) and then installed for its plugin.xml and data.
plugin_objects=()
for d in plugins/*/; do
  d="${d%/}"; name="${d#plugins/}"
  [ -f "$d/Makefile" ] && [ -f "$d/plugin.xml.in" ] || continue
  case "$skip_plugins" in *" $name "*) continue ;; esac
  (cd "$d" && quietly "$build/$name-xml.log" make plugin.xml)
  module="$(module_file "$d/plugin.xml")"
  [ -n "$module" ] || continue
  # (A plugin is installed under a directory of its own name, which is not always its source's: lotus-123's is lotus.)
  inst="$(sed -n 's/^gnumeric_plugin_[a-z0-9_]*dir = \$(gnumeric_plugindir)\///p' "$d/Makefile.am" | head -1)"
  name="${inst:-$name}"
  compile_plugin "$name" "$module" "$src/$d" "$build/plugins/$name"
  quietly "$build/$name-install.log" make -C "$d" install DESTDIR="$destdir"
  plugin_objects+=("$name/$module:$(ls "$build/plugins/$name"/*.o | paste -sd,)")
done
goroot="$ports/goffice-root"
for d in "$goroot/plugins"/*/; do
  d="${d%/}"; name="${d##*/}"
  xml="$goroot$app/lib/goffice/0.10.62/plugins/$name/plugin.xml"
  plugin_objects+=("$name/$(module_file "$xml"):$(ls "$d"/*.o | paste -sd,)")
done
# The data the program reads: the templates (autoformats), the icons.
for d in templates icons; do quietly "$build/install-$d.log" make -C "$d" install DESTDIR="$destdir"; done

# ---- The program: Gnumeric, the tools, the plugins, their table and this program's dlopen.
node "$(port geany)/plugins.ts" table "$build/plugin-table.c" "${plugin_objects[@]}"
"$CC" -pthread -O2 -c "$build/plugin-table.c" -o "$build/plugin-table.o"
"$CC" -pthread -O2 -Wall -Werror -c "$here/staticdl.c" -o "$build/staticdl.o"
"$CC" -pthread -O2 -Wall -Werror -c "$here/multicall.c" -o "$build/multicall.o"
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
all_objs=(); for p in "${plugin_objects[@]}"; do IFS=, read -ra o <<< "${p#*:}"; all_objs+=("${o[@]}"); done
t0=$(date +%s)
GTK_SJLJ=1 OSSYS_CC_DEBUG=1 quietly "$build/link.log" gtk_link "$build/gnumeric-linked" \
  "$build/multicall.o" "$build/logto.o" "$build"/main-*.o "$src/src/io-context-gtk.o" "$build/staticdl.o" "$build/plugin-table.o" \
  "${all_objs[@]}" "$libss" $($PKG_CONFIG --libs libgoffice-0.10 libgsf-1 gtk+-3.0 gmodule-2.0 libxml-2.0 fribidi) -lm
quietly "$build/freeze.log" freeze "$build/gnumeric"
echo "port: gnumeric linked in $(( $(date +%s) - t0 )) s"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/doc/libraries"
install -m 755 "$build/gnumeric" "$stage/gnumeric"
cp -a "$destdir$app/lib" "$destdir$app/share" "$stage/"
cp -a "$goroot$app/lib/goffice" "$stage/lib/"
[ -d "$goroot$app/share" ] && cp -a "$goroot$app/share/." "$stage/share/"
find "$stage/lib" \( -name '*.la' -o -name '*.a' -o -name '*.so' \) -delete
for p in "${plugin_objects[@]}"; do
  key="${p%%:*}"
  dir="$(find "$stage/lib" -type d -path "*/plugins/${key%/*}" | head -1)"
  [ -n "$dir" ] || { echo "port: gnumeric: no installed directory for plugin $key" >&2; exit 1; }
  : > "$dir/${key#*/}.so"
done
rm -rf "$stage/share/locale" "$stage/share/man" "$stage/share/applications" "$stage/share/metainfo" "$stage/share/doc"
[ -d "$stage/share/icons/hicolor" ] && gtk-update-icon-cache -q -f -t --include-image-data "$stage/share/icons/hicolor"
install -m 644 "$src/COPYING" "$stage/doc/COPYING"
for f in COPYING-gpl2 COPYING-gpl3; do [ -f "$src/$f" ] && install -m 644 "$src/$f" "$stage/doc/$f"; done
# The licences of GOffice, libgsf and the GTK stack's libraries linked into the program, one file each, with a line
# for each in the note of the source (../geany/gtk-libraries.sh: the source directories' names give the versions).
linked="$(gtk_libraries "$stage/doc" goffice-0.10.62/COPYING libgsf-1.14.61/COPYING glib-2.88.4/COPYING gtk-3.24.52/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING cairo-1.18.4/COPYING-LGPL-2.1 \
  cairo-1.18.4/COPYING-MPL-1.1 atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING \
  fontconfig-2.16.0/COPYING pcre2-10.47/LICENCE.md libepoxy-1.5.10/COPYING freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE \
  zlib-1.4/LICENSE libxml2-2.15.4/Copyright pixman-0.46.4/COPYING libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING \
  libXext-1.3.7/COPYING libXrender-0.9.13/COPYING libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING \
  libXcursor-1.2.3/COPYING)"
# This recipe and the files it builds with, and the note.
mkdir -p "$stage/doc/ossys"
install -m 644 -t "$stage/doc/ossys" "$here/build.sh" "$here/multicall.c" "$here/staticdl.c" "$(port geany)/plugins.ts" \
  "$(port geany)/gtk-libraries.sh" $([ -f "$here/gnumeric.freeze" ] && echo "$here/gnumeric.freeze")
musl="$(cut -d' ' -f1 "$repo/.cache/sysroot-threads/.built-from")"
tar -xzOf "$repo/.cache/toolchains/musl-$musl.tar.gz" "musl-$musl/COPYRIGHT" > "$stage/doc/libraries/musl.COPYRIGHT"
# (Built with -ossys-sjlj: setjmp and longjmp on WebAssembly's exceptions, no Asyncify but on the functions its wait-path list names.)
asyncify="$(printf '\nsetjmp and longjmp are WebAssembly exceptions (-ossys-sjlj), and the program has no Asyncify%s.' \
  "$([ -f "$here/gnumeric.freeze" ] && printf ' but on the functions at its waits, ossys/gnumeric.freeze, so that a suspended session can freeze it there' || true)")"
cat > "$stage/doc/SOURCE" <<EOT
Gnumeric 1.12.62, as built for OSSys: the program /apps/Office/!Gnumeric/gnumeric, which is also ssconvert, ssindex,
ssgrep and ssdiff (links in /usr/bin), with its plugins and GOffice's compiled in, and its data (lib/, share/).

Gnumeric is free software under your choice of the GNU General Public License version 2 or version 3 (COPYING,
COPYING-gpl2 and COPYING-gpl3, here; the sources say "version 2 of the License, or (at your option) version 3").
GOffice, linked in, is under the same choice of licences (libraries/goffice-0.10.62.COPYING). OSSys's changes are
under the licence of what they change.

  The release:  $url
                SHA-256 $sha

OSSys changed none of Gnumeric's files. ossys/build.sh (OSSys's components/ossys-gtk-apps/ports/gnumeric/build.sh, copied here)
gives the configuration (no Python or Perl plugins, no databases, Psion or Paradox, no help, introspection or
translations) and builds the program from Gnumeric's library and plugins: the mains of gnumeric and of the four
tools are compiled with main renamed (-Dmain=ossys_<name>_main) for ossys/multicall.c, which chooses one by the name
the program is started by; every plugin is compiled twice (OSSys's components/ossys-gtk-apps/ports/goffice/plugins.sh, in
ossys/libraries/goffice: its global names listed by ossys/plugins.ts, then renamed apart), and served from a table,
which ossys/plugins.ts writes from the objects, by ossys/staticdl.c, the program's dlopen and dlsym. multicall.c,
staticdl.c and plugins.ts are OSSys's own (GPL-2.0-or-later), as is its log redirection
(ossys/libraries/gtk3/logto.c, BSD-3-Clause), compiled in. The build machine has no intltool, gettext, bison, itstool or
xmllint: ossys/libraries/goffice/intltool.sh stands in for intltool, and the others are stand-ins that refuse (the
parser bison makes, src/parser.c, is in the release).

Compiled for WebAssembly by OSSys's ossys-cc and ossys-c++ (clang and wasm-ld of wasi-sdk 34.0, with threads, then
Binaryen passes over the linked program: adapters for calls through function pointers of the wrong type, as for
every GTK program (ossys/libraries/gtk3/link.sh), and a check for signals in its loops).$asyncify
It is statically linked with, each built by its recipe in OSSys's toolchains/ports:
$linked
  libc++ and libc++abi of LLVM $(sed -n 's/^version=//p' "$(port libcxx)/build.sh") (Apache-2.0 WITH LLVM-exception);
  musl $musl, the C library, with OSSys's port to wasm32, threaded (MIT: libraries/musl.COPYRIGHT);
  compiler-rt's builtins, from LLVM (Apache-2.0 WITH LLVM-exception).
EOT
# The command-line tools: links to the program in /usr/bin.
mkdir -p "$out/usr/bin"
for t in "${tools[@]}"; do ln -sfn "../../apps/Office/!Gnumeric/gnumeric" "$out/usr/bin/$t"; done
mark_built gnumeric
echo "port: gnumeric 1.12.62 -> $stage: program $(( $(stat -c %s "$stage/gnumeric") / 1024 )) KiB, data $(du -sk --exclude=gnumeric "$stage" | cut -f1) KiB, plugins ${#plugin_objects[@]}"
