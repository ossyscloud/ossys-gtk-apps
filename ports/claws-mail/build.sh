#!/usr/bin/env bash
# Claws Mail 4.4.0, the email client (GTK 3), as the application /apps/Internet/!ClawsMail: the program and its data
# are staged under .cache/ports/out/apps/Internet/!ClawsMail, which `pnpm image` packs beside
# components/ossys-gtk-apps/apps/Internet/!ClawsMail (its !Boot, !Run and sprite).
#
# Claws Mail is GPL-3.0-or-later: a separate program built here from its own sources and shipped with its licence
# (doc/); nothing of it is linked into or copied into OSSys's code. It links the GTK stack (LGPL;
# components/ossys-lgpl/ports/gtk3) statically, with fpcast as every GTK program (../gtk3/link.sh: ossys-c++, as HarfBuzz is
# C++), and logto.c (OSSys's own, ../gtk3: OSSYS_LOG_TO, so that !Run can be of the plain form).
#
# What it needs, and where it comes from: GnuTLS (../gnutls, over Nettle, GMP and libtasn1: Claws's TLS, its OAuth2
# requests and the encryption of stored passwords are written to GnuTLS), libetpan (../libetpan, over the same
# GnuTLS: IMAP and NNTP), gumbo (../gumbo) and libcurl for the HTML viewer, and the GTK stack. Built in: IMAP, POP3, SMTP, NNTP, local MH folders, TLS and STARTTLS,
# OAuth2 (Google, Outlook/Microsoft 365, Exchange, Yahoo; the providers in ~/.claws-mail/oauth2rc), IPv6.
# One plugin, compiled into the program: litehtml_viewer, which draws HTML mail with litehtml (its own copy, in the
# plugin's sources) over cairo and Pango; gumbo parses the HTML. Claws loads plugins with g_module_open, whose dlopen
# fails in a static program, so, as Geany's plugins are (../geany, components/ossys-lgpl/ports/gtk3/NOTES.md), the program
# carries a table of the plugin's symbols (plugins.c here) and its own dlopen and dlsym over it (../geany/staticdl.c),
# and lib/claws-mail/plugins holds an empty litehtml_viewer.so for g_module_open to find. With one plugin nothing
# needs renaming. HTML messages, and the HTML part of multipart/alternative ones, are shown with it by default
# (Claws's two settings for that are off upstream; on here). It is loaded at start when the settings name no plugins of their own (first start, or settings
# from before it: the [Plugins_GTK3] block absent), so a user who unloads it keeps it unloaded. Remote images (its
# libcurl) are off, as Claws has them, until the user turns them on in its preferences. libcurl is curl 8.23.0
# built here into a prefix of this recipe's own (.cache/ports/claws-mail-curl), threaded, over the GnuTLS Claws
# already links (/bin/curl and git keep their own, over Mbed TLS).
# Left out: every other plugin, the
# manual, LDAP, the JPilot and other address books, D-Bus, NetworkManager, libSM,
# startup notification, compface, SVG icons (librsvg) and translations.
#
# Spell checking in the compose window (Claws's own, over Enchant: ../enchant, Hunspell built in, the image's
# dictionaries in /usr/share/hunspell), on as upstream has it, checking while typing; its default dictionary, when the
# user has chosen none, is LANG's, and with LANG unset or C British English (upstream: "en", which no dictionary is
# named; Preferences > Compose > Spell Checking chooses another).
#
# Changes (made here, small, each said where it is made): Claws's own GtkUnit type renamed (GTK's has its name); the program that opens links and the OAuth2 sign-in page
# is xdg-open (OSSys's, /bin/xdg-open: a tab of the browser OSSys runs in) rather than firefox; the authorization code
# is also found in a pasted address that does not end in the marker Claws looks for (OSSys's programs cannot accept
# the browser's connection back to 127.0.0.1, so the address is pasted); a failure to reach a mail server says that
# the ossys-netd helper is needed (Configure > Network).
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
here="$(port claws-mail)"
for r in gmp libtasn1 nettle gnutls libetpan gumbo enchant cairo-sjlj gdk-pixbuf-sjlj; do "$(port "$r")/build.sh"; done
app="/apps/Internet/!ClawsMail"
stage="$out$app"
linked="$ports/claws-mail-linked"
# (The program as linked, names kept, is given its wait-path list on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$linked" "$here/claws-mail.freeze" "$1"; }
m_up_to_date claws-mail gtk3 gnutls libetpan gumbo enchant cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" \
  "$gtk3/link.sh" "$(port common)/logto.c" "$here/plugins.c" "$(port geany)/staticdl.c" && [ -f "$stage/claws-mail" ] && [ -f "$linked" ] \
  && { freeze "$stage/claws-mail"; [ -f "$here/claws-mail.freeze" ] && install -m 644 "$here/claws-mail.freeze" "$stage/doc/"; exit 0; }

