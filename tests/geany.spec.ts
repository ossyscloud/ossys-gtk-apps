import { spawn, type ChildProcess } from "node:child_process";
import { existsSync } from "node:fs";
import { createServer, type Server, type Socket } from "node:net";
import { expect, test, type Locator, type Page } from "@playwright/test";
import { boot, openTerminal, repo, textOf } from "@ossys/test-kit/e2e";
import { FakeDropbox } from "@ossys/test-kit/dropbox";

// The GTK applications on the X server on the desktop (components/ossys-lgpl/ports/gtk3/NOTES.md): Geany, Mousepad,
// Gnumeric, AbiWord, Claws Mail and HexChat, each from Apps, each skipped when the image does not have it. Moved from the
// base's tests/e2e/geany.spec.ts with the split; GTK's own window, its menus and its print dialog are
// ossys-lgpl's (components/ossys-lgpl/tests/gtk.spec.ts).

/** A command in the Terminal, which first takes the keyboard back (an X window that opens takes it). */
// (Ended by a mark of its own, which the shell prints as it is not typed: the same command typed again and again, once
// the terminal scrolls, cannot be told from the last time it was typed by what is on the screen, and its answer was
// once read before it came.)
let shCount = 0;
async function sh(page: Page, win: Locator, line: string, timeout = 30_000): Promise<string> {
  await win.locator(".titlebar .title").click();
  const n = ++shCount, typed = `@$((6*7))@${n}`, printed = `@42@${n}`;
  const text = textOf(win);
  await expect(text).toHaveText(/\$ ?$/, { timeout });
  // (After a command put in the background, "&" already ends it: "&;" would be an error.)
  await page.keyboard.type(`${line}${/&\s*$/.test(line) ? " " : "; "}echo ${typed}`);
  await page.keyboard.press("Enter");
  const squash = (s: string) => s.replace(/\s+/g, "");
  let now = "";
  await expect(async () => {
    now = (await text.textContent()) ?? "";
    // (The mark, then the next prompt.)
    expect(squash(now)).toMatch(new RegExp(`${printed}[^$]{0,60}\\$$`));
  }).toPass({ timeout });
  const end = now.lastIndexOf(printed), from = now.lastIndexOf(typed, end);
  return from < 0 ? now.slice(0, end) : now.slice(from + typed.length, end).replace(/^\r?\n/, "");
}

/** Drags a window by its title bar to a place on the desktop. */
async function moveTo(page: Page, win: Locator, x: number, y: number) {
  const title = (await win.locator(".titlebar .title").boundingBox())!;
  await page.mouse.move(title.x + 30, title.y + 10);
  await page.mouse.down();
  await page.mouse.move(x + 30, y + 10, { steps: 4 });
  await page.mouse.up();
}

/** The pixels of a canvas region, as numbers 0xRRGGBB. */
const rgb = (canvas: Locator, x: number, y: number, w: number, h: number) =>
  canvas.evaluate((c, r) => {
    const d = (c as HTMLCanvasElement).getContext("2d")!.getImageData(r.x, r.y, r.w, r.h).data;
    const out: number[] = [];
    for (let i = 0; i < d.length; i += 4) out.push((d[i]! << 16) | (d[i + 1]! << 8) | d[i + 2]!);
    return out;
  }, { x, y, w, h });
/** How many pixels are coloured (not grey: a channel differs from the others by more than 60). */
const coloured = (px: number[]) => px.filter((p) => {
  const r = p >> 16, g = (p >> 8) & 255, b = p & 255;
  return Math.max(r, g, b) - Math.min(r, g, b) > 60;
}).length;

test("Geany from Apps ▸ Programming: its window, typing, Save As, a C file coloured, Build ▸ Compile", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Programming/!Geany/geany' && echo yes || echo no")).includes("yes"), "no Geany in the image");
  await sh(page, term, "printf '#include <stdio.h>\\nint main(void) { printf(\"hi\\\\n\"); return 0; }\\n' > /home/hello.c; rm -f /home/hello.o /home/note.txt");

  // Started as a user would: Apps, Programming, a double-click on !Geany.
  const t0 = Date.now();
  await page.locator('#iconbar .icon[data-icon-name="Apps"]').click();
  const viewer = (path: string) => page.locator(`.window[data-kind="icons"][data-help="${path}"]`);
  const item = (win: Locator, name: string) => win.locator(".item").filter({ has: page.locator("span", { hasText: new RegExp(`^${name}$`) }) });
  await item(viewer("/apps"), "Programming").dblclick();
  await item(viewer("/apps/Programming"), "!Geany").dblclick();
  const geany = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("Geany$")') });
  await expect(geany).toBeVisible({ timeout: 180_000 });
  const canvas = geany.locator("canvas");
  for (const v of [viewer("/apps/Programming"), viewer("/apps")]) await v.locator(".titlebar .close").click();
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(30);
  console.log(`Geany: window drawn ${Date.now() - t0} ms after the double-click, ${size[0]}x${size[1]}`);
  await page.screenshot({ path: test.info().outputPath("geany-1-open.png") });

  // Typing into the new document: the editor's pixels change.
  const box = (await canvas.boundingBox())!;
  const editor = { x: 300, y: 120, w: 540, h: 280 };
  const blank = await rgb(canvas, editor.x, editor.y, editor.w, editor.h);
  await page.mouse.click(box.x + editor.x + 100, box.y + editor.y + 60);
  await page.keyboard.type("hello from geany");
  await expect.poll(async () => JSON.stringify(await rgb(canvas, editor.x, editor.y, editor.w, editor.h)) !== JSON.stringify(blank), { timeout: 30_000 }).toBe(true);
  const plain = coloured(await rgb(canvas, editor.x, editor.y, editor.w, editor.h));

  // File ▸ Save As (Ctrl+Shift+S): GTK's file chooser, a window of its own; a whole path typed as the name.
  await page.keyboard.press("Control+Shift+KeyS");
  const chooser = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Save File")') });
  await expect(chooser).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  await page.keyboard.press("Control+KeyA");
  await page.keyboard.type("/home/note.txt");
  await page.screenshot({ path: test.info().outputPath("geany-2-save.png") });
  await page.keyboard.press("Enter");
  // (Mousepad's chooser takes no Return in its name: its Save button, at the foot of its window.)
  await page.waitForTimeout(3000);
  if (await chooser.count()) {
    const box = (await chooser.locator("canvas").boundingBox())!;
    await page.mouse.click(box.x + box.width - 50, box.y + box.height - 24);
  }
  await expect(chooser).toHaveCount(0, { timeout: 30_000 });
  await expect.poll(() => sh(page, term, "cat /home/note.txt"), { timeout: 30_000 }).toBe("hello from geany\n");

  // File ▸ Open (Ctrl+O) of a C file: Scintilla's C lexer colours it.
  await geany.locator(".titlebar .title").click();
  await page.keyboard.press("Control+KeyO");
  const opener = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Open File")') });
  await expect(opener).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  await page.keyboard.type("/home/hello.c");
  await page.waitForTimeout(500);
  await page.keyboard.press("Enter");
  await expect(opener).toHaveCount(0, { timeout: 30_000 });
  await expect(geany.locator(".title")).toHaveText(/hello\.c/, { timeout: 30_000 });
  await expect.poll(async () => coloured(await rgb(canvas, editor.x, editor.y, editor.w, editor.h)), { timeout: 30_000 }).toBeGreaterThan(plain + 100);
  await page.screenshot({ path: test.info().outputPath("geany-2-c.png") });

  // Build ▸ Compile (F8) runs clang on it, in its directory, where the compiler is in the image.
  if ((await sh(page, term, "test -x /usr/bin/clang && echo yes || echo no")).includes("yes")) {
    await geany.locator(".titlebar .title").click();
    await page.keyboard.press("F8");
    await expect.poll(() => sh(page, term, "test -s /home/hello.o && echo built || echo not yet"), { timeout: 300_000, intervals: [5_000] }).toBe("built\n").catch(async (e) => { await page.screenshot({ path: test.info().outputPath("rebuilt.png") }); throw e; });
    await page.screenshot({ path: test.info().outputPath("geany-3-compiled.png") });
  } else console.log("no clang in the image: Build ▸ Compile not tried");
});

