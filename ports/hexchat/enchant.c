/* Enchant for HexChat on OSSys (components/ossys-gtk-apps/ports/hexchat/build.sh): the table that ../geany/staticdl.c, this program's
 * dlopen and dlsym, serves it from. Part of OSSys (GPL-2.0-or-later); nothing of HexChat's is in it.
 *
 * HexChat's input box (src/fe-gtk/sexy-spell-entry.c) loads Enchant at run time with g_module_open, trying
 * "libenchant.so.1", "libenchant.so.2" and "libenchant-2.so.2", and finds each function with g_module_symbol. A static
 * program has no libraries to load, so Enchant (with its Hunspell provider: ../enchant) is linked in, and the third name
 * gives this table: the functions it asks for by the names it asks them by. */
#include <enchant.h>

struct ossys_plugin_symbol { const char *name; void *address; };
struct ossys_plugin { const char *name; const struct ossys_plugin_symbol *symbols; };

static const struct ossys_plugin_symbol enchant[] = {
  { "enchant_broker_init", (void *)&enchant_broker_init },
  { "enchant_broker_free", (void *)&enchant_broker_free },
  { "enchant_broker_free_dict", (void *)&enchant_broker_free_dict },
  { "enchant_broker_list_dicts", (void *)&enchant_broker_list_dicts },
  { "enchant_broker_request_dict", (void *)&enchant_broker_request_dict },
  { "enchant_dict_add", (void *)&enchant_dict_add },
  { "enchant_dict_add_to_personal", (void *)&enchant_dict_add },
  { "enchant_dict_add_to_session", (void *)&enchant_dict_add_to_session },
  { "enchant_dict_check", (void *)&enchant_dict_check },
  { "enchant_dict_describe", (void *)&enchant_dict_describe },
  { "enchant_dict_free_string_list", (void *)&enchant_dict_free_string_list },
  { "enchant_dict_free_suggestions", (void *)&enchant_dict_free_string_list },
  { "enchant_dict_store_replacement", (void *)&enchant_dict_store_replacement },
  { "enchant_dict_suggest", (void *)&enchant_dict_suggest },
  { 0, 0 },
};

const struct ossys_plugin ossys_plugins[] = {
  { "libenchant-2.so.2", enchant },
  { 0, 0 },
};
