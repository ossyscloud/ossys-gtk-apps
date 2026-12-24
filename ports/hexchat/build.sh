#!/usr/bin/env bash
# HexChat 2.16.2, the IRC client (GTK 2: ../gtk2), as the application /apps/Internet/!HexChat: the program is staged
# under .cache/ports/out/apps/Internet/!HexChat, which `pnpm image` packs beside components/ossys-gtk-apps/apps/Internet/!HexChat (its
# !Boot, !Run and !Info; its sprite !hexchat is in Classic's set).
#
# HexChat is GPL-2.0-or-later: a separate program built here from its own sources and shipped with its licence (doc/);
# nothing of it is linked into or copied into OSSys's code. Its last release is written for GTK 2, so it links GTK
# 2.24 (LGPL; ../gtk2) over the GTK stack's GLib, Pango, cairo, ATK and gdk-pixbuf, statically, with fpcast as every
# GTK program (../gtk3/link.sh; 32 parameters here), and logto.c (OSSys's own, ../gtk3: OSSYS_LOG_TO, so that !Run can
# be of the plain form). TLS (ircs, port 6697, and SASL EXTERNAL with a certificate in ~/.config/hexchat/certs) is OpenSSL's threaded
# flavour (../openssl, OSSYS_PORT_THREADS=1, as Python's), its CA file /etc/ssl/cert.pem. Since 24 Dec 2026 it has no
# Asyncify: -ossys-sjlj, as Geany (../geany), with Asyncify only on the functions at its waits (hexchat.freeze, recorded
# as its header says), so that a suspend freezes it there. So it cannot fork: its connection's helper (name lookup and
# connect) is a thread, as upstream makes it on Windows, and /exec starts its command with posix_spawn.
#
# Spell checking in the input box: HexChat loads Enchant at run time with g_module_open; here Enchant (../enchant, its
# Hunspell provider built in, the image's dictionaries in /usr/share/hunspell) is linked in, and enchant.c beside this
# file is the table Geany's staticdl.c (../geany), this program's dlopen and dlsym, serves it from. The default
# language with no language in the locale is British English (upstream: "en", which no dictionary is named).
#
# Left out: the Perl, Python and Lua plugins, and the three plugins written in C (DCC checksum, FiSH, sysinfo: each
# would be another program's worth of renaming to compile in, and DCC and libpci are not to be had here), D-Bus
# (single instance and the scripting interface), libcanberra (sounds), the theme manager, the text front end,
# iso-codes (the spelling languages are shown by their codes), translations, the desktop entry, AppStream data and
# the manual page. Plugin support stays (its tray and notification parts are internal plugins), with no plugins to
# load.
#
# Changes (made here, small, each said where it is made): links open with xdg-open (OSSys's, /bin/xdg-open: a tab of
# the browser OSSys runs in) rather than gtk_show_uri, which finds no handler; a server that cannot be reached (its
# name not found, or the connection failed) is followed by a line saying that IRC servers are reached only through
# the ossys-netd helper (Configure > Network); the default spelling language British English; the connection's helper
# a thread and /exec's command started by posix_spawn (above).
source "${OSSYS_ROOT:?the base checkout: pnpm ports sets it}/toolchains/ports/lib.sh"
source "$(port gtk3)/meson.sh"
source "$(port gtk3)/link.sh"
here="$(port hexchat)"
OSSYS_PORT_THREADS=1 "$(port openssl)/build.sh"
for r in gtk2 enchant cairo-sjlj gdk-pixbuf-sjlj; do "$(port "$r")/build.sh"; done
app="/apps/Internet/!HexChat"
stage="$out$app"
linked="$ports/hexchat-linked"
# (The program as linked, names kept, is given its wait-path list on every run, so a list recorded again needs no
# rebuild: packages/cli/src/freeze-build.ts does nothing when its output is newer than the list.)
freeze() { node "$repo/packages/cli/src/freeze-build.ts" "$linked" "$here/hexchat.freeze" "$1"; }
m_up_to_date hexchat gtk2 enchant openssl-threads cairo-sjlj gdk-pixbuf-sjlj sjlj-libs "$(port gnuplot)/nofork.c" "$gtk3/link.sh" \
  "$(port common)/logto.c" "$here/enchant.c" "$(port geany)/staticdl.c" && [ -f "$stage/hexchat" ] && [ -f "$linked" ] \
  && { freeze "$stage/hexchat"; [ -f "$here/hexchat.freeze" ] && install -m 644 "$here/hexchat.freeze" "$stage/doc/"; exit 0; }

