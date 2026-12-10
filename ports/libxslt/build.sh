#!/usr/bin/env bash
# libxslt 1.1.45 (and libexslt), XSLT over libxml2, as static libraries for the GTK stack's programs (AbiWord's
# conversions of equations between MathML, OMML and LaTeX). Unpatched. Licence: MIT (COPYING). Threads only, as
# the GTK stack is (components/ossys-lgpl/ports/gtk3/NOTES.md): built with ossys-cc -pthread into .cache/ports/dev-threads
# against the libxml2 there; the libraries alone (no xsltproc, Python bindings, crypto, debugger, plugins or
# profiler); nothing in the image.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
m_up_to_date libxslt libxml2 && [ -f "$dev/lib/libxslt.a" ] && exit 0

src="$(fetch https://download.gnome.org/sources/libxslt/1.1/libxslt-1.1.45.tar.xz 9acfe68419c4d06a45c550321b3212762d92f41465062ca4ea19e632ee5d216e)"
cd "$src"
export PKG_CONFIG="$pkgconfig"
quietly configure.log ./configure "${host_args[@]}" --prefix="$dev" --enable-static --disable-shared --without-python \
  --without-crypto --without-debugger --without-plugins --without-profiler CFLAGS="-O2 -pthread" LDFLAGS="-pthread"
quietly build.log nice make -j4 -C libxslt
quietly build-exslt.log nice make -j4 -C libexslt
for d in libxslt libexslt; do quietly "install-$d.log" make -C "$d" install; done
quietly install-pc.log make install-pkgconfigDATA
rm -f "$dev/lib/libxslt.la" "$dev/lib/libexslt.la"
mark_built libxslt
echo "port: libxslt 1.1.45 (threads) -> $(( $(stat -c %s "$dev/lib/libxslt.a") / 1024 )) KiB"