test("Geany's plugins, compiled in: those enabled load, the Plugin Manager lists them all, and enabling one loads it", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Programming/!Geany/geany' && echo yes || echo no")).includes("yes"), "no Geany in the image");
  const dir = "/apps/Programming/!Geany/lib/geany";
  await sh(page, term, `mkdir -p /home/.config/geany && printf '[plugins]\\nload_plugins=true\\nactive_plugins=${dir}/lineoperations.so;${dir}/treebrowser.so;\\n' > /home/.config/geany/geany.conf`);
  // (-v, and GLib's debug messages for Geany: it says which plugins it loaded, in the system log: logread.)
  await sh(page, term, "G_MESSAGES_DEBUG=Geany '/apps/Programming/!Geany/!Run' -v &");
  const geany = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("Geany$")') });
  await expect(geany).toBeVisible({ timeout: 180_000 });
  await expect.poll(() => sh(page, term, "logread | grep -c 'Geany.*Loaded: '"), { timeout: 60_000 }).toBe("2\n");
  expect(await sh(page, term, "echo -n '>'; logread | grep -o 'Loaded: .*' | sed 's/.*(//' | sort | paste -sd ' '")).toContain(">Line Operations) TreeBrowser)");

  // Tools, Plugin Manager, from the keyboard.
  await geany.locator(".titlebar .title").click();
  await page.keyboard.press("Alt+KeyT");
  await page.waitForTimeout(1000);
  await page.keyboard.press("KeyP");
  const manager = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Plugins")') });
  await expect(manager).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(2000);
  // Every plugin was looked at to list it (each is opened through the program's own dlopen); none failed.
  expect(await sh(page, term, "logread | grep -c -i -E \"can't load|not a plugin|no such symbol\"")).toBe("0\n");
  await page.screenshot({ path: test.info().outputPath("plugin-manager.png") });
  // The first is Addons: ticking it loads it.
  const list = (await manager.locator("canvas").boundingBox())!;
  await page.mouse.click(list.x + 38, list.y + 92);
  await expect.poll(() => sh(page, term, "logread | grep -c 'Loaded: .*(Addons)'"), { timeout: 30_000 }).toBe("1\n");
  await manager.locator(".titlebar .title").click();
  await page.keyboard.press("Escape");
  await expect(manager).toHaveCount(0, { timeout: 20_000 });
});

/** Opens an application in /apps/<dir> as a user would: Apps, the directory, a double-click. */
async function openApp(page: Page, dir: string, app: string) {
  await page.locator('#iconbar .icon[data-icon-name="Apps"]').click();
  const viewer = (path: string) => page.locator(`.window[data-kind="icons"][data-help="${path}"]`);
  const item = (win: Locator, name: string) => win.locator(".item").filter({ has: page.locator("span", { hasText: new RegExp(`^${name}$`) }) });
  await item(viewer("/apps"), dir).dblclick();
  await item(viewer(`/apps/${dir}`), app).dblclick();
  return async () => { for (const v of [viewer(`/apps/${dir}`), viewer("/apps")]) await v.locator(".titlebar .close").click(); };
}

test("Mousepad from Apps ▸ Programming: its window, typing, Save As", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Programming/!Mousepad/mousepad' && echo yes || echo no")).includes("yes"), "no Mousepad in the image");
  await sh(page, term, "rm -f /home/pad.txt");
  const t0 = Date.now();
  const closeViewers = await openApp(page, "Programming", "!Mousepad");
  const pad = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("Mousepad$")') });
  await expect(pad).toBeVisible({ timeout: 180_000 }).catch(async (e) => {
    console.log(await sh(page, term, "logread -e Mousepad | tail -20"));
    throw e;
  });
  await closeViewers();
  const canvas = pad.locator("canvas");
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(20);
  console.log(`Mousepad: window drawn ${Date.now() - t0} ms after the double-click, ${size[0]}x${size[1]}`);

  // Typing into the document: the text area's pixels change.
  const box = (await canvas.boundingBox())!;
  // (The text begins under the menu bar, at the top left.)
  const text = { x: 4, y: 32, w: 400, h: 60 };
  const blank = await rgb(canvas, text.x, text.y, text.w, text.h);
  await page.mouse.click(box.x + text.x + 100, box.y + text.y + 100);
  await page.keyboard.type("hello from mousepad ");
  await expect.poll(async () => JSON.stringify(await rgb(canvas, text.x, text.y, text.w, text.h)) !== JSON.stringify(blank), { timeout: 30_000 }).toBe(true);
  // Spell checking (its gspell plugin, on): "mousepad" is no word of the dictionary, and is underlined in red.
  const reds = async () => (await rgb(canvas, text.x, text.y, text.w, text.h)).filter((p) => p >> 16 > 180 && ((p >> 8) & 255) < 90 && (p & 255) < 90).length;
  await expect.poll(reds, { timeout: 30_000 }).toBeGreaterThan(10);

  // Save As (Ctrl+Shift+S): GTK's file chooser; a whole path typed as the name.
  await page.keyboard.press("Control+Shift+KeyS");
  const chooser = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Save As")') });
  await expect(chooser).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  await page.keyboard.press("Control+KeyA");
  await page.keyboard.type("/home/pad.txt");
  await page.keyboard.press("Enter");
  // (Mousepad's chooser takes no Return in its name: its Save button, at the foot of its window.)
  await page.waitForTimeout(3000);
  if (await chooser.count()) {
    const box = (await chooser.locator("canvas").boundingBox())!;
    await page.mouse.click(box.x + box.width - 50, box.y + box.height - 24);
  }
  await expect(chooser).toHaveCount(0, { timeout: 30_000 });
  await expect.poll(() => sh(page, term, "cat /home/pad.txt; echo"), { timeout: 30_000 }).toMatch(/^hello from mousepad ?\n?\n$/);
  await expect(pad.locator(".title")).toHaveText(/pad\.txt/, { timeout: 30_000 });
  await page.screenshot({ path: test.info().outputPath("mousepad.png") });
});