# OpenSSL's threaded flavour has no .pc file: one for this build, beside the GTK stack's, through a pkg-config of its own.
pc="$ports/hexchat-pc"
mkdir -p "$pc"
cat > "$pc/openssl.pc" <<EOT
prefix=$dev
Name: OpenSSL
Description: OpenSSL 3.5.9 (OSSys, threads)
Version: 3.5.9
Libs: -L\${prefix}/lib -lssl -lcrypto
Cflags: -I\${prefix}/include
EOT
hpkg="$ports/hexchat-pkg-config"
cat > "$hpkg" <<EOT
#!/bin/sh
# Written by components/ossys-gtk-apps/ports/hexchat/build.sh: the GTK stack's pkg-config, with OpenSSL's threaded flavour.
unset PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR
PKG_CONFIG_LIBDIR='$dev/lib/pkgconfig:$dev/share/pkgconfig:$ports/gtk3-pc:$pc' exec /usr/bin/pkg-config --static "\$@"
EOT
chmod +x "$hpkg"
printf "[binaries]\npkg-config = '%s'\n" "$hpkg" > "$ports/hexchat-tools.ini"

src="$(fetch https://github.com/hexchat/hexchat/releases/download/v2.16.2/hexchat-2.16.2.tar.xz 2e88340a8da274b87373ec0740746da78120cc6fbfdd201a4dd6999cac790e4a)"
cd "$src"
python3 -I - "$src" <<'PY'
import sys
src = sys.argv[1]
def edit(path, old, new, count=1):
    p = f"{src}/{path}"
    s = open(p).read()
    if s.count(old) != count:
        sys.exit(f"hexchat: {path}: expected {count} of {old!r}, found {s.count(old)}")
    open(p, "w").write(s.replace(old, new))
# Out of the build: data/ (the desktop entry and AppStream data, merged by msgfmt, the icons and the manual page) and
# the translations; the pictures the program uses are compiled in from data/ all the same (fe-gtk's resources).
edit("meson.build", """  subdir('data')
  subdir('po') # FIXME: build xgettext

  meson.add_install_script('meson_post_install.py',
    '@0@'.format(get_option('theme-manager'))
  )
""", "")
# The pictures compiled in are kept as the PNG files they are, not converted to GdkPixdata (which needs the build
# machine's gdk-pixbuf-pixdata): gdk_pixbuf_new_from_resource reads either, PNG by gdk-pixbuf's built-in loader.
edit("data/hexchat.gresource.xml", ' preprocess="to-pixdata"', "", 16)
# Links open in a tab of the browser OSSys runs in (xdg-open; directories in the Filer).
edit("src/fe-gtk/fe-gtk.c", """	gtk_show_uri (NULL, escaped_url, GDK_CURRENT_TIME, NULL);
	g_free (escaped_url);""", """	{
		char *argv[] = { "xdg-open", escaped_url, NULL };
		g_spawn_async (NULL, argv, NULL, G_SPAWN_SEARCH_PATH, NULL, NULL, NULL, NULL);
	}
	g_free (escaped_url);""")
# A server that cannot be reached: say what OSSys needs for it.
hint = 'PrintText (sess, "On OSSys, IRC servers are reached only through the ossys-netd helper running on your computer (Configure > Network).\\n");\n'
edit("src/common/server.c", """		EMIT_SIGNAL (XP_TE_UKNHOST, sess, NULL, NULL, NULL, NULL, 0);
""", """		EMIT_SIGNAL (XP_TE_UKNHOST, sess, NULL, NULL, NULL, NULL, 0);
		""" + hint)
edit("src/common/server.c", """		EMIT_SIGNAL (XP_TE_CONNFAIL, sess, errorstring (atoi (tbuf)), NULL,
						 NULL, NULL, 0);
""", """		EMIT_SIGNAL (XP_TE_CONNFAIL, sess, errorstring (atoi (tbuf)), NULL,
						 NULL, NULL, 0);
		""" + hint)
