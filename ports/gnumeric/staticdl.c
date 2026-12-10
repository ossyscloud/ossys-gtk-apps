/* dlopen, dlsym, dlerror and dlclose for Gnumeric on OSSys, whose plugins and GOffice's are compiled into the
 * program (components/ossys-gtk-apps/ports/goffice/plugins.sh; components/ossys-lgpl/ports/gtk3/NOTES.md, "Static, plugins compiled in").
 * Part of OSSys (GPL-2.0-or-later), linked into the program in place of the C library's, which fail in a program that
 * is not -dynamic. Geany's (components/ossys-gtk-apps/ports/geany/staticdl.c) is the same but for the names: a plugin here is
 * known by its directory and its module file ("fn-math/plugin"), as nineteen of Gnumeric's have the same file.
 *
 * dlopen of a path ending in "/<directory>/<file>.so" (or without the .so) gives that plugin; dlsym finds a
 * symbol of it by the name it has in the plugin's source. dlopen(NULL), the program itself, has no symbols.
 * Nothing is ever unloaded. */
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
  size_t n = strlen(file);
  if (n > 3 && strcmp(file + n - 3, ".so") == 0) n -= 3;
  for (const struct ossys_plugin *p = ossys_plugins; p->name; p++) {
    size_t k = strlen(p->name);
    if (k < n && file[n - k - 1] == '/' && strncmp(file + n - k, p->name, k) == 0) return (void *)p;
  }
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