test("Gnumeric from Apps ▸ Office: a typed formula computes, its value is copied out, and Save As writes the sheet", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Office/!Gnumeric/gnumeric' && echo yes || echo no")).includes("yes"), "no Gnumeric in the image");
  await sh(page, term, "rm -f /home/sheet.gnumeric /home/sheet.csv");

  // Started as a user would: Apps, Office, a double-click on !Gnumeric.
  const t0 = Date.now();
  await page.locator('#iconbar .icon[data-icon-name="Apps"]').click();
  const viewer = (path: string) => page.locator(`.window[data-kind="icons"][data-help="${path}"]`);
  const item = (win: Locator, name: string) => win.locator(".item").filter({ has: page.locator("span", { hasText: new RegExp(`^${name}$`) }) });
  await item(viewer("/apps"), "Office").dblclick();
  await item(viewer("/apps/Office"), "!Gnumeric").dblclick();
  const gnumeric = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("Gnumeric$")') });
  await expect(gnumeric).toBeVisible({ timeout: 180_000 });
  const canvas = gnumeric.locator("canvas");
  for (const v of [viewer("/apps/Office"), viewer("/apps")]) await v.locator(".titlebar .close").click();
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(30);
  console.log(`Gnumeric: window drawn ${Date.now() - t0} ms after the double-click, ${size[0]}x${size[1]}`);
  // (Out of the Terminal's way: X programs open at the desktop's top left, this one over the Terminal's title.)
  await moveTo(page, gnumeric, 0, 0);
  await page.waitForTimeout(1000);
  await page.screenshot({ path: test.info().outputPath("gnumeric-0-open.png") });

  // A click on A1 (the grid's first cell, below the toolbars and the formula bar), a number, then a formula on it
  // below; the cells' pixels change as they are entered.
  const box = (await canvas.boundingBox())!;
  const before = await rgb(canvas, 0, 0, size[0]!, size[1]!);
  await page.mouse.click(box.x + 88, box.y + 201);
  await page.waitForTimeout(500);
  // (Playwright types "*" as the key Digit8 with no Shift held, and X goes by the key: such characters are typed
  // with Shift pressed, as a user would.)
  const shifted: Record<string, string> = { "*": "Digit8", "+": "Equal", "(": "Digit9", ")": "Digit0" };
  for (const ch of "6\n=A1*7+SUM(1,2)\n") {
    if (ch === "\n") await page.keyboard.press("Enter");
    else if (shifted[ch]) await page.keyboard.press(`Shift+${shifted[ch]}`);
    else if (/[A-Z]/.test(ch)) await page.keyboard.press(`Shift+Key${ch}`);
    else await page.keyboard.type(ch);
  }
  await expect.poll(async () => JSON.stringify(await rgb(canvas, 0, 0, size[0]!, size[1]!)) !== JSON.stringify(before), { timeout: 30_000 }).toBe(true);
  // A2 copied (Ctrl+C): what Gnumeric shows there, its value, reaches the desktop's clipboard through the X server.
  await page.mouse.click(box.x + 88, box.y + 219);
  await page.keyboard.press("Control+KeyC");
  await expect.poll(() => sh(page, term, `python -c "from ossys import wimp; print(wimp.get_clipboard().strip())"`), { timeout: 60_000 }).toBe("45\n");
  await page.screenshot({ path: test.info().outputPath("gnumeric-1-typed.png") });

  // File ▸ Save As (Ctrl+Shift+S): GTK's file chooser, a window of its own; a whole path typed in its Name field.
  await gnumeric.locator(".titlebar .title").click();
  await page.keyboard.press("Control+Shift+KeyS");
  const chooser = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator(".title", { hasText: /^Save the current workbook as$/ }) });
  await expect(chooser).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  const named = (await chooser.locator("canvas").boundingBox())!;
  await page.mouse.click(named.x + 500, named.y + 26);
  await page.keyboard.press("Control+KeyA");
  await page.keyboard.type("/home/sheet.gnumeric");
  await page.keyboard.press("Enter");
  // (Mousepad's chooser takes no Return in its name: its Save button, at the foot of its window.)
  await page.waitForTimeout(3000);
  if (await chooser.count()) {
    const box = (await chooser.locator("canvas").boundingBox())!;
    await page.mouse.click(box.x + box.width - 50, box.y + box.height - 24);
  }
  await expect(chooser).toHaveCount(0, { timeout: 30_000 });
  // The file holds the number and the formula: ssconvert computes the same.
  await expect.poll(() => sh(page, term, "ssconvert /home/sheet.gnumeric /home/sheet.csv 2>/dev/null; cat /home/sheet.csv"), { timeout: 60_000 }).toBe("6\n45\n");
  await expect(gnumeric.locator(".title")).toHaveText(/sheet\.gnumeric/, { timeout: 30_000 });
});

