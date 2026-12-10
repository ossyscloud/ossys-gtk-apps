#!/usr/bin/env bash
# GOffice 0.10.62, the charting and document library under Gnumeric, as a static library with GTK 3, and its
# plugins (the plot types and regressions) compiled for linking into the program (plugins.sh). Licence:
# GPL-2.0 or GPL-3.0 (COPYING; "LGPL" in its description, but its files say GPL-2 or 3). Threads only, as the GTK
# stack is (components/ossys-lgpl/ports/gtk3/NOTES.md).
#
# It is built for Gnumeric alone: configured with Gnumeric's application directory as its prefix, since it finds
# its plugins and data by paths compiled in (go_sys_lib_dir, go_sys_data_dir). The library, its headers and a
# .pc (pointing at .cache/ports/dev-threads) go to dev-threads; the plugins' directories and objects and its data
# stay in .cache/ports/goffice-root, from which the Gnumeric recipe stages what it ships. Nothing in the image.
#
# Left out: libxslt (only the MathML-to-iTeX conversion of the lasem plugin uses it: no-libxslt.patch makes that
# fail, with a stand-in libxslt.pc), lasem (equations), librsvg (SVG pictures), libspectre (EPS), decimal64,
# introspection and translations. Its configuration is a key file (~/.config/goffice), not GSettings.
# intltool and gettext are not on the build machine: intltool.sh stands in for them.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
here="$(port goffice)"
source "$here/plugins.sh"
app="/apps/Office/!Gnumeric"
root="$ports/goffice-root"
m_up_to_date goffice gtk3 libgsf "$here/no-libxslt.patch" "$here/intltool.sh" "$here/plugins.sh" \
  "$(port geany)/plugins.ts" && [ -f "$dev/lib/libgoffice-0.10.a" ] && [ -d "$root/plugins" ] && exit 0
source "$here/intltool.sh"
export PATH="$native/bin:$PATH"

build="$ports/goffice-build"
rm -rf "$build" "$root" && mkdir -p "$build/pc" "$root/plugins"
cat > "$build/pc/libxslt.pc" <<EOT
Name: libxslt
Description: stand-in: GOffice built without libxslt (components/ossys-gtk-apps/ports/goffice)
Version: 1.1.43
Cflags: -DGOFFICE_WITHOUT_LIBXSLT
Libs:
EOT
cat > "$build/pkg-config" <<EOT
#!/bin/sh
unset PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR
PKG_CONFIG_LIBDIR='$dev/lib/pkgconfig:$dev/share/pkgconfig:$pcdir:$build/pc' exec /usr/bin/pkg-config --static "\$@"
EOT
chmod +x "$build/pkg-config"
export PKG_CONFIG="$build/pkg-config"

src="$(fetch https://download.gnome.org/sources/goffice/0.10/goffice-0.10.62.tar.xz 500eaff50628faa75adb3cd560236a4db498d9e7c52c036b78fa9a57f21805b3)"
m_patch "$src" "$here/no-libxslt.patch"
cd "$src"
quietly "$build/configure.log" ./configure "${host_args[@]}" --prefix="$app" --enable-static --disable-shared \
  --disable-nls --disable-introspection --disable-gtk-doc --without-librsvg --without-lasem --without-decimal64 \
  --with-config-backend=keyfile CFLAGS="-O2 -pthread" LDFLAGS="-pthread"
quietly "$build/build.log" nice make -j4 -C goffice
quietly "$build/install.log" make -C goffice install DESTDIR="$root"
quietly "$build/install-pc.log" make install-pkgconfigDATA DESTDIR="$root"

# ---- The plugins, each compiled twice (plugins.sh) and then installed for its plugin.xml and data.
for d in plugins/*/; do
  d="${d%/}"; name="${d#plugins/}"
  [ -f "$d/Makefile" ] && [ -f "$d/plugin.xml.in" ] || continue
  [ "$name" = lasem ] && continue
  (cd "$d" && quietly "$build/$name-xml.log" make plugin.xml)
  module="$(module_file "$d/plugin.xml")"
  [ -n "$module" ] || continue
  compile_plugin "$name" "$module" "$src/$d" "$root/plugins/$name"
  quietly "$build/$name-install.log" make -C "$d" install DESTDIR="$root"
done
find "$root" \( -name '*.la' -o -name '*.a' -path '*/plugins/*' \) -delete
mkdir -p "$root/doc" && install -m 644 "$src/COPYING" "$src/AUTHORS" "$root/doc/"

# ---- The library for linking, into dev-threads.
rm -rf "$dev/include/libgoffice-0.10"
cp -a "$root$app/include/libgoffice-0.10" "$dev/include/"
cp "$root$app/lib/libgoffice-0.10.a" "$dev/lib/"
sed -e "s|^prefix=.*|prefix=$dev|" -e "s|^exec_prefix=.*|exec_prefix=$dev|" -e "s|^libdir=.*|libdir=$dev/lib|" \
  -e "s|^includedir=.*|includedir=$dev/include|" -e '/^Requires.*:/s/libxslt//' \
  "$root$app/lib/pkgconfig/libgoffice-0.10.pc" > "$dev/lib/pkgconfig/libgoffice-0.10.pc"
rm -rf "$root$app/include" "$root$app/lib/pkgconfig" "$root$app/lib/libgoffice-0.10.a"
mark_built goffice
echo "port: goffice 0.10.62 (threads) -> $(( $(stat -c %s "$dev/lib/libgoffice-0.10.a") / 1024 )) KiB, plugins: $(ls "$root/plugins" | grep -v '\.' | paste -sd' ')"
