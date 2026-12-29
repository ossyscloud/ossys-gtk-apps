#!/usr/bin/env bash
# Geany 2.1, the GTK 3 text editor and IDE, with its own plugins and those of geany-plugins 2.1 that need
# nothing beyond the GTK stack, as the application /apps/Programming/!Geany: the program and its data are
# staged under .cache/ports/out/apps/Programming/!Geany, which `pnpm image` packs beside
# components/ossys-gtk-apps/apps/Programming/!Geany (its !Boot, !Run and sprite).
#
# Geany and geany-plugins are GPL-2.0-or-later (some plugins GPL-3.0-or-later, so the program is GPL-3.0-or-later): a
# separate program built here from their own sources and shipped with their licences and a note of the source (doc/,
# with this recipe, its files and the changes as patches); nothing of them is linked into or copied into OSSys's code. The program links the
# GTK stack (LGPL; components/ossys-lgpl/ports/gtk3) statically, with fpcast as every GTK program (../gtk3/link.sh), and is C++
# for Scintilla and Lexilla (ossys-c++ -pthread -fexceptions). No VTE (the terminal in the message window needs
# libvte, not ported), no translations, no single-instance socket problems (it is kept: a second `geany`
# hands its files to the first).
#
# Plugins are compiled into the program (components/ossys-lgpl/ports/gtk3/NOTES.md, "Static, plugins compiled in"): each
# plugin is compiled once, the global symbols its objects define are listed (plugins.ts), and it is compiled
# again with a header that renames each to ossys_<plugin>_<name>; plugins.ts then writes the table that
# staticdl.c (this program's dlopen and dlsym) serves them from, and the plugin directory holds an empty
# <plugin>.so for each, which Geany's scan finds. Geany is unpatched but for Scintilla (below). Its default
# build commands for C and C++ name clang and clang++ (the compilers in the image) instead of gcc and g++.
#
# Plugins of geany-plugins left out, for what they need: debugger and scope (VTE), geanylua (Lua), geanypg
# (GPGME), git-changebar and workbench (libgit2), geanygendoc (ctpl), geniuspaste and updatechecker (libsoup),
# markdown and webhelper (WebKitGTK), lsp (json-glib and jsonrpc-glib). And for their licence: geanymacro and
# geanynumberedbookmarks are under the GNU GPL version 2 only ("the GNU GPL version 2 rules apply"), which cannot be
# combined in one program with the plugins under version 3 or later, and here every plugin is linked into the program.
#
# spellcheck is over Enchant (../enchant: Hunspell built in, the image's dictionaries in /usr/share/hunspell). Its
# language, when the user has chosen none, is LANG's; with LANG unset or C it is British English (upstream: "en",
# which no dictionary is named). Like every plugin it is off until ticked in Tools > Plugin Manager; its own
# "Check spelling while typing" is off until set in its preferences (both upstream's defaults).
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
source "$(dirname "$0")/gtk-libraries.sh"
here="$(port geany)"
app="/apps/Programming/!Geany"
stage="$out$app"
gp_plugins=(addons autoclose automark codenav commander defineformat geanyctags geanydoc geanyextrasel geanyinsertnum
  geanyminiscript geanyprj geanyvc keyrecord latex lineoperations lipsum overview pairtaghighlighter pohelper pretty-printer projectorganizer sendmail shiftcolumn spellcheck tableconvert treebrowser vimode
  xmlsnippets)
own_plugins=(classbuilder export filebrowser htmlchars saveactions splitwindow)
"$(port enchant)/build.sh"
"$(port cairo-sjlj)/build.sh"
"$(port gdk-pixbuf-sjlj)/build.sh"
build="$ports/geany-build"
# (The program as linked, names kept, is given its wait-path list here on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$build/geany-linked" "$here/geany.freeze" "$1"; }
m_up_to_date geany gtk3 glib enchant cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" "$here/staticdl.c" "$here/plugins.ts" "$(port common)/logto.c" "$gtk3/link.sh" "$here/scintilla-position.patch" \
  "$here/gtk-libraries.sh" && [ -f "$stage/geany" ] && [ -f "$build/geany-linked" ] && { freeze "$stage/geany"; [ -f "$here/geany.freeze" ] && install -m 644 "$here/geany.freeze" "$stage/doc/ossys/"; exit 0; }

