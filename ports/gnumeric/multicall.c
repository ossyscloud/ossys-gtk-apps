/* One program for Gnumeric and its command-line tools on OSSys (components/ossys-gtk-apps/ports/gnumeric/build.sh): a GTK program
 * is large (fpcast and Asyncify double it), and the tools link all of Gnumeric, so they are one binary, chosen by
 * the name it is run by. Part of OSSys (GPL-2.0-or-later); each tool's main is Gnumeric's own, renamed by the recipe.
 * /usr/bin/ssconvert, ssindex, ssgrep and ssdiff are links to the program; any other name is Gnumeric. (Its output
 * goes to the file OSSYS_LOG_TO names, if set: toolchains/ports/common/logto.c, linked in, as for every GTK program.) */
#include <string.h>

int ossys_gnumeric_main(int argc, char const **argv);
int ossys_ssconvert_main(int argc, char const **argv);
int ossys_ssindex_main(int argc, char const **argv);
int ossys_ssgrep_main(int argc, char const **argv);
int ossys_ssdiff_main(int argc, char const **argv);

int main(int argc, char **argv) {
  const char *name = argc > 0 && argv[0] ? argv[0] : "gnumeric";
  const char *slash = strrchr(name, '/');
  if (slash) name = slash + 1;
  char const **args = (char const **)argv;
  if (strcmp(name, "ssconvert") == 0) return ossys_ssconvert_main(argc, args);
  if (strcmp(name, "ssindex") == 0) return ossys_ssindex_main(argc, args);
  if (strcmp(name, "ssgrep") == 0) return ossys_ssgrep_main(argc, args);
  if (strcmp(name, "ssdiff") == 0) return ossys_ssdiff_main(argc, args);
  return ossys_gnumeric_main(argc, args);
}
