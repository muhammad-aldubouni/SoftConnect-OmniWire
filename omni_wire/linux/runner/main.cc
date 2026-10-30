#include "my_application.h"

#include <cstdlib>

int main(int argc, char** argv) {
  // Fix WebKitGTK rendering corruption / CRT-like static noise on Wayland + Intel GPU
  setenv("WEBKIT_DISABLE_COMPOSITING_MODE", "1", 1);
  setenv("WEBKIT_DMABUF_RENDERER_FORCE_SHM", "1", 1);

  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
