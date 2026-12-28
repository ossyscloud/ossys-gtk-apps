#!/usr/bin/env bash
# AbiWord 3.0.8, the word processor (GTK 3), as the application /apps/Office/!AbiWord: the program and its data
# are staged under .cache/ports/out/apps/Office/!AbiWord, which `pnpm image` packs beside
# components/ossys-gtk-apps/apps/Office/!AbiWord (its !Boot, !Run and sprite).
#
# AbiWord is GPL-2.0-or-later: a separate program built here from its own sources and shipped with its licence and a
# note of the source (doc/, with this recipe, its files and the changes below as a patch); nothing of it is linked
# into or copied into OSSys's code. It is C++ (ossys-c++ -pthread -fexceptions)
# and links the GTK stack (LGPL; components/ossys-lgpl/ports/gtk3) statically, with fpcast as every GTK program
# (../gtk3/link.sh), and logto.c (OSSys's own, ../gtk3: OSSYS_LOG_TO, so that !Run can be of the plain
# form). Since 24 Dec 2026 without Asyncify: -ossys-sjlj, as Geany (../geany), its setjmp (libpng's and libjpeg's errors)
# on WebAssembly's exceptions, with the cairo and gdk-pixbuf flavours for it, and Asyncify only on the functions at its
# waits (abiword.freeze, recorded as its header says), so that a suspend freezes it there. Patched only as said below (a cast of NULL, Enchant 2, the language, backups), and a header given to every C++ file (char-traits.h: libc++
# has no std::char_traits<unsigned int>). Its release is a snapshot of its repository (abisource.com, where the made
# tarballs were, is gone), so its configure script is made here by autoreconf (../autotools).
#
# What it needs, and where it comes from: libgsf (../libgsf), wv (../wv: Word 97-2003), libxslt (../libxslt:
# equations), fribidi, GLib, GTK, cairo, Pango, libpng, zlib and libxml2 (the GTK stack), Boost's headers
# (../boost), libjpeg (IJG release 10, ../libjpeg's tarball, built here with threads into AbiWord's own build
# directory: the libjpeg recipe's flavour is unthreaded and nxcomp's), and librsvg, which is Rust and not ported:
# a stand-in (rsvg-stub/, OSSys's own) that loads no SVG, so an SVG picture in a document is not shown.
#
# Plugins: AbiWord's plugins are modules, which a static program cannot load (components/ossys-lgpl/ports/gtk3/NOTES.md,
# "Static, plugins compiled in"); the two kept are compiled into the program by its own --enable-builtin-plugins:
# opendocument (.odt, read and write) and openxml (.docx, read and write). Its own formats are not plugins: .abw,
# .rtf, .doc (wv), HTML, plain text. Left out: every other plugin (most read or write some other format; several
# need libraries not ported: goffice, redland, libgda, libwmf, libwpd, gnome-vfs, telepathy), clip art,
# introspection and translations. Printing is GTK's: its dialog offers the browser (the lpr backend: lpr hands the
# page a PDF, which the browser prints) and Print to File (../gtk3/build.sh).
#
# Spelling: its checker over Enchant 2 (../enchant, with Hunspell built in; the image's dictionaries in
# /usr/share/hunspell), so misspelt words are underlined as they are typed and Tools > Spelling works. AbiWord 3.0.8
# was written to Enchant 1: four names are changed for Enchant 2's (its package, enchant-2; the personal list's add,
# enchant_dict_add; a word ignored, enchant_dict_is_added; the suggestions freed, enchant_dict_free_string_list),
# as distributions do. Its language with LANG unset is British English rather than American (the one place it
# chooses, ap_UnixPrefs.cpp); a document's own language, where it has one, still wins.
#
# Backups (23 Dec 2026): AbiWord's autosave writes a copy of a document with changes not saved every two minutes
# (system.profile, staged below: AutoSaveFile on, AutoSaveFilePeriod 2), and removes it when the document's window
# closes. Its release puts the copy beside the document (<file>.bak~, "Untitled1.bak~" in the working directory);
# here makeBackupName (xap_Frame.cpp) puts it in /home/!Boot/Recovery, as Edit's recovery copies are, and only while
# /home is kept (statfs's f_type is CloudFS's or HostFS's: a Dropbox or a folder of the computer) and, since 24 Dec 2026
# (the owner's decision), only for a document under /home on /home's own filing system, else none is written (an
# untitled document has none since 24 Dec 2026: its copy would be the only plain text of it in the storage, and
# AbiWord cannot reach the sealing Edit's untitled copies have, so it keeps none, the owner's to decide otherwise): "abiword-<this AbiWord's mark>-<its window>-<the document's name>.abw", so that untitled documents and two of
# one name never meet, nor those of an AbiWord of another session. The copy is also removed when the document is
# saved (fileSave, at once; any other save at the next tick, which finds the document clean: XAP_Frame::dropBackup).
# AbiWord offers nothing at its next start: the Filer says once that backups are there, and shows the directory.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
source "$(port autotools)/build.sh"
source "$(port geany)/gtk-libraries.sh"
"$(port enchant)/build.sh"
"$(port cairo-sjlj)/build.sh"
"$(port gdk-pixbuf-sjlj)/build.sh"
here="$(port abiword)"
app="/apps/Office/!AbiWord"
stage="$out$app"
plugins="opendocument openxml"
linked="$ports/abiword-linked"
# (The program as linked, names kept, is given its wait-path list on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$linked" "$here/abiword.freeze" "$1"; }
m_up_to_date abiword gtk3 libgsf wv libxslt boost enchant cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" "$gtk3/link.sh" "$here/rsvg-stub/rsvg-stub.c" "$here/char-traits.h" \
  "$here/rsvg-stub/librsvg/rsvg.h" "$(port common)/logto.c" "$(port autotools)/build.sh" \
  "$(port geany)/gtk-libraries.sh" && [ -f "$stage/abiword" ] && [ -f "$linked" ] \
  && { freeze "$stage/abiword"; [ -f "$here/abiword.freeze" ] && install -m 644 "$here/abiword.freeze" "$stage/doc/ossys/"; exit 0; }

