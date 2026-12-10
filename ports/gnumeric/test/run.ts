// ssconvert, Gnumeric's converter (components/ossys-gtk-apps/ports/gnumeric), inside OSSys on the whole stack in Node: installs
// the application as the recipe staged it (.cache/ports/out/apps/Office/!Gnumeric) and /usr/bin/ssconvert, a link
// to its program, and runs ssconvert.sh beside this file in bash: CSV to Gnumeric's own file, to XLSX, XLS and ODS
// and back to CSV, the cells unchanged; a sheet with formulas computed on export. No X: ssconvert opens no
// display. Build the recipe first (components/ossys-gtk-apps/ports/gnumeric/build.sh). In the build environment:
//
//   node components/ossys-gtk-apps/ports/gnumeric/test/run.ts
//
// GNUMERIC_TIMEOUT (seconds, default 600) bounds the script.
import { lstatSync, readdirSync, readFileSync, readlinkSync } from "node:fs";
import { bootStack, install, root, type Stack } from "@ossys/test-kit";

const here = new URL(".", import.meta.url);
const ports = new URL(".cache/ports/", root);
const app = "apps/Office/!Gnumeric";

/** Creates each directory of a path relative to the root (ignoring those that exist). */
async function dirs(s: Stack, path: string): Promise<void> {
  let at = "";
  for (const part of path.split("/").filter(Boolean)) {
    at = at ? `${at}/${part}` : part;
    await s.root.createDirAtAsync(at, 0o755).catch(() => {});
  }
}

/** Copies a host directory into the stack at `to`, recursively, symbolic links as links. */
async function tree(s: Stack, from: string, to: string): Promise<void> {
  await dirs(s, to);
  for (const name of readdirSync(from)) {
    const p = `${from}/${name}`;
    const st = lstatSync(p);
    if (st.isSymbolicLink()) {
      const made = await s.root.symlinkAtAsync(readlinkSync(p), `${to}/${name}`);
      if (!made.ok) throw new Error(`symlink ${to}/${name}: ${made.error}`);
    } else if (st.isDirectory()) await tree(s, p, `${to}/${name}`);
    else if (st.isFile()) await install(s, `${to}/${name}`, readFileSync(p), st.mode & 0o111 ? 0o755 : 0o644);
  }
}

const s = await bootStack({}, {}, { mounts: "/=memfs /dev=devfs /proc=procfs" });
for (const dir of ["bin", "etc", "usr/bin", "home"]) await dirs(s, dir);
await s.root.createDirAtAsync("tmp", 0o777).catch(() => {});
const out = new URL("out/bin/", ports);
const coreutils = readFileSync(new URL("coreutils", out));
for (const name of ["cat", "rm", "ls", "printf", "echo", "tr", "head", "wc", "env"]) await install(s, `bin/${name}`, coreutils);
for (const name of ["bash", "sh", "grep", "sed"]) await install(s, `bin/${name}`, readFileSync(new URL(name, out)));
await tree(s, new URL(`out/${app}`, ports).pathname, app);
// (Gnumeric measures text with Pango even when converting: the fonts and fontconfig's configuration and cache
// that the GTK stack stages for the image, components/ossys-lgpl/ports/gtk3/runtime.sh.)
for (const dir of ["etc/fonts", "usr/share/fonts", "usr/lib/fontconfig"]) await tree(s, new URL(`out/${dir}`, ports).pathname, dir);
const link = await s.root.symlinkAtAsync(`../../${app}/gnumeric`, "usr/bin/ssconvert");
if (!link.ok) throw new Error(`symlink usr/bin/ssconvert: ${link.error}`);
await install(s, "tmp/ssconvert.sh", readFileSync(new URL("ssconvert.sh", here)), 0o644);

const t = performance.now();
const timeout = Number(process.env.GNUMERIC_TIMEOUT ?? 600) * 1000;
const shown = (await s.run("/bin/bash /tmp/ssconvert.sh", timeout)).replaceAll("\r\n", "\n").trimEnd();
console.log(shown.split("\n").map((l) => `  | ${l}`).join("\n"));
const ok = /^ok\b/m.test(shown) && !/^FAIL/m.test(shown);
console.log(`${ok ? "pass" : "FAIL"} ssconvert: ${Math.round(performance.now() - t)} ms`);
process.exit(ok ? 0 : 1);
