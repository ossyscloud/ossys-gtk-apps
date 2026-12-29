#!/usr/bin/env bash
# Mousepad 0.7.0, Xfce's simple text editor (GTK 3, over GtkSourceView 4: ../gtksourceview), as the application
# /apps/Programming/!Mousepad: the program and its data are staged under .cache/ports/out/apps/Programming/!Mousepad,
# which `pnpm image` packs beside components/ossys-gtk-apps/apps/Programming/!Mousepad (its !Boot, !Run and sprite).
#
# Mousepad is GPL-2.0-or-later: a separate program built here from its own sources and shipped with its licence
# and a note of the source (doc/, with this recipe, its files and the changes below as a patch); nothing of it is
# linked into or copied into OSSys's code. It links the GTK stack (LGPL;
# components/ossys-lgpl/ports/gtk3) and GtkSourceView (LGPL) statically, with fpcast as every GTK program (../gtk3/link.sh),
# and logto.c (OSSys's own, ../gtk3: OSSYS_LOG_TO, so that !Run can be of the plain form). Its meson.build is
# trimmed of what needs the build machine's msgfmt (the desktop entry, the AppStream data, translations).
# It needs nothing of Xfce: no libxfce4ui (its shortcuts editor plugin), no polkit. Settings: GSettings, its schema
# compiled here into the application's own share/glib-2.0/schemas, which Mousepad adds to GSETTINGS_SCHEMA_DIR
# itself; !Run picks the memory backend, as Geany's does.
#
# One plugin, compiled into the program: spell checking (plugins/gspell-plugin, over gspell, ../gspell, and Enchant
# with the image's dictionaries). Mousepad loads plugins with g_module_open, which fails in a static program, so, as
# Claws Mail's plugin is (../claws-mail), the program carries a table of its two entry points (plugins.c here) and
# Geany's staticdl.c as its dlopen and dlsym, and lib/mousepad/plugins holds an empty libmousepad-plugin-gspell.so for
# Mousepad's scan to find. Two defaults changed in the schemas (settings last only as long as the program, so a
# plugin the user turned on would be off at the next start): the plugin is on (enabled-plugins, [] upstream), and the
# default language is that of the locale (default-language '', 'en_US' upstream: gspell then chooses by LANG, British
# English with none, ../gspell). Ctrl+K, or the plugin's entry in Preferences > Plugins, turns it off. One change to the
# plugin: a document's checker is made when the main loop is next idle, after the window is drawn (made at once, the
# dictionary's loading held the first window up by 0.7 to 0.9 s).
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
source "$(port geany)/gtk-libraries.sh"
here="$(port mousepad)"
app="/apps/Programming/!Mousepad"
stage="$out$app"
"$(port gspell)/build.sh"
"$(port cairo-sjlj)/build.sh"
"$(port gdk-pixbuf-sjlj)/build.sh"
linked="$ports/mousepad-linked"
# (The program as linked, names kept, is given its wait-path list here on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$linked" "$here/mousepad.freeze" "$1"; }
m_up_to_date mousepad gtk3 glib gtksourceview gspell cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" "$gtk3/link.sh" "$(port common)/logto.c" "$here/plugins.c" "$(port geany)/staticdl.c" \
  "$(port geany)/gtk-libraries.sh" && [ -f "$stage/mousepad" ] && [ -f "$linked" ] && { freeze "$stage/mousepad"; [ -f "$here/mousepad.freeze" ] && install -m 644 "$here/mousepad.freeze" "$stage/doc/ossys/"; exit 0; }

url=https://archive.xfce.org/src/apps/mousepad/0.7/mousepad-0.7.0.tar.xz sha=e86c59feb08126d4cace368432c16b2dee8e519aaca8a9d2b409ae1cdd200802
src="$(fetch "$url" "$sha")"
cd "$src"
# (Out of meson.build: the desktop entries and AppStream data, merged by msgfmt, and the translations.)
python3 -I - meson.build <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()
src = "."
def edit(path, old, new):
    t = open(f"{src}/{path}").read()
    if t.count(old) != 1:
        sys.exit(f"mousepad: {path}: expected one {old!r}, found {t.count(old)}")
    open(f"{src}/{path}", "w").write(t.replace(old, new))
edit("mousepad/org.xfce.mousepad.gschema.xml", """<key name="enabled-plugins" type="as">
      <default>[]</default>""", """<key name="enabled-plugins" type="as">
      <default>['mousepad-plugin-gspell']</default>""")