test("AbiWord opens an RTF file and shows its text; Save As writes .abw", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Office/!AbiWord/abiword' && echo yes || echo no")).includes("yes"), "no AbiWord in the image");
  // (A big red word: its pixels are counted on the page. Below it, in black, two words misspelt.)
  await sh(page, term, String.raw`printf '{\\rtf1\\ansi{\\fonttbl{\\f0 DejaVu Sans;}{\\f1 Calibri;}}{\\colortbl;\\red255\\green0\\blue0;}\\f0\\fs96\\cf1 Hello RTF\\par\\fs48\\cf0 Speling wrold\\par\\f1\\fs22 In Calibri.\\par}\n' > /home/t.rtf; rm -f /home/t.abw`);
  // The Filer has it as AbiWord's type (its !Boot).
  expect(await sh(page, term, "filer types | grep -c 'rtf.*AbiWord'")).toBe("1\n");
  const t0 = Date.now();
  await sh(page, term, "'/apps/Office/!AbiWord/!Run' /home/t.rtf &");
  const abi = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("t\\.rtf")') });
  await expect(abi).toBeVisible({ timeout: 180_000 }).catch(async (e) => {
    console.log(await sh(page, term, "logread -e AbiWord | tail -20"));
    throw e;
  });
  const canvas = abi.locator("canvas");
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  const red = async () => (await rgb(canvas, 0, 0, size[0]!, size[1]!)).filter((p) => p >> 16 > 200 && ((p >> 8) & 255) < 80 && (p & 255) < 80).length;
  await expect.poll(red, { timeout: 60_000 }).toBeGreaterThan(1500);
  console.log(`AbiWord: t.rtf shown ${Date.now() - t0} ms after the command, ${size[0]}x${size[1]}`);
  // Spell checking as it is typed (Enchant): the black words misspelt are underlined in red, a second band of red
  // rows below the red word's.
  const redBands = async () => {
    const p = await rgb(canvas, 0, 0, size[0]!, size[1]!);
    let bands = 0, last = -100;
    for (let y = 0; y < size[1]!; y++) {
      let n = 0;
      for (let x = 0; x < size[0]!; x++) { const v = p[y * size[0]! + x]!; if (v >> 16 > 200 && ((v >> 8) & 255) < 80 && (v & 255) < 80) n++; }
      if (n > 0) { if (y - last > 8) bands++; last = y; }
    }
    return bands;
  };
  await expect.poll(redBands, { timeout: 60_000 }).toBeGreaterThanOrEqual(2);
  await page.screenshot({ path: test.info().outputPath("abiword-rtf.png") });

  // Save As (Ctrl+Shift+S): GTK's file chooser; the name typed with .abw saves AbiWord's own format.
  await abi.locator(".titlebar .title").click();
  await page.keyboard.press("Control+Shift+KeyS");
  const chooser = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-matches("Save")') });
  await expect(chooser).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  await page.keyboard.press("Control+KeyA");
  await page.keyboard.type("/home/t.abw");
  // (The chooser takes a moment to have the name in its field before Return; at once, Return was missed once.)
  await page.waitForTimeout(1500);
  await page.keyboard.press("Enter");
  // (Mousepad's chooser takes no Return in its name: its Save button, at the foot of its window.)
  await page.waitForTimeout(3000);
  if (await chooser.count()) {
    const box = (await chooser.locator("canvas").boundingBox())!;
    await page.mouse.click(box.x + box.width - 50, box.y + box.height - 24);
  }
  await expect(chooser).toHaveCount(0, { timeout: 30_000 });
  await expect.poll(() => sh(page, term, "grep -c 'Hello RTF' /home/t.abw; grep -c '<abiword' /home/t.abw"), { timeout: 60_000 }).toBe("1\n1\n");

  // The OpenDocument and Office Open XML plugins, compiled in: AbiWord's own conversion from the command line.
  await sh(page, term, "cd /home && rm -f t.odt t.docx && '/apps/Office/!AbiWord/abiword' --to=odt t.rtf && '/apps/Office/!AbiWord/abiword' --to=docx t.rtf; cd", 120_000);
  expect(await sh(page, term, "unzip -p /home/t.odt content.xml | grep -c 'Hello RTF'; unzip -p /home/t.docx word/document.xml | grep -c 'Hello RTF'")).toBe("1\n1\n");
  // The .docx names Calibri, which the image has not got: printed, its text is in Carlito, made to Calibri's metrics.
  await sh(page, term, "cd /home && rm -f t.pdf && '/apps/Office/!AbiWord/abiword' --to=pdf t.docx; cd", 120_000);
  expect(await sh(page, term, "unzip -p /home/t.docx word/document.xml | grep -c Calibri; grep -ac Carlito /home/t.pdf")).toMatch(/^[1-9]\d*\n[1-9]\d*\n$/);
});

test("Claws Mail from Apps ▸ Internet: its setup wizard on first start; xdg-open asks before a browser tab; HTML mail drawn by litehtml", async ({ page }) => {
  test.setTimeout(600_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  await boot(page);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  test.skip(!(await sh(page, term, "test -x '/apps/Internet/!ClawsMail/claws-mail' && echo yes || echo no")).includes("yes"), "no Claws Mail in the image");
  await sh(page, term, "rm -rf /home/.claws-mail");
  const t0 = Date.now();
  const closeViewers = await openApp(page, "Internet", "!ClawsMail");
  // (No account yet: Claws opens its setup wizard, a GTK dialog, before its main window.)
  const wizard = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Claws Mail Setup Wizard")') });
  await expect(wizard).toBeVisible({ timeout: 180_000 }).catch(async (e) => {
    console.log(await sh(page, term, "logread -e ClawsMail | tail -20"));
    throw e;
  });
  await closeViewers();
  const canvas = wizard.locator("canvas");
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(20);
  console.log(`Claws Mail: wizard drawn ${Date.now() - t0} ms after the double-click, ${size[0]}x${size[1]}`);
  await page.screenshot({ path: test.info().outputPath("claws-wizard.png") });
  expect(await sh(page, term, "test -d /home/.claws-mail && echo made")).toBe("made\n");

  // Links (and the OAuth2 sign-in page) go to xdg-open: from a program the user did not just act on, the desktop asks
  // first, showing the address; Cancel opens nothing.
  await sh(page, term, "xdg-open 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=x'; echo $?");
  const ask = page.locator(".window.ask-open");
  await expect(ask).toBeVisible({ timeout: 10_000 });
  await expect(ask).toContainText("https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=x");
  await ask.getByRole("button", { name: "Cancel" }).click();
  await expect(ask).toHaveCount(0);
  expect(await sh(page, term, "xdg-open mailto:x@example.com; echo $?")).toMatch(/only http:, https:, irc: and ircs:.*\n1\n$/s);

  // HTML mail is drawn by the litehtml_viewer plugin, compiled in and loaded at start: an account, an MH mailbox and
  // an HTML message in its inbox written here; the message's red block is counted in the main window.
  await sh(page, term, "pkill -9 -f ClawsMail/claws-mail; sleep 1; rm -rf /home/.claws-mail /home/Mail; mkdir -p /home/.claws-mail /home/Mail/inbox /home/Mail/sent /home/Mail/queue /home/Mail/draft /home/Mail/trash");
  await expect(wizard).toHaveCount(0, { timeout: 30_000 });
  await sh(page, term, String.raw`printf '%s\n' '[Account: 1]' 'account_name=t' 'is_default=1' 'name=T' 'address=t@example.com' 'protocol=0' 'receive_server=localhost' 'smtp_server=localhost' > /home/.claws-mail/accountrc`);
  await sh(page, term, String.raw`printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<folderlist config_version="5"><folder type="mh" name="Mailbox" path="Mail" collapsed="0">' '<folderitem type="inbox" name="inbox" path="inbox"/><folderitem type="outbox" name="sent" path="sent"/><folderitem type="queue" name="queue" path="queue"/>' '<folderitem type="draft" name="draft" path="draft"/><folderitem type="trash" name="trash" path="trash"/></folder></folderlist>' > /home/.claws-mail/folderlist.xml`);
  await sh(page, term, String.raw`printf '%s\n' 'From: T <t@example.com>' 'To: t@example.com' 'Subject: HTML' 'MIME-Version: 1.0' 'Content-Type: text/html; charset=utf-8' '' '<html><body><div style="background-color:#e00000;width:360px;height:140px">HTML</div></body></html>' > /home/Mail/inbox/1`);
  await sh(page, term, "'/apps/Internet/!ClawsMail/!Run' --select '#mh/Mailbox/inbox/1' &");
  const main = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator(".title", { hasText: /Claws Mail/ }) });
  await expect(main).toBeVisible({ timeout: 120_000 });
  const mc = main.locator("canvas");
  const red = async () => {
    const [w, h] = await mc.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
    return (await rgb(mc, 0, 0, w!, h!)).filter((p) => p >> 16 > 200 && ((p >> 8) & 255) < 40 && (p & 255) < 40).length;
  };
  await expect.poll(red, { timeout: 60_000 }).toBeGreaterThan(10_000).catch(async (e) => {
    console.log(await sh(page, term, "logread -e ClawsMail | tail -20"));
    throw e;
  });
  await page.screenshot({ path: test.info().outputPath("claws-html.png") });
  await sh(page, term, "pkill -9 -f ClawsMail/claws-mail");
});