build="$ports/abiword-build"
rm -rf "$build" && mkdir -p "$build/lib" "$build/include" "$build/pc"

# ---- libjpeg with threads, for this program alone.
jsrc="$(fetch https://www.ijg.org/files/jpegsrc.v10.tar.gz 8b9eaa13242690ebd03e1728ab1edf97a81a78ed6e83624d493655f31ac95ab5)"
(cd "$jsrc" && quietly configure.log ./configure "${host_args[@]}" --enable-static --disable-shared CFLAGS="-O2 -pthread" \
  && quietly build.log make -j4 libjpeg.la)
install -m 644 "$jsrc/.libs/libjpeg.a" "$build/lib/libjpeg.a"
install -m 644 -t "$build/include" "$jsrc"/{jpeglib.h,jconfig.h,jmorecfg.h,jerror.h}
# (Release 10 makes `boolean` an enum, which AbiWord's C++ returns ints as; an int, of the same size, as older
# releases had it.)
printf '#ifndef HAVE_BOOLEAN\n#define HAVE_BOOLEAN\ntypedef int boolean;\n#endif\n' >> "$build/include/jconfig.h"
# (These headers must be found before dev-threads', which has had a libjpeg of its own, with the enum, since 27 Dec 2026:
# pkg-config's -I options come before CPPFLAGS on a compile line, so the C++ compiler is named with this directory.)

# ---- The librsvg stand-in, with a .pc for configure to find.
mkdir -p "$build/include/librsvg-2.0"
cp -a "$here/rsvg-stub/librsvg" "$build/include/librsvg-2.0/"
"$CC" -pthread -O2 -Wall -Werror $($pkgconfig --cflags gio-2.0 gdk-pixbuf-2.0 cairo) -I"$build/include/librsvg-2.0" \
  -c "$here/rsvg-stub/rsvg-stub.c" -o "$build/rsvg-stub.o"
