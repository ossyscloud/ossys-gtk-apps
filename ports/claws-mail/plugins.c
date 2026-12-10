/* The plugin compiled into Claws Mail on OSSys (components/ossys-gtk-apps/ports/claws-mail/build.sh): the table that
 * ../geany/staticdl.c, this program's dlopen and dlsym, serves it from. Part of OSSys (GPL-2.0-or-later); nothing of
 * Claws Mail's is in it but the names and types of the entry points every Claws Mail plugin has.
 *
 * g_module_open("<plugindir>/litehtml_viewer.so") gives the entry below, and g_module_symbol finds each entry
 * point by its name. With one plugin compiled in, its names are its own (nothing needed renaming apart). */
struct ossys_plugin_symbol { const char *name; void *address; };
struct ossys_plugin { const char *name; const struct ossys_plugin_symbol *symbols; };

/* (Declared with the types they are defined with, so that each reference matches its definition at the link.) */
extern int plugin_init(char **error);
extern int plugin_done(void);
extern const char *plugin_name(void);
extern const char *plugin_desc(void);
extern const char *plugin_type(void);
extern const char *plugin_licence(void);
extern const char *plugin_version(void);
extern void *plugin_provides(void);

static const struct ossys_plugin_symbol litehtml_viewer[] = {
  { "plugin_init", (void *)&plugin_init },
  { "plugin_done", (void *)&plugin_done },
  { "plugin_name", (void *)&plugin_name },
  { "plugin_desc", (void *)&plugin_desc },
  { "plugin_type", (void *)&plugin_type },
  { "plugin_licence", (void *)&plugin_licence },
  { "plugin_version", (void *)&plugin_version },
  { "plugin_provides", (void *)&plugin_provides },
  { 0, 0 },
};

const struct ossys_plugin ossys_plugins[] = {
  { "litehtml_viewer", litehtml_viewer },
  { 0, 0 },
};
