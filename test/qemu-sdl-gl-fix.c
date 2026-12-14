// LD_PRELOAD for QEMU's SDL GL display (ui/sdl2-gl.c, 11.1.3 and master): when the guest switches off a
// secondary output, sdl2_gl_switch frees that console's shader and window, but scanout_disable and redraws still
// call the surface_gl_* functions with it, which abort on assert(gls). Skipping them is safe: switching the
// output back on makes a new window and shader.
#define _GNU_SOURCE
#include <dlfcn.h>

#define SKIP_WITHOUT_SHADER(name, params, args)       \
  void name params {                                  \
    static void (*real) params;                       \
    if (!gls) {                                       \
      return;                                         \
    }                                                 \
    if (!real) {                                      \
      real = (void (*) params)dlsym(RTLD_NEXT, #name); \
    }                                                 \
    real args;                                        \
  }

SKIP_WITHOUT_SHADER(surface_gl_create_texture, (void *gls, void *surface), (gls, surface))
SKIP_WITHOUT_SHADER(surface_gl_update_texture, (void *gls, void *surface, int x, int y, int w, int h),
                    (gls, surface, x, y, w, h))
SKIP_WITHOUT_SHADER(surface_gl_render_texture, (void *gls, void *surface), (gls, surface))
SKIP_WITHOUT_SHADER(surface_gl_setup_viewport, (void *gls, void *surface, int ww, int wh), (gls, surface, ww, wh))
