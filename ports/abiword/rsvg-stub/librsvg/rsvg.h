/* A stand-in for librsvg 2's header (components/ossys-gtk-apps/ports/abiword/build.sh): the few declarations AbiWord's SVG
   image class names, for a library (rsvg-stub.c) that reads no SVG. librsvg itself is written in Rust and is not
   ported; AbiWord asks for it only to draw SVG pictures in documents, which then fail to load as a picture in an
   unknown format would. GPL-2.0-or-later, OSSys's own. */
#ifndef OSSYS_RSVG_STUB_H
#define OSSYS_RSVG_STUB_H
#include <glib-object.h>
#include <gdk-pixbuf/gdk-pixbuf.h>
#include <cairo.h>
G_BEGIN_DECLS
typedef struct _RsvgHandle RsvgHandle;
typedef struct { int width, height; gdouble em, ex; } RsvgDimensionData;
RsvgHandle *rsvg_handle_new(void);
gboolean rsvg_handle_write(RsvgHandle *handle, const guchar *buf, gsize count, GError **error);
gboolean rsvg_handle_close(RsvgHandle *handle, GError **error);
void rsvg_handle_get_dimensions(RsvgHandle *handle, RsvgDimensionData *dimension_data);
GdkPixbuf *rsvg_handle_get_pixbuf(RsvgHandle *handle);
gboolean rsvg_handle_render_cairo(RsvgHandle *handle, cairo_t *cr);
G_END_DECLS
#endif