# ---- libcurl for the HTML viewer's remote images: threaded, over GnuTLS, in this recipe's own prefix (so that no
# other port's configure finds it in dev-threads). toolchains/ports/curl's configuration otherwise, and its one
# change, to a message (a TLS connection refused for want of the relay helper says so). (memset_explicit is in the
# threaded C library but not declared by its string.h: configure is told it is absent. Nor sigsetjmp, which the program,
# with no Asyncify (below), cannot use: a name lookup's time limit is then not by SIGALRM, as where curl has no sigsetjmp.)
curlp="$ports/claws-mail-curl"
cfile="$ports/curl-8.23.0.tar.gz"
[ -f "$cfile" ] || curl -fsSL -o "$cfile" https://curl.se/download/curl-8.23.0.tar.gz
echo "e3de77cfa6367083c776a26647fc9f633b538c06c3baa73d931a252ac8f72b49  $cfile" | sha256sum -c - >/dev/null
cs="$ports/claws-mail-curl-src"
rm -rf "$cs" "$curlp" && mkdir -p "$cs" && tar -xf "$cfile" -C "$cs" --strip-components=1
python3 -I - "$cs/lib/cf-socket.c" <<'PATCH'
import sys
p = sys.argv[1]
s = open(p).read()
old = """      failf(data, "Recv failure: %s",
            curlx_strerror(sockerr, buffer, sizeof(buffer)));"""
new = """      failf(data, "Recv failure: %s%s",
            curlx_strerror(sockerr, buffer, sizeof(buffer)),
            sockerr == EOPNOTSUPP ? " (OSSys: this connection needs the ossys-netd helper;"
                                    " see Configure > Network, or run netstatus)" : "");"""
assert s.count(old) == 1
open(p, "w").write(s.replace(old, new))
PATCH
(cd "$cs" && quietly configure.log env PKG_CONFIG="$pkgconfig" ac_cv_header_sys_eventfd_h=no ac_cv_func_eventfd=no ac_cv_func_memset_explicit=no \
  ./configure "${host_args[@]}" --prefix="$curlp" --enable-static --disable-shared --disable-docs --disable-manual \
  --with-gnutls="$dev" --with-zlib="$dev" \
  --with-ca-bundle=/etc/ssl/certs/ca-certificates.crt --without-ca-path --without-ca-fallback \
  --disable-ftp --disable-ldap --disable-ldaps --disable-rtsp --disable-dict --disable-telnet \
  --disable-tftp --disable-pop3 --disable-imap --disable-smtp --disable-gopher --disable-mqtt \
  --disable-ipfs --disable-websockets --disable-ntlm --disable-kerberos-auth --disable-negotiate-auth \
  --disable-unix-sockets --disable-doh --disable-threaded-resolver --disable-ares --disable-sspi \
  --without-libpsl --without-libidn2 --without-brotli --without-zstd --without-nghttp2 \
  --without-ngtcp2 --without-nghttp3 --without-quiche --without-libssh2 --without-libssh \
  --without-libgsasl --without-zsh-functions-dir --without-fish-functions-dir \
  CFLAGS="-O2 -pthread" CPPFLAGS="-I$dev/include" LDFLAGS="-L$dev/lib -pthread" \
  LIBS="$($pkgconfig --libs --static gnutls) -lz" \
  && sed -i 's|^#define HAVE_SIGSETJMP 1|/* HAVE_SIGSETJMP left out: no Asyncify, see below */|' lib/curl_config.h \
  && quietly build.log nice make -j4 -C lib && quietly install.log make -C lib install \
  && make -s -C include install >/dev/null) || exit 1
grep -q '^#define USE_GNUTLS 1' "$cs/lib/curl_config.h" || { echo "port: claws-mail: curl configured without GnuTLS" >&2; exit 1; }

