#!/usr/bin/env bash
# wv 1.2.9, the library that reads Microsoft Word 97 to 2003 documents (.doc), as a static library for AbiWord's
# Word import. Unpatched (its config.sub, from 2012, is replaced by Automake's, which knows wasm32). Licence:
# GPL-2.0-or-later (COPYING): it is linked only into AbiWord, itself GPL and a separate program. Threads only, as the
# GTK stack is (components/ossys-lgpl/ports/gtk3/NOTES.md): built with ossys-cc -pthread into .cache/ports/dev-threads against
# libgsf (../libgsf), GLib, libpng and zlib there; the library alone (none of its wvWare, wvRTF... programs or
# scripts), no libwmf. (Its SAX handlers take char where libxml2 says unsigned char: a warning, not an error.)
# Nothing in the image. The release tarball is Debian's copy of the original (abisource.com,
# where it was published, is gone).
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port autotools)/build.sh"
m_up_to_date wv libgsf "$(port autotools)/build.sh" && [ -f "$dev/lib/libwv.a" ] && exit 0

src="$(fetch https://snapshot.debian.org/archive/debian/20120125T034502Z/pool/main/w/wv/wv_1.2.9.orig.tar.gz 4c730d3b325c0785450dd3a043eeb53e1518598c4f41f155558385dd2635c19d)"
cd "$src"
cp "$ports/autotools/share/automake-1.18/config.sub" "$ports/autotools/share/automake-1.18/config.guess" .
export PKG_CONFIG="$pkgconfig"
quietly configure.log ./configure "${host_args[@]}" --prefix="$dev" --enable-static --disable-shared --with-zlib="$dev" \
  --with-png="$dev" --without-libwmf \
  CFLAGS="-O2 -pthread -Wno-error=incompatible-function-pointer-types" LDFLAGS="-pthread"
quietly build.log nice make -j4 libwv.la
quietly install.log make install-libLTLIBRARIES install-wvhdrHEADERS install-pkgconfigDATA
rm -f "$dev/lib/libwv.la"
mark_built wv
echo "port: wv 1.2.9 (threads) -> $(( $(stat -c %s "$dev/lib/libwv.a") / 1024 )) KiB"
