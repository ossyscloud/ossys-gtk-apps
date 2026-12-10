/* The plugin compiled into Mousepad on OSSys (components/ossys-gtk-apps/ports/mousepad/build.sh): the table that
 * ../geany/staticdl.c, this program's dlopen and dlsym, serves it from. Part of OSSys (GPL-2.0-or-later); nothing of
 * Mousepad's is in it but the names and types of the two entry points every Mousepad plugin has.
 *
 * Mousepad opens "<plugin directory>/libmousepad-plugin-gspell.so" (g_module_open), which gives the entry below,
 * and finds each entry point by its name. With one plugin compiled in, its names are its own. */
struct ossys_plugin_symbol { const char *name; void *address; };
struct ossys_plugin { const char *name; const struct ossys_plugin_symbol *symbols; };

/* (Declared with the types they are defined with, so that each reference matches its definition at the link.) */
extern void mousepad_plugin_initialize(void *provider);
extern void *mousepad_plugin_get_data(void);

static const struct ossys_plugin_symbol gspell[] = {
  { "mousepad_plugin_initialize", (void *)&mousepad_plugin_initialize },
  { "mousepad_plugin_get_data", (void *)&mousepad_plugin_get_data },
  { 0, 0 },
};

const struct ossys_plugin ossys_plugins[] = {
  { "libmousepad-plugin-gspell", gspell },
  { 0, 0 },
};
