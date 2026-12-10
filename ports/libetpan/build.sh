#!/usr/bin/env bash
# libetpan 1.10.1, the mail protocols library (IMAP, SMTP, POP3, NNTP, MIME) Claws Mail uses for IMAP and NNTP, as
# a static library. Licence: BSD-3-Clause (COPYRIGHT). Unpatched (its tests and documents are left out of the build). Threads only, as the GTK stack is
# (components/ossys-lgpl/ports/gtk3/NOTES.md): built with ossys-cc -pthread into .cache/ports/dev-threads.
#
# Its release is a tag of its repository (GitHub's archive of it): its configure script is made here by autoreconf
# (../autotools). TLS is GnuTLS (../gnutls), as Claws Mail's own is; no OpenSSL, Cyrus SASL (LOGIN, PLAIN and
# XOAUTH2 are libetpan's or Claws's own; CRAM-MD5 and the other SASL methods are absent), Berkeley DB, liblockfile,
# curl or expat (its unused web-service drivers). iconv is the C library's. Nothing in the image.
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port autotools)/build.sh"
m_up_to_date libetpan gnutls "$(port autotools)/build.sh" && [ -f "$dev/lib/libetpan.a" ] && exit 0

src="$(fetch https://github.com/dinhvh/libetpan/archive/refs/tags/1.10.1.tar.gz 87bacdc62661a2a7aa5fe9f1f28d2f7c7a53256633ac5129903916c59f80c4c2)"
# (The archive's own name is the tag's: fetch unpacked it as .cache/ports/1.10.1.)
cd "$src"
# (The library and its headers: not its test programs, which configure links with -lgcrypt, nor its documents.)
sed -i 's/^SUBDIRS = build-windows include src tests doc$/SUBDIRS = build-windows include src/' Makefile.am
quietly autogen.log env NOCONFIGURE=1 ./autogen.sh
gnutls_libs="$($pkgconfig --libs gnutls)"
quietly configure.log ./configure "${host_args[@]}" --prefix="$dev" --libdir="$dev/lib" --enable-static --disable-shared \
  --with-gnutls=yes --without-openssl --without-sasl --disable-db --disable-lockfile --without-curl --without-expat \
  --without-zlib --enable-threads --enable-ipv6 \
  CFLAGS="-O2 -pthread" CPPFLAGS="-I$dev/include" LDFLAGS="-pthread -L$dev/lib" LIBS="$gnutls_libs"
grep -q '^#define USE_GNUTLS 1' config.h || { echo "port: libetpan: configured without GnuTLS" >&2; exit 1; }
quietly build.log nice make -j4
quietly install.log make install
rm -f "$dev/lib/libetpan.la"
# (Its .pc names GnuTLS as configure's fixed list has it, -lgcrypt and -lgpg-error among it, which GnuTLS 3 needs
# not: it is given GnuTLS by pkg-config's own name instead.)
cat > "$dev/lib/pkgconfig/libetpan.pc" <<EOT
prefix=$dev
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: libetpan
Description: Libetpan C library (OSSys, threads, GnuTLS)
Version: 1.10.1
Requires.private: gnutls
Libs: -L\${libdir} -letpan
Cflags: -I\${includedir}
EOT
mark_built libetpan
echo "port: libetpan 1.10.1 (threads, GnuTLS) -> $(( $(stat -c %s "$dev/lib/libetpan.a") / 1024 )) KiB"
