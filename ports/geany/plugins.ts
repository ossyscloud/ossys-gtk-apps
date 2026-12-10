// Geany's plugins compiled into the program (components/ossys-lgpl/ports/gtk3/NOTES.md, "Static, plugins compiled in"):
// reads WebAssembly object files (relocatable, as clang writes them) for the recipe (build.sh beside this file).
//
//   node plugins.ts names <object>...
//       The global symbols the objects define (functions and data), one to a line: what the recipe renames
//       apart, as ossys_<plugin>_<name>, by a header given to the plugin's second compilation.
//   node plugins.ts table <out.c> <plugin>:<object>[,<object>...] ...
//       Writes the table staticdl.c serves dlopen and dlsym from: for each plugin, every symbol renamed
//       ossys_<plugin>_<name> that its objects define, by its original name. A function is declared with the
//       C types of its WebAssembly signature, so that the reference matches the definition at the link.
//
// Part of OSSys (GPL-2.0-or-later). Nothing of Geany's is read but the objects compiled from it.
import { readFileSync, writeFileSync } from "node:fs";

type Sym = { kind: "function" | "data"; name: string; params?: number[]; results?: number[] };

/** The defined, non-local function and data symbols of a relocatable WebAssembly object, with functions' signatures. */
function symbols(path: string): Sym[] {
  const b = readFileSync(path);
  if (b.readUInt32LE(0) !== 0x6d736100) throw new Error(`${path}: not WebAssembly`);
  let at = 8;
  const uleb = (): number => {
    let r = 0, shift = 0, byte: number;
    do { byte = b[at++]!; r += (byte & 0x7f) * 2 ** shift; shift += 7; } while (byte & 0x80);
    return r;
  };
  const name = (): string => { const n = uleb(); const s = b.toString("utf8", at, at + n); at += n; return s; };
  const types: { params: number[]; results: number[] }[] = [];
  const funcTypes: number[] = []; // type of every function, imported ones first
  const syms: Sym[] = [];
  while (at < b.length) {
    const id = b[at++]!, size = uleb(), end = at + size;
    if (id === 1) {
      for (let n = uleb(); n > 0; n--) {
        if (b[at++] !== 0x60) throw new Error(`${path}: a type that is not a function's`);
        const params = Array.from({ length: uleb() }, () => b[at++]!);
        const results = Array.from({ length: uleb() }, () => b[at++]!);
        types.push({ params, results });
      }
    } else if (id === 2) {
      for (let n = uleb(); n > 0; n--) {
        name(); name();
        const kind = b[at++]!;
        if (kind === 0) funcTypes.push(uleb());
        else if (kind === 1) { at++; const flags = uleb(); uleb(); if (flags & 1) uleb(); } // table
        else if (kind === 2) { const flags = uleb(); uleb(); if (flags & 1) uleb(); } // memory
        else if (kind === 3) { at += 2; } // global: type, mutability
        else if (kind === 4) { at++; uleb(); } // tag
        else throw new Error(`${path}: an import of kind ${kind}`);
      }
    } else if (id === 3) {
      for (let n = uleb(); n > 0; n--) funcTypes.push(uleb());
    } else if (id === 0) {
      const section = name();
      if (section === "linking") {
        uleb(); // version
        while (at < end) {
          const sub = b[at++]!, subSize = uleb(), subEnd = at + subSize;
          if (sub === 8) {
            for (let n = uleb(); n > 0; n--) {
              const kind = b[at++]!, flags = uleb();
              const undef = (flags & 0x10) !== 0, local = (flags & 2) !== 0;
              if (kind === 0 || kind === 2 || kind === 4 || kind === 5) {
                const index = uleb();
                const named = !undef || (flags & 0x40) !== 0;
                const n2 = named ? name() : "";
                if (kind === 0 && !undef && !local) {
                  const t = types[funcTypes[index]!]!;
                  syms.push({ kind: "function", name: n2, params: t.params, results: t.results });
                }
              } else if (kind === 1) {
                const n2 = name();
                if (!undef) { uleb(); uleb(); uleb(); }
                if (!undef && !local) syms.push({ kind: "data", name: n2 });
              } else if (kind === 3) uleb();
              else throw new Error(`${path}: a symbol of kind ${kind}`);
            }
          }
          at = subEnd;
        }
      }
    }
    at = end;
  }
  return syms;
}

const C: Record<number, string> = { 0x7f: "int", 0x7e: "long long", 0x7d: "float", 0x7c: "double" };
const [command, ...rest] = process.argv.slice(2);
if (command === "names") {
  const all = new Set<string>();
  for (const o of rest) for (const s of symbols(o)) all.add(s.name);
  process.stdout.write([...all].sort().map((n) => `${n}\n`).join(""));
} else if (command === "table" && rest.length >= 1) {
  const [out, ...plugins] = rest;
  const lines = [
    "/* Written by components/ossys-gtk-apps/ports/geany/plugins.ts: the plugins compiled into the program, for staticdl.c. */",
    "struct ossys_plugin_symbol { const char *name; void *address; };",
    "struct ossys_plugin { const char *name; const struct ossys_plugin_symbol *symbols; };",
  ];
  const entries: string[] = [];
  for (const spec of plugins) {
    const [plugin, objects] = spec.split(":") as [string, string];
    const prefix = `ossys_${plugin.replace(/[^A-Za-z0-9_]/g, "_")}_`;
    const seen = new Map<string, Sym>();
    for (const o of objects.split(",")) for (const s of symbols(o)) if (s.name.startsWith(prefix)) seen.set(s.name, s);
    const list = [...seen.values()].sort((a, c) => a.name.localeCompare(c.name));
    for (const s of list) {
      if (s.kind === "data") lines.push(`extern char ${s.name};`);
      else {
        const ret = s.results!.length ? C[s.results![0]!] : "void";
        const params = s.params!.length ? s.params!.map((p) => C[p]).join(", ") : "void";
        if (!ret || params.includes("undefined") || s.results!.length > 1) throw new Error(`${s.name}: a signature C cannot declare`);
        lines.push(`extern ${ret} ${s.name}(${params});`);
      }
    }
    const v = `${prefix}symbols`;
    lines.push(`static const struct ossys_plugin_symbol ${v}[] = {`);
    for (const s of list) lines.push(`  { "${s.name.slice(prefix.length)}", (void *)&${s.name} },`);
    lines.push("  { 0, 0 }", "};");
    entries.push(`  { "${plugin}", ${v} },`);
  }
  lines.push("const struct ossys_plugin ossys_plugins[] = {", ...entries, "  { 0, 0 }", "};", "");
  writeFileSync(out!, lines.join("\n"));
} else {
  console.error("usage: plugins.ts names <object>... | table <out.c> <plugin>:<object>[,<object>...] ...");
  process.exit(2);
}