# Without Asyncify (since 24 Dec 2026) the program cannot fork. The connection's helper, which resolves the server's
# name and connects, is a thread, as HexChat makes it on Windows, not a child process (a connection given up leaves it
# to finish, its pipe closed); /exec starts its command with posix_spawn, as its child would have run it.
edit("src/common/server.c", """void
server_connect (server *serv, char *hostname, int port, int no_login)
{""", """static gpointer
server_child_thread (gpointer serv)
{
	server_child (serv);
	return NULL;
}

void
server_connect (server *serv, char *hostname, int port, int no_login)
{""")
edit("src/common/server.c", """	switch (pid = fork ())
	{
	case -1:
		return;

	case 0:
		/* this is the child */
		setuid (getuid ());
		server_child (serv);
		_exit (0);
	}
#endif""", """	g_thread_unref (g_thread_new ("connect", server_child_thread, serv));
	pid = 0;
#endif""")
edit("src/common/server.c", """	kill (serv->childpid, SIGKILL);
	waitpid (serv->childpid, NULL, 0);
""", """	if (serv->childpid > 0)
	{
		kill (serv->childpid, SIGKILL);
		waitpid (serv->childpid, NULL, 0);
	}
""")
edit("src/common/outbound.c", "#include <signal.h>\n", "#include <signal.h>\n#include <spawn.h>\nextern char **environ;\n")
edit("src/common/outbound.c", """		pid = fork ();
		if (pid == 0)
		{
			/* This is the child's context */
			close (0);
			close (1);
			close (2);
			/* Close parent's end of pipe */
			close(s->myfd);
			/* Copy the child end of the pipe to stdout and stderr */
			dup2 (fds[1], 1);
			dup2 (fds[1], 2);
			/* Also copy it to stdin so we can write to it */
			dup2 (fds[1], 0);
			/* Now close all open file descriptors except stdin, stdout and stderr */
			for (fd = 3; fd < 1024; fd++) close(fd);
			/* Now we call /bin/sh to run our cmd ; made it more friendly -DC1 */
			if (shell)
			{
				execl ("/bin/sh", "sh", "-c", cmd, NULL);
			} else
			{
				char **argv;
				int argc;

				g_shell_parse_argv (cmd, &argc, &argv, NULL);
				execvp (argv[0], argv);

				g_strfreev (argv);
			}
			/* not reached unless error */
			/*printf("exec error\\n");*/
			fflush (stdout);
			_exit (0);
		}
		if (pid == -1)""", """		{
			/* The child end of the pipe as its standard input, output and error; nothing else of the parent's. */
			posix_spawn_file_actions_t acts;
			char *sh_argv[] = { "sh", "-c", cmd, NULL };
			char **argv = NULL;
			int argc;
			posix_spawn_file_actions_init (&acts);
			posix_spawn_file_actions_adddup2 (&acts, fds[1], 0);
			posix_spawn_file_actions_adddup2 (&acts, fds[1], 1);
			posix_spawn_file_actions_adddup2 (&acts, fds[1], 2);
			posix_spawn_file_actions_addclose (&acts, s->myfd);
			posix_spawn_file_actions_addclose (&acts, fds[1]);
			if (shell)
				pid = posix_spawn (&pid, "/bin/sh", &acts, NULL, sh_argv, environ) == 0 ? pid : -1;
			else if (g_shell_parse_argv (cmd, &argc, &argv, NULL))
				pid = posix_spawnp (&pid, argv[0], &acts, NULL, argv, environ) == 0 ? pid : -1;
			else
				pid = -1;
			g_strfreev (argv);
			posix_spawn_file_actions_destroy (&acts);
			(void) fd;
		}
		if (pid == -1)""")
# The default spelling language with none in the locale: British English, for which there is a dictionary.
edit("src/common/cfgfiles.c", """	return g_strdup ("en");
}""", """	return g_strdup ("en_GB");
}""")
PY

build="$src/_ossys"
# (meson links the program too, without fpcast; only its objects are used.)
OSSYS_CC_NOPOLL=1 quietly "$ports/hexchat-setup.log" env -u CC -u AR -u RANLIB -u STRIP -u PKG_CONFIG "$meson" setup "$build" \
  --cross-file "$cross" --cross-file "$ports/hexchat-tools.ini" --prefix="$app" --libdir=lib --buildtype=release \
  -Doptimization=2 -Ddefault_library=static -Dwrap_mode=nofallback \
  -Dgtk-frontend=true -Dtext-frontend=false -Dtheme-manager=false -Dtls=enabled -Dplugin=true -Ddbus=disabled \
  -Dlibcanberra=disabled -Dinstall-appdata=false -Dwith-checksum=false -Dwith-fishlim=false -Dwith-lua=false \
  -Dwith-perl=false -Dwith-python=false -Dwith-sysinfo=false