src="$(fetch https://www.claws-mail.org/releases/claws-mail-4.4.0.tar.xz 03e0549d5f0fcd7a59804186524105d05ebb5e534d42a4b86a9a90f729ca255b)"
cd "$src"
python3 -I - "$src" <<'PY'
import sys
src = sys.argv[1]
def edit(path, old, new, count=1):
    p = f"{src}/{path}"
    s = open(p).read()
    if s.count(old) != count:
        sys.exit(f"claws-mail: {path}: expected {count} of {old!r}, found {s.count(old)}")
    open(p, "w").write(s.replace(old, new))
# Links and the OAuth2 sign-in page open in a tab of the browser OSSys runs in.
edit("src/common/defs.h", "#define DEFAULT_BROWSER_CMD\t\"firefox '%s'\"", "#define DEFAULT_BROWSER_CMD\t\"xdg-open '%s'\"")
# The code in a pasted address: up to the provider's stop marker, else to the next parameter or the end. (Outlook's
# marker is " HTTP", the end of the request line its listener on 127.0.0.1:8888 would have read; on OSSys the
# listener cannot be reached from the browser, and the address in the browser's bar is pasted instead.)
edit("src/oauth2.c", """                gchar* stop = g_strstr_len(response, strlen(response), oa2->oa2_codemarker_stop);
                if (stop == NULL)
                        return NULL;""", """                gchar* stop = g_strstr_len(start, strlen(start), oa2->oa2_codemarker_stop);
                if (stop == NULL)
                        stop = strchr(start, '&');
                if (stop == NULL)
                        stop = start + strcspn(start, " \\r\\n#");""")
# Its own GtkUnit (GIMP's ruler units) has the name of GTK's enumeration's type: renamed, as GTK is linked statically.
import re
for f in ("src/gtk/gtkunit.c", "src/gtk/gtkunit.h"):
    t = open(f"{src}/{f}").read()
    open(f"{src}/{f}", "w").write(re.sub(r"\bgtk_unit_get_type\b", "claws_gtk_unit_get_type", t))
# A server that cannot be reached: say what OSSys needs for it.
hint = "\\n\\nOn OSSys, mail servers are reached through the ossys-netd helper (Configure > Network)."
edit("src/imap.c", 'alertpanel_error_log(_("Can\'t connect to IMAP server: %s:%d"),',
     f'alertpanel_error_log(_("Can\'t connect to IMAP server: %s:%d{hint}"),')
edit("src/inc.c", 'alertpanel_error(_("Can\'t connect to POP3 server: %s:%d"),',
     f'alertpanel_error(_("Can\'t connect to POP3 server: %s:%d{hint}"),')
edit("src/send_message.c", '(_("Error occurred while sending the message:\\n%s"),',
     f'(_("Error occurred while sending the message:\\n%s{hint}"),')
# The HTML viewer loaded at start when the settings have no list of plugins (a first start; settings from before it).
edit("src/common/plugin.c", """void plugin_load_all(const gchar *type)
{""", """static void ossys_default_plugins(const gchar *type)
{
	gchar *path, *error = NULL;

	if (strcmp(type, "GTK3") != 0)
		return;
	path = g_strconcat(get_plugin_dir(), "litehtml_viewer.", G_MODULE_SUFFIX, NULL);
	if (plugin_load(path, &error) == NULL) {
		g_warning("plugin loading error: %s", error);
		g_free(error);
	}
	g_free(path);
}

void plugin_load_all(const gchar *type)
{""")
edit("src/common/plugin.c", """		if (!failed)
			prefs_file_close(pfile);
		return;
	}
	g_free(block);""", """		if (!failed)
			prefs_file_close(pfile);
		ossys_default_plugins(type);
		return;
	}
	g_free(block);""")
# Without Asyncify (since 24 Dec 2026) the program cannot fork, and its setjmp is WebAssembly's (-ossys-sjlj). The
# host-name lookup is a thread, as Claws makes it on Windows, not a forked child (one given up is left to finish, and
# what it was given is not freed: it may still be reading it; its answer read, nothing is killed); a connection's time limit jumps with setjmp, not
# sigsetjmp, which -ossys-sjlj does not lower; an external text viewer is started with posix_spawn. (An IMAP tunnel
# command still needs fork, which fails, as without Asyncify it does: gnuplot's nofork.c, ../gtk3/link.sh.)
sk = "src/common/socket.c"
edit(sk, "static sigjmp_buf jmpenv;", "static jmp_buf jmpenv;")
edit(sk, "	siglongjmp(jmpenv, 1);", "	longjmp(jmpenv, 1);")
edit(sk, "	if (sigsetjmp(jmpenv, 1)) {", "	if (setjmp(jmpenv)) {")
edit(sk, """#ifndef G_OS_WIN32
        close(parm->pipe_fds[0]);
        parm->pipe_fds[0] = -1;
#endif
""", """        /* (Its own copy: the reader may free parm once it has the answer.) */
        gint out = parm->pipe_fds[1];
""")
edit(sk, """#ifdef G_OS_WIN32
        /* FIXME: We would need to cancel the thread. */
#else
	kill(lookup_data->child_pid, SIGKILL);
	waitpid(lookup_data->child_pid, NULL, 0);
#endif
	lookup_data->canonical_name = canonical_name;""", """	lookup_data->canonical_name = canonical_name;""")