"$AR" rcs "$build/lib/librsvg-2.a" "$build/rsvg-stub.o"
cat > "$build/pc/librsvg-2.0.pc" <<EOT
Name: librsvg (OSSys stand-in)
Description: loads no SVG (components/ossys-gtk-apps/ports/abiword/rsvg-stub)
Version: 2.40.0
Requires: gio-2.0 gdk-pixbuf-2.0 cairo
Libs: -L$build/lib -lrsvg-2
Cflags: -I$build/include/librsvg-2.0
EOT
# (pkg-config confined as the GTK stack's is, with the stand-in's .pc beside.)
pc="$build/pkg-config"
cat > "$pc" <<EOT
#!/bin/sh
unset PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR
PKG_CONFIG_LIBDIR='$build/pc:$dev/lib/pkgconfig:$dev/share/pkgconfig:$pcdir' exec /usr/bin/pkg-config --static "\$@"
EOT
chmod +x "$pc"

# ---- AbiWord.
# (Debian's copy of the release-3.0.8 tag, which differs from GitLab's archive of it by a .gitignore and a Windows
# library; GitLab's archives are made on demand, and their bytes are not promised to stay the same.)
url=https://snapshot.debian.org/archive/debian/20260218T142537Z/pool/main/a/abiword/abiword_3.0.8+ds.orig.tar.xz sha=a600ed11c8e5f1ae0c0f09993664429c7da0f7b02a4484bc23fb8dea1eaa059e
src="$(fetch "$url" "$sha")"
cd "$src"
# (One cast of NULL to char, which musl's NULL, nullptr in C++, does not allow.)
sed -i 's/(char) NULL;/(char) 0;/' src/af/xap/xp/xap_Dialog.cpp
# (Enchant 2's names; the language with none in the environment.)
python3 -I - <<'PY'
import sys
def edit(path, old, new, count=1):
    s = open(path).read()
    if s.count(old) != count:
        sys.exit(f"abiword: {path}: expected {count} of {old!r}, found {s.count(old)}")
    open(path, "w").write(s.replace(old, new))
