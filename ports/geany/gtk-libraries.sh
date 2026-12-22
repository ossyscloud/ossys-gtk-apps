# The GTK stack as a GTK program here links it, for the note of the source that goes with the program (Geany,
# Mousepad, Gnumeric and AbiWord source this after lib.sh and ../gtk3/meson.sh, and copy it into their doc/ossys).
#
# gtk_libraries <doc> <source directory/licence file>...: installs each licence file into <doc>/libraries as
# <source directory>.<file>; copies, into <doc>/ossys/libraries/<recipe>, the files of each library's recipe that
# change it (its build.sh, and its patches and files of OSSys's own), and the GTK programs' shared build scripts
# (components/ossys-lgpl/ports/gtk3: meson.sh, link.sh, logto.c); and prints, for the SOURCE note, a line for each library: its
# name and version (from the name of the directory it was built from, under .cache/ports), its licence, and what
# OSSys changed in it.
declare -A gtk_licence=(
  [enchant]="GNU LGPL 2.1 or later" [hunspell]="MPL 1.1 OR GNU GPL 2 or later OR GNU LGPL 2.1 or later"
  [gspell]="GNU LGPL 2.1 or later" [gtksourceview]="GNU LGPL 2.1 or later" [glib]="GNU LGPL 2.1 or later"
  [gtk]="GNU LGPL 2 or later" [pango]="GNU LGPL 2 or later" [cairo]="GNU LGPL 2.1 OR MPL 1.1"
  [atk]="GNU LGPL 2 or later" [gdk-pixbuf]="GNU LGPL 2 or later" [harfbuzz]="the Old MIT licence"
  [fribidi]="GNU LGPL 2.1 or later" [fontconfig]="MIT-style" [pcre2]="BSD-3-Clause" [libepoxy]="MIT"
  [freetype]="the FreeType licence OR GNU GPL 2 or later, used here under the GPL" [libpng]="the libpng licence"
  [zlib]="Zlib" [libxml2]="MIT" [pixman]="MIT" [libX11]="MIT/X11" [libxcb]="MIT/X11" [libXau]="MIT/X11"
  [libXext]="MIT/X11" [libXrender]="MIT/X11" [libXfixes]="MIT/X11" [libXi]="MIT/X11" [libXrandr]="MIT/X11"
  [libXcursor]="MIT/X11" [wv]="GNU GPL 2 or later" [libgsf]="GNU LGPL 2.1 only" [libxslt]="MIT"
  [libjpeg]="the IJG licence, in its README; this software is based in part on the work of the Independent JPEG Group"
  [goffice]="GNU GPL 2 only OR GNU GPL 3 only"
)
# What OSSys changed, and the recipe (under toolchains/ports) whose files say how.
declare -A gtk_change=(
  [enchant]="enchant:its Hunspell provider is compiled into the library and registered by the broker, which a static program needs"
  [gspell]="gspell:gspell-icu.c is replaced by OSSys's names.c (a table of languages' names, LGPL-2.1-or-later, so no ICU), and British English is the language tried first when the locale names none"
  [gtk]="gtk3:two patches, static-print-backends.patch and print-backends.patch, which compile the print back ends for files and for lpr into the library (a static GTK loads no modules); the lpr back end hands lpr a PDF, which the browser prints"
  [glib]="glib:linked with OSSys's own libffi, ffi.c (LGPL-2.1-or-later), for GObject's calls through closures; gspawn-posix-spawn.patch makes g_spawn use posix_spawn with a working directory, descriptors to close or a child reaped automatically too, so that only a spawn with a child setup function forks"
  [gtksourceview]="gtksourceview:its meson.build builds a static library, without its tests"
  [pango]="pango:its meson.build makes one warning a warning, not an error"
  [goffice]="goffice:no-libxslt.patch, and its plugins compiled into the program"
)
gtk_libraries() {
  local doc="$1" l d name version files seen=" " recipe what f line; shift
  mkdir -p "$doc/libraries" "$doc/ossys/libraries/gtk3"
  for l in "$@"; do install -m 644 "$ports/$l" "$doc/libraries/${l%%/*}.$(basename "$l")"; done
  install -m 644 -t "$doc/ossys/libraries/gtk3" "$(port gtk3)"/{meson.sh,link.sh} "$(port common)/logto.c"
  for l in "$@"; do
    d="${l%%/*}"
    case "$seen" in *" $d "*) continue ;; esac
    seen="$seen$d "
    files="$(printf '%s\n' "$@" | sed -n "s|^$d/.*/\([^/]*\)$|libraries/$d.\1|p; s|^$d/\([^/]*\)$|libraries/$d.\1|p" | paste -sd, | sed 's/,/, /g')"
    case "$d" in
      jpegsrc.v*) name=libjpeg version="release ${d#jpegsrc.v}" ;;
      wv_*) name=wv version="${d#wv_}" version="${version%.orig}" ;;
      *) name="${d%-*}" version="${d##*-}" ;;
    esac
    [ -n "${gtk_licence[$name]:-}" ] || { echo "port: gtk-libraries.sh: no licence named for $name" >&2; return 1; }
    line="$name $version ($(printf '%s' "${gtk_licence[$name]}"): $files)"
    if [ -n "${gtk_change[$name]:-}" ]; then
      recipe="${gtk_change[$name]%%:*}" what="${gtk_change[$name]#*:}"
      mkdir -p "$doc/ossys/libraries/$recipe"
      for f in "$(port "$recipe")"/*; do
        case "$(basename "$f")" in build.sh|*.patch|*.c|*.h|plugins.sh|intltool.sh) install -m 644 "$f" "$doc/ossys/libraries/$recipe/" ;; esac
      done
      line="$line, with OSSys's changes (ossys/libraries/$recipe): $what"
    fi
    # (One line for each, folded to the note's width.)
    printf '%s;\n' "$line" | fold -s -w 112 | sed -e 's/ *$//' -e '1s/^/  /' -e '1!s/^/    /'
  done
}