edit(sk, """                close(parm->pipe_fds[1]);
                parm->pipe_fds[1] = -1;
#ifdef G_OS_WIN32
                _endthread();
#else
                _exit(1);
#endif""", """                close(out);
                return;""")
edit(sk, """        close(parm->pipe_fds[1]);
        parm->pipe_fds[1] = -1;

#ifdef G_OS_WIN32
        _endthread();
#else
        _exit(0);
#endif
}
""", """        close(out);
}

static gpointer address_info_async_thread(gpointer parm)
{
        address_info_async_child(parm);
        return NULL;
}
""")
edit(sk, """#ifndef G_OS_WIN32
	if ((lookup_data->child_pid = fork()) < 0) {
		perror("fork");
		func(NULL, data);
                g_free (lookup_data->hostname);
                g_free (lookup_data);
		return NULL;
	}

	if (lookup_data->child_pid == 0) {
                /* Child process. */
                address_info_async_child (lookup_data);
                g_assert_not_reached ();
	}
        /* Parent process. */
        close(lookup_data->pipe_fds[1]);
        lookup_data->pipe_fds[1] = -1;
#endif  /*!G_OS_WIN32 */
""", "")
edit(sk, """#ifdef G_OS_WIN32
	lookup_data->child_pid = _beginthread(
		address_info_async_child, 0, lookup_data);
#endif
""", """	lookup_data->child_pid = 0;
	g_thread_unref(g_thread_new("lookup", address_info_async_thread, lookup_data));
""")
edit(sk, """	g_free(lookup_data->canonical_name);
	g_free(lookup_data->hostname);
	g_free(lookup_data);

	return 0;
}""", """	/* (The thread may still be reading it: left to it.) */
	return 0;
}""")
tv = "src/textview.c"
edit(tv, """		pid = fork();
		if (pid < 0) {""", """		{
			/* OSSys: started with posix_spawn, its standard output the pipe. */
			gchar **sargv = strsplit_with_quote(buf, " ", 0);
			posix_spawn_file_actions_t acts;
			posix_spawn_file_actions_init(&acts);
			posix_spawn_file_actions_adddup2(&acts, pfd[1], 1);
			posix_spawn_file_actions_addclose(&acts, pfd[0]);
			if (posix_spawnp(&pid, sargv[0], &acts, NULL, sargv, environ) != 0) pid = -1;
			posix_spawn_file_actions_destroy(&acts);
			g_strfreev(sargv);
		}
		if (pid < 0) {""")
edit(tv, "		if (pid == 0) { /* child */", "		if (0) { /* child */")
edit(tv, '#include "defs.h"\n', '#include "defs.h"\n#include <spawn.h>\nextern char **environ;\n')
# HTML mail drawn by the viewer: "Render HTML messages using plugin" and "Select the HTML part of
# multipart/alternative messages" (Preferences > Message View > Text Options) on by default, both off upstream.
edit("src/prefs_common.c", '{"invoke_plugin_on_html", "FALSE",', '{"invoke_plugin_on_html", "TRUE",')
edit("src/prefs_common.c", '{"promote_html_part", "FALSE",', '{"promote_html_part", "TRUE",')
# The default dictionary with no language in the locale: British English, for which there is one, rather than "en".
edit("src/prefs_spelling.c", '\t\tlanguage = "en";', '\t\tlanguage = "en_GB";')
PY

build="$ports/claws-mail-build"
rm -rf "$build" && mkdir -p "$build"
export PKG_CONFIG="$pkgconfig"
plugins_off=()
for p in acpi_notifier address_keeper archive att_remover attachwarner bogofilter bsfilter clamd dillo fancy fetchinfo \
  keyword_warner libravatar mailmbox managesieve newmail notification pdf_viewer perl python pgpcore \
  pgpmime pgpinline rssyl smime spamassassin spam_report tnef_parse vcalendar demo; do
  plugins_off+=("--disable-$p-plugin")