grep -q '^#define USE_OPENSSL$' "$build/config.h" || { echo "port: hexchat: configured without OpenSSL" >&2; exit 1; }
quietly "$build/build.log" nice "$meson" compile -C "$build" -j 4
common="$build/src/common/libhexchatcommon.a"
objs=("$build"/src/fe-gtk/hexchat.p/*.o)
[ -f "$common" ] && [ "${#objs[@]}" -gt 20 ] || { echo "port: hexchat: no libhexchatcommon.a or front-end objects" >&2; exit 1; }
"$CC" -pthread -O2 -Wall -Werror -c "$(port common)/logto.c" -o "$build/logto.o"
"$CC" -pthread -O2 -Wall -Werror $("$hpkg" --cflags enchant-2) -c "$here/enchant.c" -o "$build/enchant.o"
"$CC" -pthread -O2 -Wall -Werror -c "$(port geany)/staticdl.c" -o "$build/staticdl.o"
t0=$(date +%s)
# (fpcast with 32 parameters, not GTK 3's 17: Binaryen asks for 32 for a function linked in, as for ELinks.)
GTK_SJLJ=1 OSSYS_CC_DEBUG=1 GTK_FUNC_PARAMS=32 quietly "$build/link.log" gtk_link "$linked" "${objs[@]}" "$common" "$build/logto.o" \
  "$build/enchant.o" "$build/staticdl.o" $("$hpkg" --libs gtk+-2.0 gmodule-2.0 gio-2.0 x11 openssl enchant-2) -lm
quietly "$build/freeze.log" freeze "$build/hexchat.wasm"
echo "port: hexchat linked in $(( $(date +%s) - t0 )) s"

# ---- The application's files.
rm -rf "$stage" && mkdir -p "$stage/doc/libraries"
install -m 755 "$build/hexchat.wasm" "$stage/hexchat"
install -m 644 COPYING "$stage/doc/COPYING"
install -m 644 readme.md "$stage/doc/README.md"
[ -f "$here/hexchat.freeze" ] && install -m 644 "$here/hexchat.freeze" "$stage/doc/"
cat > "$stage/doc/SOURCE" <<EOT
HexChat 2.16.2, built from https://github.com/hexchat/hexchat/releases/download/v2.16.2/hexchat-2.16.2.tar.xz
(SHA-256 2e88340a8da274b87373ec0740746da78120cc6fbfdd201a4dd6999cac790e4a) by OSSys's
components/ossys-gtk-apps/ports/hexchat/build.sh, which makes these changes and no others:
- src/fe-gtk/fe-gtk.c: a link is opened by running xdg-open with it, rather than by gtk_show_uri.
- src/common/server.c: after "Unknown host" and "Connection failed", a line saying that IRC servers are reached only
  through the ossys-netd helper (Configure > Network).
- src/common/cfgfiles.c: the default spelling language, when the locale names none, is en_GB rather than en.
- meson.build: data/ (desktop entry, AppStream data, icons, manual page) and po/ (translations) are not built.
- src/common/server.c: the connection's helper (name lookup and connect) runs in a thread, as on Windows, not in a
  forked child; src/common/outbound.c: /exec starts its command with posix_spawn rather than fork and exec.
The program has no Asyncify but on the functions at its waits (hexchat.freeze, here), so that a suspended session can
freeze it there; setjmp and longjmp, which it does not use, would be WebAssembly exceptions (-ossys-sjlj).
GTK 2.24.33 (https://download.gnome.org/sources/gtk+/2.24/gtk+-2.24.33.tar.xz, unchanged), OpenSSL 3.5.9, Enchant
2.8.2 (with its Hunspell provider compiled in) and Hunspell 1.7.2 are linked in, with the GTK stack (GLib, Pango,
cairo, ATK, gdk-pixbuf, HarfBuzz, fontconfig, FreeType and the X client libraries); their recipes are in
toolchains/ports. Enchant is reached through a table of its functions (components/ossys-gtk-apps/ports/hexchat/enchant.c, OSSys's)
where HexChat would load it as a library.
EOT
# The licences of the libraries linked into the program, one file each.
for l in gtk+-2.24.33/COPYING openssl-3.5.9/LICENSE.txt enchant-2.8.2/COPYING.LIB hunspell-1.7.2/COPYING.LESSER \
  hunspell-1.7.2/COPYING.MPL hunspell-1.7.2/COPYING glib-2.88.4/COPYING pango-1.56.4/COPYING cairo-1.18.4/COPYING \
  cairo-1.18.4/COPYING-LGPL-2.1 cairo-1.18.4/COPYING-MPL-1.1 atk-2.38.0/COPYING gdk-pixbuf-2.42.12/COPYING \
  harfbuzz-15.2.0/COPYING fribidi-1.0.16/COPYING fontconfig-2.16.0/COPYING pcre2-10.47/LICENCE.md \
  freetype-2.15.0/docs/FTL.TXT libpng-1.6.59/LICENSE zlib-1.4/LICENSE libxml2-2.15.4/Copyright pixman-0.46.4/COPYING \
  libX11-1.8.14/COPYING libxcb-1.17.0/COPYING libXau-1.0.12/COPYING libXext-1.3.7/COPYING libXrender-0.9.13/COPYING \
  libXfixes-6.0.2/COPYING libXi-1.8.4/COPYING libXrandr-1.5.5/COPYING libXcursor-1.2.3/COPYING; do
  install -m 644 "$ports/$l" "$stage/doc/libraries/${l%%/*}.$(basename "$l")"
done
mark_built hexchat
echo "port: hexchat 2.16.2 -> $stage: program $(( $(stat -c %s "$stage/hexchat") / 1024 )) KiB"