edit("configure.ac", "enchant_req='enchant >= 1.2.0'", "enchant_req='enchant-2 >= 2.2'")
c = "src/af/xap/xp/enchant_checker.cpp"
edit(c, "enchant_dict_add_to_personal (", "enchant_dict_add (")
edit(c, "enchant_dict_is_in_session (", "enchant_dict_is_added (")
edit(c, "enchant_dict_free_suggestions (", "enchant_dict_free_string_list (")
edit("src/wp/ap/gtk/ap_UnixPrefs.cpp", 'else lc_ctype = g_strdup("en_US");', 'else lc_ctype = g_strdup("en_GB");')
# (Backups in /home/!Boot/Recovery while /home is kept, none otherwise, and removed when the document is saved.)
f = "src/af/xap/xp/xap_Frame.cpp"
edit(f, '#include "xap_Frame.h"\n', """#include "xap_Frame.h"
#include <stdlib.h>
#include <sys/stat.h>
#include <sys/statfs.h>
#include <time.h>
#include <unistd.h>
""")
edit(f, "  backupName = oldName + ext;\n", """  // OSSys: in /home/!Boot/Recovery, and only while /home is kept (CloudFS's or HostFS's f_type); none otherwise.
  (void)ext;
  struct statfs fs;
  if (statfs("/home", &fs) != 0 || (fs.f_type != 0x434c4653 && fs.f_type != 0x48534653))
    return UT_String();
  // (Only for a document under /home, on /home's own filing system: none for one from a host folder, a memory folder or
  // /tmp, whose text would otherwise go where the user did not put it; nor for an untitled one, which would be its only
  // plain text in the storage: Edit seals its untitled copies, which AbiWord cannot.)
  if (!m_pDoc->getFilename() || !*m_pDoc->getFilename()) return UT_String();
  {
    const char *named = m_pDoc->getFilename();
    char *path = UT_go_path_is_uri(named) ? g_filename_from_uri(named, NULL, NULL) : g_strdup(named);
    char *real = path ? realpath(path, NULL) : NULL;
    if (path && !real) { char *dir = g_path_get_dirname(path); real = realpath(dir, NULL); g_free(dir); }
    struct stat home, at;
    bool ours = real && (!strncmp(real, "/home/", 6) || !strcmp(real, "/home")) && stat("/home", &home) == 0 && stat(real, &at) == 0 && at.st_dev == home.st_dev;
    free(real);
    g_free(path);
    if (!ours) return UT_String();
  }
  g_mkdir_with_parents("/home/!Boot/Recovery", 0700);
  static unsigned long mark = (unsigned long)time(NULL) ^ ((unsigned long)getpid() << 20);
  const char *slash = strrchr(oldName.c_str(), '/');
  char *leaf = g_uri_unescape_string(slash ? slash + 1 : oldName.c_str(), NULL);
  // (A name unescaped to one holding '/', from a crafted URI, would name no file in Recovery.)
  for (char *c = leaf; c && *c; c++) if (*c == '/') *c = '_';
  UT_String_sprintf(backupName, "/home/!Boot/Recovery/abiword-%lx-%lx-%s.abw", mark, (unsigned long)(uintptr_t)this, leaf ? leaf : "document");
  g_free(leaf);
""")
edit(f, "\tUT_String backupName = makeBackupName ( szExt );\n", """\tUT_String backupName = makeBackupName ( szExt );
\tif (backupName.empty())
\t{
\t\t// (OSSys: /home is not kept, or the document is not under it, so no backup is; one made before, under another name, goes.)
\t\tdropBackup();
\t\tm_bBackupInProgress = false;
\t\treturn UT_OK;
\t}
""")
edit(f, '\t\t UT_DEBUGMSG(("Doc is not dirty\\n"));\n', '\t\t UT_DEBUGMSG(("Doc is not dirty\\n"));\n\t\t me->dropBackup();\n')
edit("src/af/xap/xp/xap_Frame.h", "\tUT_String       makeBackupName (const char * szExt = 0);\n", """\tUT_String       makeBackupName (const char * szExt = 0);
\t// OSSys: the backup, if there is one, removed (the document has been saved).
\tvoid            dropBackup (void) { if (!m_stAutoSaveNamePrevious.empty()) { _removeAutoSaveFile(); m_stAutoSaveNamePrevious = ""; } }
""")
edit("src/wp/ap/xp/ap_EditMethods.cpp", """\tif (errSaved == UT_EXTENSIONERROR)
\t\treturn EX(fileSaveAs);

\tif (errSaved)
\t{
\t\t// throw up a dialog
\t\ts_TellSaveFailed(pFrame, pFrame->getFilename(), errSaved);
\t\treturn false;
\t}
""", """\tif (errSaved == UT_EXTENSIONERROR)
\t\treturn EX(fileSaveAs);

\tif (errSaved)
\t{
\t\t// throw up a dialog
\t\ts_TellSaveFailed(pFrame, pFrame->getFilename(), errSaved);
\t\treturn false;
\t}
\t// (OSSys: saved, so its backup goes.)
\tpFrame->dropBackup();
""")
PY
(quietly "$build/autogen.log" ./autogen-common.sh && quietly "$build/autoreconf.log" autoreconf -fi)
export PKG_CONFIG="$pc"
# (glib-compile-resources for its dialogs' .ui files: the build machine's, gtk3/native.sh.)
export PATH="$native/bin:$PATH"
# (Its copy of GOffice's widgets, C from 2014, assigns pointers of the wrong type: warnings, not errors, as then.)
cw="-Wno-error=incompatible-pointer-types -Wno-error=incompatible-function-pointer-types -Wno-error=int-conversion"
flags=(CFLAGS="-O2 -pthread -ossys-sjlj $cw" CXXFLAGS="-O2 -pthread -ossys-sjlj -fexceptions -Wno-deprecated-declarations -Wno-reserved-user-defined-literal -include $here/char-traits.h"
  CPPFLAGS="-I$build/include -I$dev/include -DBOOST_BIND_GLOBAL_PLACEHOLDERS" LDFLAGS="-pthread -L$build/lib -L$dev/lib")