done
quietly "$build/configure.log" ./configure "${host_args[@]}" --prefix="$app" --enable-static --disable-shared \
  --disable-manual --disable-libsm --enable-ipv6 --enable-gnutls --enable-oauth2 --enable-enchant --disable-crash-dialog \
  --disable-compface --enable-pthread --disable-startup-notification --disable-dbus --disable-ldap --disable-jpilot \
  --disable-networkmanager --enable-libetpan --disable-valgrind --disable-alternate-addressbook --disable-svg \
  --disable-tests --disable-nls "${plugins_off[@]}" --enable-litehtml_viewer-plugin \
  CXX="$repo/toolchains/musl/ossys-c++" ac_cv_path_REAL_CXX="$repo/toolchains/musl/ossys-c++" CXXFLAGS="-O2 -pthread -ossys-sjlj" \
  CURL_CFLAGS="-I$curlp/include" CURL_LIBS="$curlp/lib/libcurl.a" \
  CFLAGS="-O2 -pthread -ossys-sjlj -Wno-error=incompatible-pointer-types -Wno-error=int-conversion" LDFLAGS="-pthread"
grep -q '^#define USE_OAUTH2 1' config.h && grep -q '^#define USE_GNUTLS 1' config.h && grep -q '^#define USE_ENCHANT 1' config.h \
  || { echo "port: claws-mail: configured without GnuTLS, OAuth2 or Enchant" >&2; exit 1; }
grep -q '^plugin_LTLIBRARIES = litehtml_viewer.la' src/plugins/litehtml_viewer/Makefile \
  || { echo "port: claws-mail: configured without the HTML viewer" >&2; exit 1; }
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
# (The source's top directory, which C++ files have on their include path, holds a shell script named "version",
# which libc++'s #include <version> would find: renamed, after configure, its only reader.)
mv version version.sh
# The HTML viewer first (its own directory: a static archive of the plugin and one of litehtml), then the table of its
# symbols and this program's dlopen, which the program's link takes with it.
lh=src/plugins/litehtml_viewer
quietly "$build/plugin.log" nice make -j4 -C "$lh"
"$CC" -pthread -O2 -Wall -Werror -c "$here/plugins.c" -o "$build/plugins.o"
"$CC" -pthread -O2 -Wall -Werror -c "$(port geany)/staticdl.c" -o "$build/staticdl.o"
plugin_libs="$build/plugins.o $build/staticdl.o $src/$lh/.libs/litehtml_viewer.a $src/$lh/litehtml/.libs/liblitehtml.a \
  $dev/lib/libgumbo.a $curlp/lib/libcurl.a"
# (The whole build with the GTK program's link (../gtk3/link.sh): fpcast with 17 parameters, by ossys-c++ -pthread,
# which only the program's link uses; logto.o and the plugin added to its libraries. Since 24 Dec 2026 as GTK_SJLJ
# links: -ossys-sjlj, compiled so above, with the sjlj flavours of the libraries and gnuplot's nofork.o, names kept
# for the wait-path list, given after the link.)
mkdir -p "$ports/gtk-sjlj" && "$CC" -pthread -O2 -c "$(port gnuplot)/nofork.c" -o "$ports/gtk-sjlj/nofork.o"
sjlj="-ossys-sjlj -L$ports/gdk-pixbuf-sjlj/lib -L$ports/cairo-sjlj/lib -L$ports/dev-threads-sjlj/lib $ports/gtk-sjlj/nofork.o"
libs="$plugin_libs $(sed -n 's/^LIBS = //p' src/Makefile)"
t0=$(date +%s)
OSSYS_CC_DEBUG=1 OSSYS_CC_FPCAST="${GTK_FUNC_PARAMS:-17}" quietly "$build/build.log" nice make -j4 \
  CCLD="$repo/toolchains/musl/ossys-c++ -pthread $sjlj" LIBS="$libs $build/logto.o -lm"
