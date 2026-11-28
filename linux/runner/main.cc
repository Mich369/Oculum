#include "my_application.h"
#include "oculum_update_lock.h"

#include <cstdio>
#include <cstring>

int main(int argc, char** argv) {
  bool probe = false;
  for (int index = 1; index < argc; ++index) {
    if (std::strcmp(argv[index], "--oculum-linux-update-probe") == 0) {
      probe = true;
    }
  }
  if (!oculum::AcquirePortableLaunchLock(probe)) {
    std::fputs("Oculum deve attendere la fine o il ripristino dell’aggiornamento.\n",
               stderr);
    return 75;
  }
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
