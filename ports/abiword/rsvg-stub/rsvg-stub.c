/* The stand-in for librsvg (librsvg/rsvg.h beside this file): a handle is a plain GObject that never takes any
   data, so every SVG picture fails to load. GPL-2.0-or-later, OSSys's own. */
#include <string.h>
#include <gio/gio.h>
#include "librsvg/rsvg.h"

RsvgHandle *rsvg_handle_new(void) { return (RsvgHandle *)g_object_new(G_TYPE_OBJECT, NULL); }
gboolean rsvg_handle_write(RsvgHandle *handle, const guchar *buf, gsize count, GError **error) {
  (void)handle; (void)buf; (void)count;
  g_set_error_literal(error, G_IO_ERROR, G_IO_ERROR_NOT_SUPPORTED, "SVG pictures are not supported (no librsvg)");
  return FALSE;
}
gboolean rsvg_handle_close(RsvgHandle *handle, GError **error) { return rsvg_handle_write(handle, NULL, 0, error); }
void rsvg_handle_get_dimensions(RsvgHandle *handle, RsvgDimensionData *d) { (void)handle; memset(d, 0, sizeof *d); }
GdkPixbuf *rsvg_handle_get_pixbuf(RsvgHandle *handle) { (void)handle; return NULL; }
gboolean rsvg_handle_render_cairo(RsvgHandle *handle, cairo_t *cr) { (void)handle; (void)cr; return FALSE; }