export PKG_CONFIG="$pkgconfig --static"
export CXX="$repo/toolchains/musl/ossys-c++ -fexceptions"
# (Some of Lexilla's lexers name atoi with no <cstdlib>, which libstdc++ brings in by the way and libc++ does not.)
flags=(CFLAGS="-O2 -pthread" CXXFLAGS="-O2 -pthread -fexceptions -include cstdlib" LDFLAGS="-pthread")
rm -rf "$build" && mkdir -p "$build"
destdir="$build/destdir"

# ---- Geany.
url=https://github.com/geany/geany/releases/download/2.1.0/geany-2.1.tar.gz sha=8da944e82f78f3c4c6e6b054b7c562ab64ea37d4a3e7dc8576bed8a8160d3c2a
src="$(fetch "$url" "$sha")"
# (Scintilla takes Sci::Position, ptrdiff_t, to be int wherever it is 32 bits; here it is long, of the same size:
# a test of sizes becomes one of types, and RunStyles is made for ptrdiff_t as well as int.)
m_patch "$src" "$here/scintilla-position.patch"
cd "$src"
# (Open's tick for hidden files is one the system's file chooser has already: gtkfilechooserossys.c, ossys-lgpl's gtk3.)
sed -i 's|^\tcheck_hidden = gtk_check_button_new_with_mnemonic(_("Show _hidden files"));$|&\n\tg_object_set_data(G_OBJECT(check_hidden), "gtk-file-chooser-has", GINT_TO_POINTER(1));|' src/dialogs.c
grep -q gtk-file-chooser-has src/dialogs.c || { echo "port: geany: src/dialogs.c has changed" >&2; exit 1; }
quietly configure.log ./configure "${host_args[@]}" --prefix="$app" --enable-static --disable-shared --disable-vte \
  --disable-html-docs --disable-pdf-docs --disable-api-docs --disable-gtkdoc-header --disable-nls --disable-binreloc "${flags[@]}"
# (ctags' C parser, in libgeany, calls setjmp: compiled with -ossys-sjlj, as the program is linked, with no Asyncify;
# make's own link of the program, not used, takes the same flavours as gtk_link does, below.)
mkdir -p "$ports/gtk-sjlj" && "$CC" -pthread -O2 -c "$(port gnuplot)/nofork.c" -o "$ports/gtk-sjlj/nofork.o"
quietly build.log nice make -j4 CFLAGS="-O2 -pthread -ossys-sjlj" LDFLAGS="-pthread -ossys-sjlj -L$ports/gdk-pixbuf-sjlj/lib \
  -L$ports/cairo-sjlj/lib -L$ports/dev-threads-sjlj/lib $ports/gtk-sjlj/nofork.o"
# (No desktop entry: it is made by msgfmt, which the build machine has not got, and the desktop does not read it.)
quietly install.log make install DESTDIR="$destdir" desktop_DATA=
libgeany="$src/src/.libs/libgeany.a"
[ -f "$libgeany" ] || { echo "port: geany: no libgeany.a" >&2; exit 1; }