edit("plugins/gspell-plugin/org.xfce.mousepad.plugins.gspell.gschema.xml", "<default>'en_US'</default>", "<default>''</default>")
# The choice of encoding in the Open and Save As dialogs lists them all at once, not a few with "Show all encodings" under
# them, which would be a choice the system's file chooser gives back only when a file has been chosen.
edit("mousepad/mousepad-dialogs.c", """  for (n = 0; n < G_N_ELEMENTS (encodings); n++)
    if (encodings[n] != default_encoding && encodings[n] != system_encoding
        && encodings[n] != current_encoding)
      gtk_list_store_insert_with_values (list, NULL, n + n_rows++,
                                         0, mousepad_encoding_get_charset (encodings[n]),
                                         1, encodings[n], -1);

  /* add last items */
  gtk_list_store_insert_with_values (list, NULL, n_rows++, 0, NULL, 1, -1, -1);
  gtk_list_store_insert_with_values (list, NULL, n_rows++,
                                     0, _("Show all encodings"), 1, -3, -1);
""", """  for (n = 1; n < MOUSEPAD_N_ENCODINGS; n++)
    if (n != default_encoding && n != system_encoding && n != current_encoding)
      gtk_list_store_insert_with_values (list, NULL, n_rows++,
                                         0, mousepad_encoding_get_charset (n),
                                         1, n, -1);
""")
edit("mousepad/mousepad-dialogs.c", """  MousepadEncoding encodings[] = { MOUSEPAD_ENCODING_UTF_8, MOUSEPAD_ENCODING_ISO_8859_15 };
""", "")
# A document's spell checker (and so its dictionary, loaded by Hunspell) made when the main loop is next idle, after
# the window has been drawn, not before: made at once it held the first window up by 0.7 to 0.9 s in Chromium.
edit("plugins/gspell-plugin/gspell-plugin.c", """static void
gspell_plugin_document_added (GspellPlugin *plugin,
                              GtkWidget *widget)
{
  GspellPluginView *view;""", """static void
gspell_plugin_document_added_now (GspellPlugin *plugin,
                                  GtkWidget *widget);

typedef struct { GspellPlugin *plugin; GtkWidget *widget; } OssysLater;

static gboolean
ossys_document_added_later (gpointer data)
{
  OssysLater *later = data;

  if (!gtk_widget_in_destruction (later->widget) && gtk_widget_get_parent (later->widget) != NULL)
    gspell_plugin_document_added_now (later->plugin, later->widget);

  return G_SOURCE_REMOVE;
}

static void
ossys_later_free (gpointer data)
{
  OssysLater *later = data;

  g_object_unref (later->plugin);
  g_object_unref (later->widget);
  g_free (later);
}

static void
gspell_plugin_document_added (GspellPlugin *plugin,
                              GtkWidget *widget)
{
  OssysLater *later = g_new (OssysLater, 1);

  later->plugin = g_object_ref (plugin);
  later->widget = g_object_ref (widget);
  g_idle_add_full (G_PRIORITY_LOW, ossys_document_added_later, later, ossys_later_free);
}

static void
gspell_plugin_document_added_now (GspellPlugin *plugin,
                                  GtkWidget *widget)
{
  GspellPluginView *view;""")
start = s.index("desktop_files = [")
end = s.index("if polkit.found()")
s = s[:start] + s[end:]
s = s.replace("subdir('po')\n", "")
open(p, "w").write(s)
PY
build="$src/_ossys"
# (vcs_tag runs git in the source, which sits inside OSSys's own repository.)
export GIT_CEILING_DIRECTORIES="$ports"
OSSYS_CC_NOPOLL=1 quietly setup.log env -u CC -u AR -u RANLIB -u STRIP -u PKG_CONFIG "$meson" setup "$build" \
  --cross-file "$cross" --prefix="$app" --libdir=lib --buildtype=release -Doptimization=2 -Ddefault_library=static \
  -Dwrap_mode=nofallback -Dgtksourceview4=enabled -Dpolkit=disabled -Dgspell-plugin=disabled -Dshortcuts-plugin=disabled \
  -Dtest-plugin=disabled