quietly "$build/configure.log" ./configure "${host_args[@]}" --prefix="$app" --enable-static --disable-shared \
  --disable-default-plugins --enable-plugins="$plugins" --enable-builtin-plugins="$plugins" \
  --enable-spell --disable-clipart --disable-introspection --without-gnomevfs --without-goffice --without-redland \
  --without-evolution-data-server --without-libical --without-champlain --with-boost="$dev" \
  CXX="$repo/toolchains/musl/ossys-c++ -I$build/include" "${flags[@]}"
grep -q '^#define ENABLE_SPELL 1' config.h || { echo "port: abiword: configured without spell checking" >&2; exit 1; }
# (Without the program: its makefile's link, -ossys-sjlj from CXXFLAGS but none of the rest, would be refused; it is
# linked below.)
quietly "$build/build.log" nice make -j4 bin_PROGRAMS=
quietly "$build/main.log" make -C src ../src/wp/main/gtk/abiword-UnixMain.o
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
quietly "$build/install.log" make install DESTDIR="$build/destdir" bin_PROGRAMS=
# (The program again, linked as a GTK program is (../gtk3/link.sh): fpcast with 17 parameters, by ossys-c++ -pthread,
# through libtool, which knows what libabiword's archive needs. Its makefile's own link would not be fpcast's. Since 24 Dec
# 2026 as GTK_SJLJ links: -ossys-sjlj (OSSYS_CC_SJLJ, which libtool passes on), the sjlj flavours first, gnuplot's
# nofork.o, names kept for the wait-path list, given after the link. FreeType's sjlj flavour is named as a file before
# the libraries: the GTK stack's .la files name the other by its whole path, which no -L can come before.)
mkdir -p "$ports/gtk-sjlj" && "$CC" -pthread -O2 -c "$(port gnuplot)/nofork.c" -o "$ports/gtk-sjlj/nofork.o"
t0=$(date +%s)
(cd src && rm -f abiword && OSSYS_CC_SJLJ=1 OSSYS_CC_DEBUG=1 OSSYS_CC_FPCAST="${GTK_FUNC_PARAMS:-17}" quietly "$build/link.log" nice /bin/bash ../libtool \
  --tag=CXX --mode=link "$repo/toolchains/musl/ossys-c++" -O2 -pthread -fexceptions -L"$ports/gdk-pixbuf-sjlj/lib" -L"$ports/cairo-sjlj/lib" \
  -L"$ports/dev-threads-sjlj/lib" -L"$build/lib" -L"$dev/lib" \
  -o abiword wp/main/gtk/abiword-UnixMain.o "$build/logto.o" "$ports/gtk-sjlj/nofork.o" "$ports/dev-threads-sjlj/lib/libfreetype.a" \
  libabiword-3.0.la -ljpeg)
echo "port: abiword linked in $(( $(date +%s) - t0 )) s"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/doc/libraries"
install -m 755 src/abiword "$linked"
quietly "$build/freeze.log" freeze "$stage/abiword"
cp -a "$build/destdir$app/share" "$stage/"
rm -rf "$stage/share/man" "$stage/share/locale" "$stage/share/applications" "$stage/share/metainfo" "$stage/share/appdata"
# (No translations: its English is built in. Nor the large icons.)
rm -rf "$stage/share/abiword-3.0/strings" "$stage/share/abiword-3.0"/system.profile-* "$stage/share/icons/hicolor/256x256" \
  "$stage/share/icons/hicolor/512x512"