echo "port: claws-mail built in $(( $(date +%s) - t0 )) s"
quietly "$build/install.log" make install DESTDIR="$build/destdir" CCLD="$repo/toolchains/musl/ossys-c++ -pthread $sjlj"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/doc/libraries"
install -m 755 src/claws-mail "$linked"
quietly "$build/freeze.log" freeze "$stage/claws-mail"
[ -f "$here/claws-mail.freeze" ] && install -m 644 "$here/claws-mail.freeze" "$stage/doc/"
# (Its window icon, read from share/icons/hicolor; its other pictures are compiled in.)
mkdir -p "$stage/share" && cp -a "$build/destdir$app/share/icons" "$stage/share/"
# (The plugin is in the program; the empty file is what g_module_open looks for.)
mkdir -p "$stage/lib/claws-mail/plugins" && : > "$stage/lib/claws-mail/plugins/litehtml_viewer.so"
install -m 644 COPYING "$stage/doc/COPYING"
install -m 644 RELEASE_NOTES "$stage/doc/RELEASE_NOTES"
cat > "$stage/doc/SOURCE" <<EOT
Claws Mail 4.4.0, built from https://www.claws-mail.org/releases/claws-mail-4.4.0.tar.xz
(SHA-256 03e0549d5f0fcd7a59804186524105d05ebb5e534d42a4b86a9a90f729ca255b) by OSSys's
components/ossys-gtk-apps/ports/claws-mail/build.sh, which says what was changed: the program that opens links (xdg-open), the
OAuth2 code found in a pasted address, a line on the ossys-netd helper in the "can't connect" messages, and its
own GtkUnit type renamed (GTK's has its name), the default spelling dictionary British English rather than
"en" when the locale names no language, and the HTML viewer loaded at start when the settings name
no plugins, and HTML messages (and the HTML part of alternatives) shown with it by default; and, as the program
has no Asyncify (only on the functions at its waits, claws-mail.freeze, here, so that a suspended session can freeze
it there; setjmp and longjmp are WebAssembly exceptions) and so cannot fork, the host-name lookup a thread, a
connection's time limit setjmp rather than sigsetjmp, and an external text viewer started by posix_spawn.
libetpan 1.10.1 (https://github.com/dinhvh/libetpan, tag 1.10.1), GnuTLS 3.8.14, Nettle 3.10.2, GMP 6.3.0 and
libtasn1 4.21.0 are linked in, unchanged, and so are Enchant 2.8.2 (with its Hunspell provider compiled in) and
Hunspell 1.7.2 (their recipes are beside Claws Mail's in toolchains/ports).
The litehtml_viewer plugin is compiled into the program (and the copy of litehtml in its sources), with
gumbo-parser 0.14.1 (https://codeberg.org/gumbo-parser/gumbo-parser, tag 0.14.1) and libcurl 8.23.0
(https://curl.se/download/curl-8.23.0.tar.gz, one message changed); it is loaded at start when the settings
list no plugins.
EOT
# The licences of the libraries linked into the program, one file each.
for l in enchant-2.8.2/COPYING.LIB hunspell-1.7.2/COPYING.LESSER hunspell-1.7.2/COPYING.MPL hunspell-1.7.2/COPYING \
  1.10.1/COPYRIGHT gnutls-3.8.14/COPYING.LESSERv2 nettle-3.10.2/COPYING.LESSERv3 gmp-6.3.0/COPYING.LESSERv3 \
  libtasn1-4.21.0/COPYING glib-2.88.4/COPYING gtk-3.24.52/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING \
  cairo-1.18.4/COPYING-LGPL-2.1 cairo-1.18.4/COPYING-MPL-1.1 atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING \
  harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING fontconfig-2.16.0/COPYING pcre2-10.47/LICENCE.md libepoxy-1.5.10/COPYING \
  freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE zlib-1.4/LICENSE libxml2-2.15.4/Copyright pixman-0.46.4/COPYING \
  libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING libXext-1.3.7/COPYING libXrender-0.9.13/COPYING \
  libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING libXcursor-1.2.3/COPYING; do
  n="${l%%/*}"; [ "$n" = 1.10.1 ] && n=libetpan-1.10.1
  install -m 644 "$ports/$l" "$stage/doc/libraries/$n.$(basename "$l")"
done
install -m 644 "$src/src/plugins/litehtml_viewer/litehtml/LICENSE" "$stage/doc/libraries/litehtml.LICENSE"
install -m 644 "$ports/gumbo-parser-0.14.1/doc/COPYING" "$stage/doc/libraries/gumbo-parser-0.14.1.COPYING"
install -m 644 "$cs/COPYING" "$stage/doc/libraries/curl-8.23.0.COPYING"
mark_built claws-mail
echo "port: claws-mail 4.4.0 -> $stage: program $(( $(stat -c %s "$stage/claws-mail") / 1024 )) KiB, data $(du -sk "$stage" | cut -f1) KiB in all"