# (meson links the program too, without fpcast; only its objects and libmousepad are used. The spell-checking plugin is
# left out of meson's build, which would link it as a module, and compiled here as libmousepad's files are.)
quietly build.log nice "$meson" compile -C "$build" -j 4
cflags="$(python3 -I -c 'import json, shlex, sys
c = [x["command"] for x in json.load(open(sys.argv[1])) if x["file"].endswith("mousepad-application.c")][0]
a = shlex.split(c)[1:]
out = []
skip = False
for w in a:
    if skip: skip = False; continue
    if w in ("-o", "-MQ", "-MF", "-c"): skip = True; continue
    if w == "-MD" or w.startswith("-fdiagnostics") or w.startswith("-DG_LOG_DOMAIN"): continue
    out.append(w)
print(shlex.join(out))' "$build/compile_commands.json")"
plugin_objs=()
for f in gspell-plugin mousepad-plugin-gspell; do
  (cd "$build" && eval "\"$ports/gtk3-cc\" $cflags $($pkgconfig --cflags gspell-1) '-DG_LOG_DOMAIN=\"mousepad-plugin-gspell\"' \
    -I../plugins -c ../plugins/gspell-plugin/$f.c -o $f.o")
  plugin_objs+=("$build/$f.o")
done
"$CC" -pthread -O2 -Wall -Werror -c "$here/plugins.c" -o "$build/plugins.o"
"$CC" -pthread -O2 -Wall -Werror -c "$(port geany)/staticdl.c" -o "$build/staticdl.o"
lib="$(find "$build/mousepad" -name 'libmousepad.a' | head -1)"
main="$(find "$build/mousepad" -name 'main.c.o' | head -1)"
[ -f "$lib" ] && [ -f "$main" ] || { echo "port: mousepad: no libmousepad.a or main.c.o" >&2; exit 1; }
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
t0=$(date +%s)
# (libmousepad whole: its GResource, the menus GtkApplication loads by itself, registers itself from a constructor,
# which nothing would otherwise pull out of the archive.)
# (Without Asyncify, -ossys-sjlj (../../../ossys-lgpl/ports/gtk3/link.sh), but on the functions at its waits
# (mousepad.freeze, recorded as its header says), so that a suspend freezes it there.)
GTK_SJLJ=1 OSSYS_CC_DEBUG=1 quietly "$build/link.log" gtk_link "$linked" "$main" "$build/logto.o" \
  "${plugin_objs[@]}" "$build/plugins.o" "$build/staticdl.o" -Wl,--whole-archive "$lib" -Wl,--no-whole-archive \
  $($pkgconfig --libs gspell-1 gtksourceview-4 gtk+-3.0 gmodule-2.0) -lm