# (Autosave on, every two minutes: the backups go to /home/!Boot/Recovery while /home is kept; see the top.)
cat > "$stage/share/abiword-3.0/system.profile" <<'EOT'
<!-- AbiWord's system defaults, as OSSys gives them: autosave on, every two minutes, its backups kept in
     /home/!Boot/Recovery while /home is kept (none otherwise), removed when the document is saved or closed. -->

<SystemDefaults
	AutoSaveFile="1"
	AutoSaveFilePeriod="2"
/>
EOT
install -m 644 COPYING "$stage/doc/COPYING"
# The licences of the libraries linked into the program, one file each, with a line for each in the note of the
# source (../geany/gtk-libraries.sh: the source directories' names give the versions linked).
linked="$(gtk_libraries "$stage/doc" enchant-2.8.2/COPYING.LIB hunspell-1.7.2/COPYING.LESSER hunspell-1.7.2/COPYING.MPL hunspell-1.7.2/COPYING \
  wv_1.2.9.orig/COPYING libgsf-1.14.61/COPYING libxslt-1.1.45/Copyright jpegsrc.v10/README glib-2.88.4/COPYING \
  gtk-3.24.52/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING cairo-1.18.4/COPYING-LGPL-2.1 cairo-1.18.4/COPYING-MPL-1.1 \
  atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING fontconfig-2.16.0/COPYING \
  pcre2-10.47/LICENCE.md libepoxy-1.5.10/COPYING freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE zlib-1.4/LICENSE \
  libxml2-2.15.4/Copyright pixman-0.46.4/COPYING libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING \
  libXext-1.3.7/COPYING libXrender-0.9.13/COPYING libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING \
  libXcursor-1.2.3/COPYING)"
boost_version="$(sed -n 's/^#define BOOST_LIB_VERSION "\(.*\)"/\1/p' "$dev/include/boost/version.hpp" | tr _ .)"
# This recipe and its own files, the changes against the release as a patch (patch -p1 in its directory), and the
# note.
mkdir -p "$stage/doc/ossys/rsvg-stub/librsvg"
install -m 644 -t "$stage/doc/ossys" "$here/build.sh" "$here/char-traits.h" "$(port geany)/gtk-libraries.sh" \
  $([ -f "$here/abiword.freeze" ] && echo "$here/abiword.freeze")
