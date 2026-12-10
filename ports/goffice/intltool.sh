# Stand-ins for intltool and GNU gettext's tools on the build machine, for GOffice's and Gnumeric's configure
# scripts and makefiles (the build environment has neither, nor Perl's XML::Parser, which the real intltool needs).
# Source it after lib.sh; it puts them first on PATH. Nothing is translated (both are built --disable-nls), so
# merging is only what intltool-merge does with no translations: a name marked for translation with a leading
# underscore (an XML attribute `_name=`, an element `<_description>`, a key `_Name=`) loses the underscore.
intltool_dir="$ports/intltool-standin"
rm -rf "$intltool_dir" && mkdir -p "$intltool_dir"
cat > "$intltool_dir/intltool-merge" <<'EOT'
#!/usr/bin/env python3
# Written by components/ossys-gtk-apps/ports/goffice/intltool.sh: intltool-merge with no translations.
import re, sys
args = [a for a in sys.argv[1:]]
mode, files, i = "x", [], 0
while i < len(args):
    a = args[i]
    if a in ("-x", "--xml-style"): mode = "x"
    elif a in ("-d", "--desktop-style", "-k", "--keys-style"): mode = "d"
    elif a in ("-c", "--cache"): i += 1
    elif a.startswith("-"): pass
    else: files.append(a)
    i += 1
_, src, dst = files[-3:]
text = open(src, encoding="utf-8").read()
if mode == "x":
    text = re.sub(r"(\s)_([A-Za-z][\w:-]*\s*=)", r"\1\2", text)
    text = re.sub(r"<(/?)_([A-Za-z])", r"<\1\2", text)
else:
    text = re.sub(r"(?m)^_([A-Za-z])", r"\1", text)
open(dst, "w", encoding="utf-8").write(text)
EOT
printf '#!/bin/sh\necho "intltool-update (intltool) 0.51.0"\n' > "$intltool_dir/intltool-update"
printf '#!/bin/sh\nexit 0\n' > "$intltool_dir/intltool-extract"
for t in xgettext msgmerge msgfmt; do
  printf '#!/bin/sh\n# Written by components/ossys-gtk-apps/ports/goffice/intltool.sh: nothing is translated.\n[ "$1" = --version ] && echo "%s (GNU gettext-tools) 0.21"\nexit 0\n' "$t" > "$intltool_dir/$t"
done
# (configure asks the Perl it is given whether XML::Parser is there, which only the real intltool uses.)
mkdir -p "$intltool_dir/perl5/XML"
echo 'package XML::Parser; 1;' > "$intltool_dir/perl5/XML/Parser.pm"
printf '#!/bin/sh\nexec /usr/bin/perl -I"%s/perl5" "$@"\n' "$intltool_dir" > "$intltool_dir/perl"
chmod +x "$intltool_dir"/intltool-* "$intltool_dir"/msg* "$intltool_dir"/xgettext "$intltool_dir/perl"
export PATH="$intltool_dir:$PATH" INTLTOOL_PERL="$intltool_dir/perl"