quietly "$build/freeze.log" freeze "$build/mousepad.wasm"
echo "port: mousepad linked in $(( $(date +%s) - t0 )) s"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/share/glib-2.0/schemas" "$stage/lib/mousepad/plugins" "$stage/doc/libraries"
install -m 755 "$build/mousepad.wasm" "$stage/mousepad"
cp "$src/mousepad"/*.gschema.xml "$src/plugins/gspell-plugin"/*.gschema.xml "$build/"
"$native/bin/glib-compile-schemas" --strict --targetdir="$stage/share/glib-2.0/schemas" "$build"
: > "$stage/lib/mousepad/plugins/libmousepad-plugin-gspell.so"
install -m 644 COPYING "$stage/doc/COPYING"
# The licences of the libraries linked into the program, one file each, with a line for each in the note of the
# source (../geany/gtk-libraries.sh: the source directories' names give the versions linked).
linked="$(gtk_libraries "$stage/doc" gspell-1.14.0/LICENSES/LGPL-2.1-or-later.txt enchant-2.8.2/COPYING.LIB hunspell-1.7.2/COPYING.LESSER \
  hunspell-1.7.2/COPYING.MPL hunspell-1.7.2/COPYING gtksourceview-4.8.4/COPYING glib-2.88.4/COPYING gtk-3.24.52/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING \
  cairo-1.18.4/COPYING-LGPL-2.1 cairo-1.18.4/COPYING-MPL-1.1 atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING \
  harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING fontconfig-2.16.0/COPYING pcre2-10.47/LICENCE.md libepoxy-1.5.10/COPYING \
  freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE zlib-1.4/LICENSE libxml2-2.15.4/Copyright pixman-0.46.4/COPYING \
  libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING libXext-1.3.7/COPYING libXrender-0.9.13/COPYING \
  libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING libXcursor-1.2.3/COPYING)"
# This recipe and its files, the changes against the release as a patch (patch -p1 in its directory), and the note.
mkdir -p "$stage/doc/ossys"
install -m 644 -t "$stage/doc/ossys" "$here/build.sh" "$here/plugins.c" "$(port geany)/staticdl.c" \
  "$(port geany)/gtk-libraries.sh" $([ -f "$here/mousepad.freeze" ] && echo "$here/mousepad.freeze")
orig="$(mktemp)"
for f in meson.build mousepad/org.xfce.mousepad.gschema.xml plugins/gspell-plugin/org.xfce.mousepad.plugins.gspell.gschema.xml \
  plugins/gspell-plugin/gspell-plugin.c mousepad/mousepad-dialogs.c; do
  tar -xJOf "$ports/$(basename "$url")" "mousepad-0.7.0/$f" > "$orig"
  diff -u --label "a/$f" --label "b/$f" "$orig" "$f" || [ $? = 1 ]
done > "$stage/doc/ossys/changes.diff"
rm -f "$orig"
[ "$(grep -c '^+++ ' "$stage/doc/ossys/changes.diff")" = 5 ]
musl="$(cut -d' ' -f1 "$repo/.cache/sysroot-threads/.built-from")"
tar -xzOf "$repo/.cache/toolchains/musl-$musl.tar.gz" "musl-$musl/COPYRIGHT" > "$stage/doc/libraries/musl.COPYRIGHT"
# (Built with -ossys-sjlj: setjmp and longjmp on WebAssembly's exceptions, no Asyncify but on the functions its wait-path list names.)
asyncify="$(printf '\nsetjmp and longjmp are WebAssembly exceptions (-ossys-sjlj), and the program has no Asyncify%s.' \
  "$([ -f "$here/mousepad.freeze" ] && printf ' but on the functions at its waits, ossys/mousepad.freeze, so that a suspended session can freeze it there' || true)")"
cat > "$stage/doc/SOURCE" <<EOT
Mousepad 0.7.0, as built for OSSys: the program /apps/Programming/!Mousepad/mousepad, with its spell-checking
plugin compiled in, and its settings' schemas, compiled, in share/glib-2.0/schemas.

Mousepad is free software under the GNU General Public License, version 2 or (at your option) any later version
(COPYING, here; the sources say which version). OSSys's changes to it are under the same licence.

  The release:  $url
                SHA-256 $sha

OSSys changed five of the release's files; ossys/changes.diff holds every change (patch -p1 in the release's
directory applies it), and ossys/build.sh (OSSys's components/ossys-gtk-apps/ports/mousepad/build.sh, copied here) makes them, with
the reasons, and gives the configuration:
- meson.build: the desktop entries, AppStream data and translations are left out (they need the build machine's
  msgfmt).
- mousepad/org.xfce.mousepad.gschema.xml: the spell-checking plugin is on by default.
- plugins/gspell-plugin/org.xfce.mousepad.plugins.gspell.gschema.xml: the default language is the locale's (''),
  not en_US.
- plugins/gspell-plugin/gspell-plugin.c: a document's spell checker is made when the main loop is next idle, after
  the window is drawn, not at once.
- mousepad/mousepad-dialogs.c: the choice of encoding in Open and Save As lists them all at once.
Files of OSSys's own (GPL-2.0-or-later), compiled into the program: ossys/plugins.c (the table of the plugin's entry
points, as Mousepad cannot load a module in a static program) and ossys/staticdl.c (the program's dlopen and dlsym,
over that table; OSSys's components/ossys-gtk-apps/ports/geany/staticdl.c), and OSSys's log redirection
(ossys/libraries/gtk3/logto.c, BSD-3-Clause).

Compiled for WebAssembly by OSSys's ossys-cc and ossys-c++ (clang and wasm-ld of wasi-sdk 34.0, with threads, then
Binaryen passes over the linked program: adapters for calls through function pointers of the wrong type, as for
every GTK program (ossys/libraries/gtk3/link.sh), and a check for signals in its loops).$asyncify
It is statically linked with, each built by its recipe in OSSys's toolchains/ports:
$linked
  libc++ and libc++abi of LLVM $(sed -n 's/^version=//p' "$(port libcxx)/build.sh") (Apache-2.0 WITH LLVM-exception);
  musl $musl, the C library, with OSSys's port to wasm32, threaded (MIT: libraries/musl.COPYRIGHT);
  compiler-rt's builtins, from LLVM (Apache-2.0 WITH LLVM-exception).
EOT
mark_built mousepad
echo "port: mousepad 0.7.0 -> $stage: program $(( $(stat -c %s "$stage/mousepad") / 1024 )) KiB"
