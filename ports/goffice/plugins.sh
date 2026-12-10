# Plugins compiled into the program, for GOffice's and Gnumeric's recipes (components/ossys-lgpl/ports/gtk3/NOTES.md, "Static,
# plugins compiled in"; Geany's recipe does the same). Source it after lib.sh.
#
# A plugin of either is a GModule its plugin.xml names by a directory and a file ("module_file": fn-math's is
# "plugin", as are eighteen others'). Each is compiled once, the global symbols its objects define are listed
# (../geany/plugins.ts names), and it is compiled again with a header renaming each to ossys_<key>_<name>, where
# <key> is "<directory>/<module_file>" with every other character than a letter, digit or _ made _. The recipe
# that links the program then writes the table (../geany/plugins.ts table, one "<directory>/<module_file>:<objects>"
# per plugin) that gnumeric/staticdl.c serves dlopen and dlsym from; the installed plugin directory holds an
# empty <module_file>.so, which GModule opens by that name.
#
# compile_plugin <plugin dir name> <module_file> <build dir> <objects out dir> [make arguments...]
compile_plugin() {
  local name="$1" module="$2" dir="$3" outdir="$4"; shift 4
  local key="$name/$module"
  local id="${key//[^A-Za-z0-9_]/_}" rename="$outdir.rename.h" cppflags
  cppflags="$(sed -n 's/^CPPFLAGS = //p' "$dir/Makefile")"
  (cd "$dir" && make clean >/dev/null 2>&1) || true
  : > "$rename"
  (cd "$dir" && quietly "$outdir.1.log" make -j4 "$@")
  mapfile -t objs < <(find "$dir" -name '*.o' ! -path '*/.libs/*' -newer "$rename" | sort)
  [ ${#objs[@]} -gt 0 ] || { echo "port: plugin $key built no objects" >&2; exit 1; }
  node "$(port geany)/plugins.ts" names "${objs[@]}" | sed "s/.*/#define & ossys_${id}_&/" > "$rename"
  (cd "$dir" && make clean >/dev/null 2>&1) || true
  (cd "$dir" && quietly "$outdir.2.log" make -j4 "$@" CPPFLAGS="$cppflags -include $rename")
  rm -rf "$outdir" && mkdir -p "$outdir"
  local o
  for o in "${objs[@]}"; do cp "$o" "$outdir/$(echo "${o#$dir/}" | tr / _)"; done
}

# module_file <plugin.xml>: the module file a plugin's description names (empty if it has none: a plugin of
# Python or Perl, or of nothing but data).
module_file() {
  sed -n 's/.*name="module_file" value="\([^"]*\)".*/\1/p' "$1" | head -1
}