/** A small IRC server of the test's own on loopback: registration, a JOIN answered, one message said in the channel
 * by someone else, and every line the client sent kept. */
function ircServer(): Promise<{ server: Server; port: number; heard: string[] }> {
  const heard: string[] = [];
  const server = createServer((c: Socket) => {
    c.on("error", () => {});
    let nick = "*", rest = "";
    const say = (line: string) => c.write(`${line}\r\n`);
    c.on("data", (d) => {
      rest += d.toString("utf8");
      for (let i = rest.indexOf("\n"); i >= 0; i = rest.indexOf("\n")) {
        const line = rest.slice(0, i).replace(/\r$/, "");
        rest = rest.slice(i + 1);
        heard.push(line);
        const [cmd = "", ...args] = line.split(" ");
        if (cmd === "CAP" && args[0] === "LS") say(":irc.test CAP * LS :");
        else if (cmd === "NICK") nick = args[0] ?? nick;
        else if (cmd === "USER") {
          say(`:irc.test 001 ${nick} :Welcome to the test network ${nick}`);
          say(`:irc.test 002 ${nick} :Your host is irc.test`);
          say(`:irc.test 003 ${nick} :This server was created today`);
          say(`:irc.test 004 ${nick} irc.test test-1 io ov`);
          say(`:irc.test 005 ${nick} NETWORK=TestNet CHANTYPES=# PREFIX=(ov)@+ :are supported`);
          say(`:irc.test 422 ${nick} :MOTD File is missing`);
        } else if (cmd === "PING") say(`:irc.test PONG irc.test ${args.join(" ")}`);
        else if (cmd === "JOIN") {
          const chan = (args[0] ?? "#ossys").split(",")[0]!;
          say(`:${nick}!u@ossys JOIN ${chan}`);
          say(`:irc.test 353 ${nick} = ${chan} :${nick} alice`);
          say(`:irc.test 366 ${nick} ${chan} :End of /NAMES list.`);
          say(`:alice!a@test PRIVMSG ${chan} :hello from the test server`);
        }
      }
    });
  });
  return new Promise((r) => server.listen(0, "127.0.0.1", () => r({ server, port: (server.address() as { port: number }).port, heard })));
}

const HELPER = new URL("tools/ossys-netd/ossys-netd.py", repo);

test("HexChat from Apps ▸ Internet: its Network List on first start; through the ossys-netd helper it joins a channel and logs a message said there", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Chromium only");
  test.skip(!existsSync(HELPER), "tools/ossys-netd is not in the tree");
  test.setTimeout(600_000);
  // The real helper on loopback, and the IRC server it reaches.
  const free = createServer();
  await new Promise<void>((r) => free.listen(0, "127.0.0.1", r));
  const port = (free.address() as { port: number }).port;
  await new Promise((r) => free.close(r));
  const token = "playwright-hexchat-token";
  const helper: ChildProcess = spawn("python3", [HELPER.pathname, "--port", String(port)], { env: { ...process.env, OSSYS_NETD_TOKEN: token }, stdio: "ignore" });
  const irc = await ircServer();
  try {
    const options: [string, string][] = [["network.mode", "Relay only"], ["network.relay", `ws://127.0.0.1:${port}/ossys-net/1`], ["network.token", token]];
    await page.addInitScript((o) => { localStorage.setItem("ossys-options", JSON.stringify(o)); }, options);
    await page.setViewportSize({ width: 1600, height: 1000 });
    await boot(page);
    const term = await openTerminal(page);
    await moveTo(page, term, 1000, 600);
    test.skip(!(await sh(page, term, "test -x '/apps/Internet/!HexChat/hexchat' && echo yes || echo no")).includes("yes"), "no HexChat in the image");
    await sh(page, term, "rm -rf /home/.config/hexchat");
    const t0 = Date.now();
    const closeViewers = await openApp(page, "Internet", "!HexChat");
    const list = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator('.title:text-is("Network List - HexChat")') });
    await expect(list).toBeVisible({ timeout: 180_000 }).catch(async (e) => {
      console.log(await sh(page, term, "logread -e HexChat | tail -20"));
      throw e;
    });
    await closeViewers();
    const canvas = list.locator("canvas");
    const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
    await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(20);
    console.log(`HexChat: Network List drawn ${Date.now() - t0} ms after the double-click, ${size[0]}x${size[1]}`);
    await page.screenshot({ path: test.info().outputPath("hexchat-list.png") });

    // Through the helper: HexChat told to connect to the server joins #ossys, and the message said there reaches its log.
    await sh(page, term, "pkill -9 -f HexChat/hexchat; sleep 1; rm -rf /home/.config/hexchat; mkdir -p /home/.config/hexchat");
    await expect(list).toHaveCount(0, { timeout: 30_000 });
    await sh(page, term, String.raw`printf '%s\n' 'irc_logging = 1' 'irc_nick1 = tester' 'gui_slist_skip = 1' > /home/.config/hexchat/hexchat.conf`);
    // (Plain IRC, asked for: HexChat's /server and irc:// addresses are TLS unless -insecure.)
    await sh(page, term, `'/apps/Internet/!HexChat/!Run' --command='servchan -insecure 127.0.0.1 ${irc.port} #ossys' &`);
    const main = page.locator('.window[data-kind="canvas"]').filter({ has: page.locator(".title", { hasText: /HexChat/ }) });
    await expect(main).toBeVisible({ timeout: 120_000 });
    await expect.poll(() => irc.heard.some((l) => /^JOIN #ossys/.test(l)), { timeout: 120_000 }).toBe(true).catch(async (e) => {
      console.log(irc.heard.join("\n"));
      console.log(await sh(page, term, "logread -e HexChat | tail -20"));
      throw e;
    });
    expect(irc.heard.some((l) => /^NICK tester/.test(l))).toBe(true);
    await expect.poll(async () => sh(page, term, "grep -rh 'hello from the test server' /home/.config/hexchat/logs 2>/dev/null | wc -l"), { timeout: 60_000 }).toBe("1\n");
    await page.screenshot({ path: test.info().outputPath("hexchat-channel.png") });
    await sh(page, term, "pkill -9 -f HexChat/hexchat");
  } finally {
    helper.kill();
    await new Promise((r) => irc.server.close(r));
  }
});