# ---- A plugin, compiled twice: plugin_objects <name> <objects-dir> <make-dir> <make target...>.
# (The first compilation gives the names its objects define; the second renames them apart.)
plugin_objects=()
compile_plugin() {
  local name="$1" dir="$2"; shift 2
  local id="${name//[^A-Za-z0-9_]/_}" rename="$build/rename-$name.h"
  (cd "$dir" && make clean >/dev/null 2>&1) || true
  : > "$rename"
  (cd "$dir" && quietly "$build/$name-1.log" make -j4 "$@")
  mapfile -t objs < <(find "$dir" -name '*.o' ! -path '*/.libs/*' -newer "$rename" | sort)
  [ ${#objs[@]} -gt 0 ] || { echo "port: geany: plugin $name built no objects" >&2; exit 1; }
  node "$here/plugins.ts" names "${objs[@]}" | sed "s/.*/#define & ossys_${id}_&/" > "$rename"
  (cd "$dir" && make clean >/dev/null 2>&1) || true
  (cd "$dir" && quietly "$build/$name-2.log" make -j4 "$@" CPPFLAGS="-include $rename")
  mkdir -p "$build/objs/$name"
  for o in "${objs[@]}"; do cp "$o" "$build/objs/$name/$(echo "${o#$dir/}" | tr / _)"; done
  plugin_objects+=("$name:$(ls "$build/objs/$name"/*.o | paste -sd,)")
}
for p in "${own_plugins[@]}"; do compile_plugin "$p" "$src/plugins" "$p.la"; done

# ---- geany-plugins, configured against the Geany just installed (its headers), each plugin compiled as above.
sed -e "s|^prefix=.*|prefix=$destdir$app|" "$destdir$app/lib/pkgconfig/geany.pc" > "$pcdir/geany.pc"
gurl=https://plugins.geany.org/geany-plugins/geany-plugins-2.1.tar.gz gsha=77ec3da07be809357ba9c986e9b72d2eca343008ccc0793673c9dcac2ad8dae1
gsrc="$(fetch "$gurl" "$gsha")"
cd "$gsrc"
# (spellcheck's language with none in the locale: British English, for which there is a dictionary, not "en".)
[ "$(grep -c 'lang = "en";' spellcheck/src/speller.c)" = 2 ] || { echo "port: geany: spellcheck's default language has moved" >&2; exit 1; }
sed -i 's/lang = "en";/lang = "en_GB";/' spellcheck/src/speller.c
enable=(); for p in "${gp_plugins[@]}"; do enable+=("--enable-$p"); done
quietly configure.log ./configure "${host_args[@]}" --prefix="$app" \
  --enable-static --disable-shared --disable-nls --disable-cppcheck --disable-extra-c-warnings --disable-all-plugins \
  --enable-utilslib "${enable[@]}" "${flags[@]}"
(cd utils && quietly "$build/utils.log" make -j4)
# (noinst_PROGRAMS: vimode's stand-alone viw, which links against a shared libgeany.)
for p in "${gp_plugins[@]}"; do compile_plugin "$p" "$gsrc/$p" noinst_PROGRAMS=; done
quietly install-plugins.log make install DESTDIR="$destdir" noinst_PROGRAMS=
utils=$(find "$gsrc/utils" -name '*.a' -path '*/.libs/*' | head -1)

# ---- The program: Geany, the plugins, their table and this program's dlopen.
node "$here/plugins.ts" table "$build/plugin-table.c" "${plugin_objects[@]}"
"$CC" -pthread -O2 -c "$build/plugin-table.c" -o "$build/plugin-table.o"
"$CC" -pthread -O2 -Wall -Werror -c "$here/staticdl.c" -o "$build/staticdl.o"
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
all_objs=(); for p in "${plugin_objects[@]}"; do IFS=, read -ra o <<< "${p#*:}"; all_objs+=("${o[@]}"); done
t0=$(date +%s)
# (Without Asyncify, -ossys-sjlj (../../../ossys-lgpl/ports/gtk3/link.sh): 20 MB, not 42, and its window is drawn about
# a quarter sooner. Asyncify only on the functions at its waits (geany.freeze, recorded as its header says), so that a
# suspend freezes it there; elsewhere, in a dialog's own loop, it is started again.)
GTK_SJLJ=1 OSSYS_CC_DEBUG=1 quietly "$build/link.log" gtk_link "$build/geany-linked" -fexceptions \
  "$src/src/main.o" "$build/logto.o" "$build/staticdl.o" "$build/plugin-table.o" "${all_objs[@]}" ${utils:+"$utils"} "$libgeany" \
  $($PKG_CONFIG --libs gtk+-3.0 gmodule-2.0 libxml-2.0 enchant-2)
quietly "$build/freeze.log" freeze "$build/geany"
echo "port: geany linked in $(( $(date +%s) - t0 )) s"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/lib/geany" "$stage/doc"
install -m 755 "$build/geany" "$stage/geany"
cp -a "$destdir$app/share" "$stage/"
rm -rf "$stage/share/man" "$stage/share/locale" "$stage/share/doc" "$stage/share/applications"
# (Caches of Geany's own icons with their pixels in them, as the system's Adwaita has (../gtk3/runtime.sh): its
# toolbar and symbol list are then drawn from one file each, not a fetch per PNG at the first start of a session.)
for t in hicolor Tango; do gtk-update-icon-cache -q -f -t --include-image-data "$stage/share/icons/$t"; done
for p in "${plugin_objects[@]}"; do : > "$stage/lib/geany/${p%%:*}.so"; done
# (clang and clang++ for C and C++, as the image has them.)
for f in "$stage/share/geany/filedefs/filetypes.c" "$stage/share/geany/filedefs/filetypes.cpp"; do
  sed -i -e 's/\bgcc\b/clang/g' -e 's/\bg++\b/clang++/g' "$f"
done
# (Execute for JavaScript and TypeScript runs node, as Python's runs python; node strips TypeScript's types itself.)
for f in "$stage/share/geany/filedefs/filetypes.javascript" "$stage/share/geany/filedefs/filetypes.TypeScript.conf"; do
  sed -i '/^\[build-menu\]/a EX_00_LB=_Execute\nEX_00_CM=node "%f"\nEX_00_WD=' "$f"
done
install -m 644 "$src/COPYING" "$stage/doc/COPYING"
# (Each plugin of geany-plugins has its own licence file.)
mkdir -p "$stage/doc/geany-plugins"
for p in "${gp_plugins[@]}"; do [ -f "$gsrc/$p/COPYING" ] && install -m 644 "$gsrc/$p/COPYING" "$stage/doc/geany-plugins/$p.COPYING"; done
# Scintilla's and Lexilla's licence (the same text), which asks to go with every copy.
install -m 644 "$src/scintilla/License.txt" "$stage/doc/scintilla.License.txt"
# The licences of the libraries linked into the program (the GTK stack, LGPL and others), one file each, with a line
# for each in the note of the source (gtk-libraries.sh: the source directories' names give the versions linked).
linked="$(gtk_libraries "$stage/doc" enchant-2.8.2/COPYING.LIB hunspell-1.7.2/COPYING.LESSER hunspell-1.7.2/COPYING.MPL hunspell-1.7.2/COPYING \
  glib-2.88.4/COPYING gtk-3.24.52/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING cairo-1.18.4/COPYING-LGPL-2.1 \
  cairo-1.18.4/COPYING-MPL-1.1 atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING \
  fontconfig-2.16.0/COPYING pcre2-10.47/LICENCE.md libepoxy-1.5.10/COPYING freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE \
  zlib-1.4/LICENSE libxml2-2.15.4/Copyright pixman-0.46.4/COPYING libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING \
  libXext-1.3.7/COPYING libXrender-0.9.13/COPYING libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING \
  libXcursor-1.2.3/COPYING)"
# This recipe and its files, the changes against each release as a patch (patch -p1 in its directory), and the note.
mkdir -p "$stage/doc/ossys"
install -m 644 -t "$stage/doc/ossys" "$here/build.sh" "$here/scintilla-position.patch" "$here/staticdl.c" "$here/plugins.ts" \
  "$here/gtk-libraries.sh" $([ -f "$here/geany.freeze" ] && echo "$here/geany.freeze")
orig="$(mktemp)"
for f in filetypes.c filetypes.cpp filetypes.javascript filetypes.TypeScript.conf; do
  tar -xzOf "$ports/$(basename "$url")" "geany-2.1/data/filedefs/$f" > "$orig"
  diff -u --label "a/data/filedefs/$f" --label "b/data/filedefs/$f" "$orig" "$stage/share/geany/filedefs/$f" || [ $? = 1 ]
done > "$stage/doc/ossys/changes.diff"
[ "$(grep -c '^+++ ' "$stage/doc/ossys/changes.diff")" = 4 ]
tar -xzOf "$ports/$(basename "$gurl")" geany-plugins-2.1/spellcheck/src/speller.c > "$orig"
{ diff -u --label a/spellcheck/src/speller.c --label b/spellcheck/src/speller.c "$orig" "$gsrc/spellcheck/src/speller.c" || [ $? = 1 ]; } \
  > "$stage/doc/ossys/geany-plugins-changes.diff"
rm -f "$orig"
[ "$(grep -c '^+++ ' "$stage/doc/ossys/geany-plugins-changes.diff")" = 1 ]
musl="$(cut -d' ' -f1 "$repo/.cache/sysroot-threads/.built-from")"
tar -xzOf "$repo/.cache/toolchains/musl-$musl.tar.gz" "musl-$musl/COPYRIGHT" > "$stage/doc/libraries/musl.COPYRIGHT"
# (Built with -ossys-sjlj: setjmp and longjmp on WebAssembly's exceptions, no Asyncify but on the functions its wait-path list names.)
asyncify="$(printf '\nsetjmp and longjmp are WebAssembly exceptions (-ossys-sjlj), and the program has no Asyncify%s.' \
  "$([ -f "$here/geany.freeze" ] && printf ' but on the functions at its waits, ossys/geany.freeze, so that a suspended session can freeze it there' || true)")"
opening="Geany 2.1, with plugins of its own and of geany-plugins 2.1, as built for OSSys: the program /apps/Programming/!Geany/geany, its data in share/, and an empty <plugin>.so in lib/geany for each plugin compiled into it: ${own_plugins[*]} (Geany's own) and ${gp_plugins[*]} (geany-plugins')."
cat > "$stage/doc/SOURCE" <<EOT
$(printf '%s\n' "$opening" | fold -s -w 116 | sed 's/ *$//')

Geany is free software under the GNU General Public License, version 2 or (at your option) any later version
(COPYING, here; the sources say which version). Its editing component, Scintilla, and Lexilla, its lexers, are
under their own licence (scintilla.License.txt, here). geany-plugins' plugins each carry their own licence
(geany-plugins/<plugin>.COPYING, here; overview's and treebrowser's are empty in the release): most are under the
GNU GPL version 2 or later; commander, geanydoc, geanyprj and pohelper under the GNU GPL version 3 or later;
pairtaghighlighter is under a BSD licence (geany-plugins/pairtaghighlighter.COPYING); overview states the GPL,
version 2 or later, in its sources, and treebrowser, in its README, Geany's licence. So this program as a whole,
Geany with every plugin compiled into it, is under the GNU GPL version 3 or (at your option) any later version.
Two plugins of geany-plugins 2.1 are left out for their licence: geanymacro and geanynumberedbookmarks say that "the
GNU GPL version 2 rules apply" (version 2 only), which cannot be combined in one program with the plugins under
version 3 or later. OSSys's changes are under the licence of what they change.

  Geany:           $url
                   SHA-256 $sha
  geany-plugins:   $gurl
                   SHA-256 $gsha

OSSys's changes, with the reasons in ossys/build.sh (OSSys's components/ossys-gtk-apps/ports/geany/build.sh, copied here), which
makes them and gives the configuration:
- ossys/scintilla-position.patch (patch -p1 in Geany's directory), to Scintilla's src/CellBuffer.cxx and
  RunStyles: a test of sizes becomes one of types, and RunStyles is made for ptrdiff_t as well as int (Scintilla
  took its 32-bit position to be an int, which here is a long of the same size).
- ossys/changes.diff (patch -p1 in Geany's directory), to four of Geany's files of file types, as installed: the
  commands for C and C++ name clang and clang++, not gcc and g++, and Execute for JavaScript and TypeScript runs node.
- one line added to Geany's src/dialogs.c by ossys/build.sh (sed): Open's tick for hidden files is marked as one
  OSSys's file chooser has already.
- ossys/geany-plugins-changes.diff (patch -p1 in geany-plugins' directory), to spellcheck/src/speller.c: with no
  language in the locale, British English (en_GB), for which there is a dictionary, rather than "en".
Every plugin is compiled into the program: compiled once, its global names listed by ossys/plugins.ts, then
compiled again with a header renaming each to ossys_<plugin>_<name>; ossys/plugins.ts then writes, from the
objects, the table from which ossys/staticdl.c, the program's dlopen and dlsym, serves them. plugins.ts and
staticdl.c are OSSys's own (GPL-2.0-or-later), as is its log redirection (ossys/libraries/gtk3/logto.c, BSD-3-Clause), compiled in.
Left out: the terminal (VTE), translations, the plugins of geany-plugins that need libraries not ported
(ossys/build.sh names them), and the two under version 2 only (above).

Compiled for WebAssembly by OSSys's ossys-cc and ossys-c++ (clang and wasm-ld of wasi-sdk 34.0, with threads and C++
exceptions, then Binaryen passes over the linked program: adapters for calls through function pointers of the wrong
type, as for every GTK program (ossys/libraries/gtk3/link.sh), and a check for signals in its loops).$asyncify
It is statically linked with, each built by its recipe in OSSys's toolchains/ports:
$linked
  libc++, libc++abi and libunwind of LLVM $(sed -n 's/^version=//p' "$(port libcxx)/build.sh") (Apache-2.0 WITH LLVM-exception);
  musl $musl, the C library, with OSSys's port to wasm32, threaded (MIT: libraries/musl.COPYRIGHT);
  compiler-rt's builtins, from LLVM (Apache-2.0 WITH LLVM-exception).
EOT
mark_built geany
echo "port: geany 2.1 -> $stage: program $(( $(stat -c %s "$stage/geany") / 1024 )) KiB, data $(du -sk "$stage/share" | cut -f1) KiB, plugins ${#plugin_objects[@]}"