install -m 644 "$here/rsvg-stub/rsvg-stub.c" "$stage/doc/ossys/rsvg-stub/"
install -m 644 -t "$stage/doc/ossys/rsvg-stub/librsvg" "$here"/rsvg-stub/librsvg/*.h
orig="$(mktemp)"
for f in configure.ac src/af/xap/xp/xap_Dialog.cpp src/af/xap/xp/enchant_checker.cpp src/wp/ap/gtk/ap_UnixPrefs.cpp \
  src/af/xap/xp/xap_Frame.cpp src/af/xap/xp/xap_Frame.h src/wp/ap/xp/ap_EditMethods.cpp; do
  tar -xJOf "$ports/$(basename "$url")" "AbiWord-release-3.0.8/$f" > "$orig"
  diff -u --label "a/$f" --label "b/$f" "$orig" "$f" || [ $? = 1 ]
done > "$stage/doc/ossys/changes.diff"
rm -f "$orig"
[ "$(grep -c '^+++ ' "$stage/doc/ossys/changes.diff")" = 7 ]
musl="$(cut -d' ' -f1 "$repo/.cache/sysroot-threads/.built-from")"
tar -xzOf "$repo/.cache/toolchains/musl-$musl.tar.gz" "musl-$musl/COPYRIGHT" > "$stage/doc/libraries/musl.COPYRIGHT"
# (Built with -ossys-sjlj: setjmp and longjmp on WebAssembly's exceptions, no Asyncify but on the functions its wait-path list names.)
asyncify="$(printf '\nsetjmp and longjmp are WebAssembly exceptions (-ossys-sjlj), and the program has no Asyncify%s.' \
  "$([ -f "$here/abiword.freeze" ] && printf ' but on the functions at its waits, ossys/abiword.freeze, so that a suspended session can freeze it there' || true)")"
cat > "$stage/doc/SOURCE" <<EOT
AbiWord 3.0.8, as built for OSSys: the program /apps/Office/!AbiWord/abiword, with its OpenDocument and Office Open
XML plugins compiled in, and its data (share/).

AbiWord is free software under the GNU General Public License, version 2 or (at your option) any later version
(COPYING, here; the sources say which version). OSSys's changes to it are under the same licence.

  The release:  $url
                SHA-256 $sha
                (Debian's copy of the release-3.0.8 tag of AbiWord's repository: AbiWord's own site, where its
                tarballs were, is gone)

OSSys changed seven of the release's files; ossys/changes.diff holds every change (patch -p1 in the release's
directory applies it), and ossys/build.sh (OSSys's components/ossys-gtk-apps/ports/abiword/build.sh, copied here) makes them, with
the reasons, and gives the configuration:
- configure.ac and src/af/xap/xp/enchant_checker.cpp: Enchant 2's names for its package (enchant-2) and three of
  its functions (enchant_dict_add, enchant_dict_is_added, enchant_dict_free_string_list), as distributions do.
- src/af/xap/xp/xap_Dialog.cpp: a cast of NULL to char becomes a cast of 0 (NULL is nullptr in C++ here).
- src/wp/ap/gtk/ap_UnixPrefs.cpp: with no language in the locale, British English (en_GB), not en_US.
- src/af/xap/xp/xap_Frame.cpp and .h, src/wp/ap/xp/ap_EditMethods.cpp: autosave's backups are kept in
  /home/!Boot/Recovery, named so that none meet (a '/' in a name becomes '_'), and only while /home is kept and for a
  document under /home (none for an untitled one); a backup is removed when its document is saved (XAP_Frame::dropBackup). share/abiword-3.0/system.profile turns autosave on, every two minutes.
Its configure script is made by the release's autogen-common.sh and autoreconf (Autoconf, Automake and Libtool, by
OSSys's components/ossys-gnu/ports/autotools/build.sh, on the build machine). Files of OSSys's own (GPL-2.0-or-later), compiled
with it: ossys/char-traits.h (std::char_traits<unsigned int>, which libc++ has not got, given to every C++ file),
ossys/rsvg-stub (a stand-in for librsvg, which is not ported: it loads no SVG, so an SVG picture in a document is
not shown), and OSSys's log redirection (ossys/libraries/gtk3/logto.c, BSD-3-Clause). libjpeg is built by the recipe for this
program alone, with threads, from the IJG's release 10 (https://www.ijg.org/files/jpegsrc.v10.tar.gz), its
generated jconfig.h given an int boolean, as AbiWord's C++ expects. Left out: every plugin but OpenDocument and
Office Open XML, clip art, introspection and translations.

Compiled for WebAssembly by OSSys's ossys-cc and ossys-c++ (clang and wasm-ld of wasi-sdk 34.0, with threads and C++
exceptions, then Binaryen passes over the linked program: adapters for calls through function pointers of the wrong
type, as for every GTK program (ossys/libraries/gtk3/link.sh), and a check for signals in its loops).$asyncify
It is statically linked with, each built by its recipe in OSSys's toolchains/ports:
$linked
  Boost $boost_version, its headers only (the Boost Software Licence 1.0);
  libc++, libc++abi and libunwind of LLVM $(sed -n 's/^version=//p' "$(port libcxx)/build.sh") (Apache-2.0 WITH LLVM-exception);
  musl $musl, the C library, with OSSys's port to wasm32, threaded (MIT: libraries/musl.COPYRIGHT);
  compiler-rt's builtins, from LLVM (Apache-2.0 WITH LLVM-exception).
EOT
mark_built abiword
echo "port: abiword 3.0.8 -> $stage: program $(( $(stat -c %s "$stage/abiword") / 1024 )) KiB, data $(du -sk "$stage/share" | cut -f1) KiB"