// ---- Suspend and Resume (docs/checkpoint.md): Geany and Mousepad are built without Asyncify but at their waits
// (ADR 0099), so a suspend freezes them exactly only there. /home is a stand-in for Dropbox served by the test, which
// outlives a reload, as the base's Suspend test has it.
const DROPBOX_PORT = 4197;

/** Boots with /home in the stand-in for Dropbox, connected, and waits until /home/!Boot has been acted on. */
async function homeInDropbox(page: Page, dropbox: FakeDropbox) {
  const at = `http://localhost:${DROPBOX_PORT}`;
  await page.addInitScript((at) => localStorage.setItem("ossys-storage-dev", JSON.stringify({ appKey: "test-key", authorize: `${at}/oauth2/authorize`, api: at, content: at, home: "dropbox" })), at);
  await boot(page);
  const connect = page.locator(".window.ask-open");
  await expect(connect).toContainText("Connect this browser to it?", { timeout: 30_000 });
  const popup = page.waitForEvent("popup");
  await connect.locator("button", { hasText: "Connect" }).click();
  await popup;
  await expect.poll(() => dropbox.text("/!Boot/Choices/Desktop.json") ?? null, { timeout: 30_000 }).toMatch(/^\{/);
}

/** OSSys ▸ Suspend...: its form, once it says what each task would do. */
async function askSuspend(page: Page): Promise<Locator> {
  await page.locator('#iconbar .icon[data-icon-name="OSSys"]').click({ button: "right", timeout: 30_000 });
  await page.locator('.menu .entry[data-text="Suspend..."]').click({ timeout: 30_000 });
  const form = page.locator('.window[data-kind="form"]').filter({ has: page.locator(".title", { hasText: "Suspend session" }) });
  await expect(form).toContainText("Kept in /home/!Boot/snapshots", { timeout: 60_000 });
  return form;
}

/** Suspends the session as `name`: what Suspend...'s form said of each task, and what the page said was not kept ("" for nothing). */
async function suspend(page: Page, name: string): Promise<{ form: string; lost: string }> {
  const form = await askSuspend(page);
  const said = (await form.textContent()) ?? "";
  await form.locator("input").first().fill(name, { timeout: 30_000 });
  await form.locator("button", { hasText: "Suspend" }).click({ timeout: 30_000 });
  await expect(page.locator("#status")).toHaveText(`Session '${name}' suspended.`, { timeout: 120_000 });
  const lost = page.locator("#sessions .lost");
  return { form: said, lost: (await lost.count()) ? ((await lost.textContent()) ?? "") : "" };
}

/** Reloads, and resumes the session `name` from the chooser once /home is connected again. */
async function resume(page: Page, name: string) {
  await page.reload();
  const chooser = page.locator("#sessions.chooser");
  const entry = chooser.locator(".list li").filter({ has: page.locator(".name", { hasText: new RegExp(`^${name}$`) }) });
  await expect(entry).toHaveCount(1, { timeout: 90_000 });
  await entry.click({ timeout: 30_000 });
  await chooser.locator('.buttons button[data-do="resume"]').click({ timeout: 30_000 });
  await expect(chooser).toHaveCount(0, { timeout: 180_000 });
}

/** A canvas's picture, one pixel in each 3 by 3 (0xRRGGBB), and how many of two pictures' pixels differ (a caret blinks). */
const picture = (canvas: Locator) => canvas.evaluate((c) => {
  const el = c as HTMLCanvasElement, d = el.getContext("2d")!.getImageData(0, 0, el.width, el.height).data, out: number[] = [el.width, el.height];
  for (let y = 0; y < el.height; y += 3) for (let x = 0; x < el.width; x += 3) { const i = (y * el.width + x) * 4; out.push((d[i]! << 16) | (d[i + 1]! << 8) | d[i + 2]!); }
  return out;
});
const differing = (a: number[], b: number[]) => { let n = Math.abs(a.length - b.length); for (let i = 0; i < Math.min(a.length, b.length); i++) if (a[i] !== b[i]) n++; return n; };

const canvasWindow = (page: Page, title: RegExp) => page.locator('.window[data-kind="canvas"]').filter({ has: page.locator(".title", { hasText: title }) });
const terminalWindow = (page: Page) => page.locator('.window[data-kind="terminal"]').filter({ has: page.locator(".title", { hasText: /^Terminal$/ }) }).first();

/** Whether the program `pattern` names (pgrep -f) is the process `pid` again after a resume; if not, what the system said of the resume. */
async function samePid(page: Page, pattern: string, pid: string): Promise<boolean> {
  // (Asked again until the answer is whole: a line typed into the Terminal in the first moments after a resume has been
  // seen to reach its shell cut short, see the Stage 1 report.)
  let now = "";
  await expect.poll(async () => (now = await sh(page, terminalWindow(page), `pgrep -f '${pattern}'`, 10_000).catch(() => "?")), { timeout: 60_000, intervals: [1_000] }).toMatch(/^(\d+\n)*$/);
  if (now !== pid) console.log(`${pattern}: pid ${pid.trim()} before, ${now.trim() || "none"} after; ${await sh(page, terminalWindow(page), "dmesg | grep -i -E 'resum|thaw|again|refus|not kept|busy|trapped|crashed' | tail -8; sleep 1; logread | grep -E 'resumed program' | tail -3")}`);
  return now === pid;
}

/** An application started from Apps ▸ Programming, its window drawn, in a session with /home in the stand-in for Dropbox, the Terminal window behind; its window, canvas and pid. */
async function started(page: Page, dropbox: FakeDropbox, app: "Geany" | "Mousepad") {
  await homeInDropbox(page, dropbox);
  const term = await openTerminal(page);
  await moveTo(page, term, 1000, 600);
  const program = `/apps/Programming/!${app}/${app.toLowerCase()}`;
  test.skip(!(await sh(page, term, `test -x '${program}' && echo yes || echo no`)).includes("yes"), `no ${app} in the image`);
  const closeViewers = await openApp(page, "Programming", `!${app}`);
  const win = canvasWindow(page, new RegExp(`${app}$`));
  await expect(win).toBeVisible({ timeout: 180_000 });
  await closeViewers();
  const canvas = win.locator("canvas");
  const size = await canvas.evaluate((c) => [(c as HTMLCanvasElement).width, (c as HTMLCanvasElement).height]);
  await expect.poll(async () => new Set(await rgb(canvas, 0, 0, size[0]!, size[1]!)).size, { timeout: 60_000 }).toBeGreaterThan(20);
  const pid = await sh(page, term, `pgrep -f '${app}/${app.toLowerCase()}'`);
  expect(pid).toMatch(/^\d+\n$/);
  return { win, canvas, pid };
}

/** "kept" typed into the editor's new document (a click at `at` in its canvas), and the caret put before it. */
async function typeKept(page: Page, win: Locator, at: { x: number; y: number }) {
  const box = (await win.locator("canvas").boundingBox())!;
  await page.mouse.click(box.x + at.x, box.y + at.y);
  await page.keyboard.type("kept");
  await page.keyboard.press("Home");
  await expect(win.locator(".title")).toHaveText(/^\*/, { timeout: 30_000 });
}

/**
 * After a resume: the editor given the keyboard by its title bar, "x" typed at the caret, undone twice and done again
 * twice (`redo` its key), then saved as `path` through its Save As (`saveAs`, the chooser's title); the file is "xkept".
 */
async function typeUndoSave(page: Page, win: Locator, path: string, redo = "Control+KeyY", saveAs = /^Save File$/) {
  await win.locator(".titlebar .title").click();
  await page.keyboard.type("x");
  for (const k of ["Control+KeyZ", "Control+KeyZ", redo, redo]) { await page.keyboard.press(k); await page.waitForTimeout(300); }
  await page.keyboard.press("Control+Shift+KeyS");
  const chooser = canvasWindow(page, saveAs);
  await expect(chooser).toBeVisible({ timeout: 60_000 });
  await page.waitForTimeout(1000);
  await page.keyboard.press("Control+KeyA");
  await page.keyboard.type(path);
  await page.keyboard.press("Enter");
  // (Mousepad's chooser takes no Return in its name: its Save button, at the foot of its window.)
  await page.waitForTimeout(3000);
  if (await chooser.count()) {
    const box = (await chooser.locator("canvas").boundingBox())!;
    await page.mouse.click(box.x + box.width - 50, box.y + box.height - 24);
  }
  await expect(chooser).toHaveCount(0, { timeout: 30_000 }).catch(async (e) => { await page.screenshot({ path: test.info().outputPath("save.png") }); throw e; });
  await expect.poll(() => sh(page, terminalWindow(page), `cat ${path}; echo .`), { timeout: 30_000 }).toMatch(/^xkept\n?\.\n$/).catch(async (e) => { await page.screenshot({ path: test.info().outputPath("saved.png") }); throw e; });
}

/** The window a program opened last (a dialog, a menu), once there is one more than `before`. */
async function opened(page: Page, before: number): Promise<{ win: Locator; title: RegExp }> {
  await expect(page.locator('.window[data-kind="canvas"]')).toHaveCount(before + 1, { timeout: 60_000 });
  const title = (await page.locator('.window[data-kind="canvas"]').last().locator(".title").textContent()) ?? "";
  const exact = new RegExp(`^${title.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}$`);
  return { win: canvasWindow(page, exact), title: exact };
}

// Twenty cycles of the first (OSSYS_SUSPEND_CYCLES=20) to catch a rare miss; two by default. Of Mousepad with
// OSSYS_SUSPEND_APP=Mousepad.
const restApp = process.env.OSSYS_SUSPEND_APP === "Mousepad" ? "Mousepad" : "Geany";
test(`${restApp} suspended at rest with an unsaved document comes back exactly, again and again: its text, caret, undo history and window, the same process, and goes on`, async ({ page }) => {
  const cycles = Number(process.env.OSSYS_SUSPEND_CYCLES ?? 2);
  test.setTimeout(300_000 + cycles * 240_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  const dropbox = new FakeDropbox();
  const server = await dropbox.listen(DROPBOX_PORT);
  try {
    const { win: geany, canvas, pid } = await started(page, dropbox, restApp);
    await typeKept(page, geany, { x: 400, y: 180 });
    await page.waitForTimeout(1000);
    const before = await picture(canvas);
    const outcomes: string[] = [];
    for (let i = 1; i <= cycles; i++) {
      const name = `${restApp} at rest ${i}`;
      const { form, lost } = await suspend(page, name);
      await resume(page, name);
      await expect(geany).toBeVisible({ timeout: 60_000 });
      const same = await samePid(page, `${restApp}/${restApp.toLowerCase()}`, pid);
      outcomes.push(same && new RegExp(`${restApp}: resumes as it is`, "i").test(form) && !lost ? "exact" : `started again (${lost || form})`);
      console.log(`cycle ${i}: ${outcomes.at(-1)}`);
      if (!same) break;
      // (Its picture as it was, once it has the keyboard again: the Terminal had it for the check of its pid.)
      if (i === 1) {
        await geany.locator(".titlebar .title").click();
        await expect.poll(async () => differing(before, await picture(canvas)), { timeout: 30_000 }).toBeLessThan(100);
      }
    }
    console.log(`${restApp} at rest: ${outcomes.filter((o) => o === "exact").length} of ${outcomes.length} cycles exact`);
    expect(outcomes).toEqual(Array(cycles).fill("exact"));
    await typeUndoSave(page, geany, "/home/rest.txt", "Control+KeyY", restApp === "Geany" ? /^Save File$/ : /^Save As$/);
  } finally {
    server.close();
  }
});

test("Geany suspended with a modal dialog open (the question whether to save, the file chooser) comes back with it, its document kept; a menu open is closed by the press on Suspend", async ({ page }) => {
  test.setTimeout(1_200_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  const dropbox = new FakeDropbox();
  const server = await dropbox.listen(DROPBOX_PORT);
  try {
    const { win: geany, pid } = await started(page, dropbox, "Geany");
    await typeKept(page, geany, { x: 400, y: 180 });
    const count = await page.locator('.window[data-kind="canvas"]').count();
    // Each in a dialog's own main loop (gtk_dialog_run) but the menu: Close (Ctrl+W) of the unsaved document asks; Open
    // (Ctrl+O) is GTK's file chooser; the File menu clicked.
    for (const [what, open] of [
      ["the question", async () => { await geany.locator(".titlebar .title").click(); await page.keyboard.press("Control+KeyW"); }],
      ["the file chooser", async () => { await geany.locator(".titlebar .title").click(); await page.keyboard.press("Control+KeyO"); }],
      ["the File menu", async () => { const box = (await geany.locator("canvas").boundingBox())!; await page.mouse.click(box.x + 19, box.y + 12); }],
    ] as const) {
      await open();
      const dialog = await opened(page, count);
      await page.waitForTimeout(2000);
      if (what === "the File menu") {
        // (A menu holds the pointer: the first press elsewhere, here on the form's Suspend, goes to GTK, which closes the
        // menu, as on Linux. Then the form is there to use.)
        const form = await askSuspend(page);
        const at = (await form.locator("button", { hasText: "Suspend" }).boundingBox())!;
        await page.mouse.click(at.x + at.width / 2, at.y + at.height / 2);
        await expect(page.locator('.window[data-kind="canvas"]'), what).toHaveCount(count, { timeout: 30_000 });
        await form.locator("button", { hasText: "Cancel" }).click({ timeout: 30_000 });
        await expect(form).toHaveCount(0, { timeout: 30_000 });
        const { form: said, lost } = await suspend(page, "Geany after its menu");
        expect(said, what).toMatch(/geany: resumes as it is/i);
        expect(lost, what).toBe("");
        await resume(page, "Geany after its menu");
        await expect(geany, what).toBeVisible({ timeout: 60_000 });
        expect(await samePid(page, "Geany/geany", pid), what).toBe(true);
        continue;
      }
      const { form, lost } = await suspend(page, `Geany with ${what}`);
      expect(form, what).toMatch(/geany: resumes as it is/i);
      expect(lost, what).toBe("");
      await resume(page, `Geany with ${what}`);
      await expect(dialog.win, what).toBeVisible({ timeout: 60_000 });
      expect(await samePid(page, "Geany/geany", pid), what).toBe(true);
      // Escape in it: it goes, and the document stays, unsaved.
      await dialog.win.locator(".titlebar .title").click().catch(() => {});
      await page.keyboard.press("Escape");
      await expect(page.locator('.window[data-kind="canvas"]'), what).toHaveCount(count, { timeout: 30_000 });
    }
    await typeUndoSave(page, geany, "/home/asked.txt");
  } finally {
    server.close();
  }
});

test("Geany suspended while it builds (a child with a pipe to it) comes back exactly without the compiler, which is not resumed, and goes on", async ({ page }) => {
  test.setTimeout(900_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  const dropbox = new FakeDropbox();
  const server = await dropbox.listen(DROPBOX_PORT);
  try {
    const { win: geany, pid } = await started(page, dropbox, "Geany");
    test.skip(!(await sh(page, terminalWindow(page), "test -x /usr/bin/clang && echo yes || echo no")).includes("yes"), "no clang in the image");
    // A C file long enough to compile for a while, opened, and Build ▸ Compile (F8).
    await sh(page, terminalWindow(page), String.raw`{ for i in $(seq 1 4000); do printf 'int f%d(int x) { return x * %d + 1; }\n' $i $i; done; echo 'int main(void) { return f4000(3) != 0; }'; } > /home/long.c; rm -f /home/long.o`);
    await geany.locator(".titlebar .title").click();
    await page.keyboard.press("Control+KeyO");
    const chooser = canvasWindow(page, /^Open File$/);
    await expect(chooser).toBeVisible({ timeout: 60_000 });
    await page.waitForTimeout(1000);
    await page.keyboard.type("/home/long.c");
    await page.waitForTimeout(500);
    await page.keyboard.press("Enter");
    await expect(geany.locator(".title")).toHaveText(/long\.c/, { timeout: 30_000 });
    await geany.locator(".titlebar .title").click();
    await page.keyboard.press("F8");
    await expect.poll(() => sh(page, terminalWindow(page), `pgrep -P ${pid.trim()} >/dev/null && echo compiling || echo not`), { timeout: 60_000, intervals: [200] }).toBe("compiling\n").catch(async (e) => { await page.screenshot({ path: test.info().outputPath("build.png") }); throw e; });
    console.log(`children: ${await sh(page, terminalWindow(page), `for c in $(pgrep -P ${pid.trim()}); do cat /proc/$c/cmdline | tr '\\0' ' '; echo; pgrep -a -P $c; done`)}`);
    const { form, lost } = await suspend(page, "Geany building");
    console.log(`building: ${form} / ${lost}`);
    expect(form).toMatch(/geany: resumes as it is/i);
    await resume(page, "Geany building");
    await expect(geany).toBeVisible({ timeout: 60_000 });
    expect(await samePid(page, "Geany/geany", pid)).toBe(true);
    // It goes on: F8 again compiles it to the end.
    await geany.locator(".titlebar .title").click();
    await page.keyboard.press("F8");
    await expect.poll(() => sh(page, terminalWindow(page), "test -s /home/long.o && echo built || echo not yet"), { timeout: 300_000, intervals: [5_000] }).toBe("built\n").catch(async (e) => { await page.screenshot({ path: test.info().outputPath("rebuilt.png") }); throw e; });
  } finally {
    server.close();
  }
});

test("Mousepad suspended at rest, with a modal dialog open (the question whether to save), and with its saved file watched, comes back exactly each time, its document kept", async ({ page }) => {
  test.setTimeout(1_200_000);
  await page.setViewportSize({ width: 1600, height: 1000 });
  const dropbox = new FakeDropbox();
  const server = await dropbox.listen(DROPBOX_PORT);
  try {
    const { win: pad, pid } = await started(page, dropbox, "Mousepad");
    await typeKept(page, pad, { x: 100, y: 100 });
    const count = await page.locator('.window[data-kind="canvas"]').count();
    for (const what of ["nothing", "the question"]) {
      const dialog = what === "nothing" ? null : (await (async () => { await pad.locator(".titlebar .title").click(); await page.keyboard.press("Control+KeyW"); })(), await opened(page, count));
      await page.waitForTimeout(2000);
      const { form, lost } = await suspend(page, `Mousepad with ${what} open`);
      expect(form, what).toMatch(/mousepad: resumes as it is/i);
      expect(lost, what).toBe("");
      await resume(page, `Mousepad with ${what} open`);
      await expect(pad, what).toBeVisible({ timeout: 60_000 });
      expect(await samePid(page, "Mousepad/mousepad", pid), what).toBe(true);
      if (dialog) {
        await expect(dialog.win, what).toBeVisible({ timeout: 60_000 });
        await dialog.win.locator(".titlebar .title").click();
        await page.keyboard.press("Escape");
        await expect(page.locator('.window[data-kind="canvas"]'), what).toHaveCount(count, { timeout: 30_000 });
      }
    }
    await typeUndoSave(page, pad, "/home/pad-kept.txt", "Control+KeyY", /^Save As$/);
    // Saved, its file watched (GIO's monitor, through inotify): suspended again, and the same.
    const { form, lost } = await suspend(page, "Mousepad after saving");
    expect(form).toMatch(/mousepad: resumes as it is/i);
    expect(lost).toBe("");
    await resume(page, "Mousepad after saving");
    await expect(pad).toBeVisible({ timeout: 60_000 });
    expect(await samePid(page, "Mousepad/mousepad", pid)).toBe(true);
    // A program thawed that ends soon after, not by the user's doing: the Filer says how in the log.
    await sh(page, terminalWindow(page), `kill -KILL ${pid.trim()}`);
    await expect.poll(() => sh(page, terminalWindow(page), "logread | grep 'resumed program'"), { timeout: 30_000 }).toMatch(new RegExp(`the resumed program ${pid.trim()} ended [\\d.]+ s after its thaw: killed by signal 9`));
  } finally {
    server.close();
  }
});




