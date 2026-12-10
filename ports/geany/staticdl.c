/* dlopen, dlsym, dlerror and dlclose for a program with its plugins compiled in (Geany on OSSys:
 * components/ossys-lgpl/ports/gtk3/NOTES.md, "Static, plugins compiled in"). Part of OSSys (GPL-2.0-or-later), linked into
 * the program in place of the C library's, which fail in a program that is not -dynamic.
 *
 * A "library" is a plugin of the table the recipe generates (ossys_plugins, from plugins.ts): dlopen of any
 * path whose last component is "<name>.so" gives that plugin, dlsym finds a symbol of it by the name it has in
 * the plugin's source (the recipe renamed each plugin's globals apart, so that several can be linked into one
 * program). dlopen(NULL), the program itself, has no symbols. Nothing is ever unloaded. */
#include <dlfcn.h>
#include <stddef.h>
#include <string.h>

struct ossys_plugin_symbol { const char *name; void *address; };
struct ossys_plugin { const char *name; const struct ossys_plugin_symbol *symbols; };
extern const struct ossys_plugin ossys_plugins[]; /* ends with { NULL, NULL } */

static const struct ossys_plugin_symbol no_symbols[] = { { NULL, NULL } };
static const struct ossys_plugin self = { "", no_symbols };
static _Thread_local const char *error;
static _Thread_local char message[300];

static void *fail(const char *what, const char *name) {
  size_t n = strlen(what);
  memcpy(message, what, n < sizeof message ? n : sizeof message - 1);
  message[n < sizeof message ? n : sizeof message - 1] = 0;
  strncat(message, name, sizeof message - strlen(message) - 1);
  error = message;
  return NULL;
}

void *dlopen(const char *file, int mode) {
  (void)mode;
  if (!file) return (void *)&self;
  const char *base = strrchr(file, '/');
  base = base ? base + 1 : file;
  size_t n = strlen(base);
  if (n > 3 && strcmp(base + n - 3, ".so") == 0) n -= 3;
  for (const struct ossys_plugin *p = ossys_plugins; p->name; p++)
    if (strlen(p->name) == n && strncmp(p->name, base, n) == 0) return (void *)p;
  return fail("not a plugin compiled into this program: ", file);
}

void *dlsym(void *restrict handle, const char *restrict name) {
  const struct ossys_plugin *p = handle;
  if (!p) return fail("no such handle, looking for ", name);
  for (const struct ossys_plugin_symbol *s = p->symbols; s->name; s++)
    if (strcmp(s->name, name) == 0) return s->address;
  return fail(p == &self ? "the program has no symbol table: " : "no such symbol in the plugin: ", name);
}

char *dlerror(void) {
  const char *e = error;
  error = NULL;
  return (char *)e;
}

int dlclose(void *handle) { (void)handle; return 0; }
