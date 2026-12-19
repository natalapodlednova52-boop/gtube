#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

static void gtube_load_sibling(const char *self_path, const char *name) {
    char dir[4096];
    char path[4096];

    if (self_path == NULL || name == NULL) {
        return;
    }
    strncpy(dir, self_path, sizeof(dir) - 1);
    dir[sizeof(dir) - 1] = '\0';

    char *slash = strrchr(dir, '/');
    if (slash != NULL) {
        *slash = '\0';
    }
    snprintf(path, sizeof(path), "%s/%s", dir, name);

    Dl_info info;
    if (dladdr((const void *)&gtube_load_sibling, &info) != 0) {
        /* no-op: dladdr is only used so the linker keeps libSystem linkage */
    }
    dlopen(path, RTLD_NOW | RTLD_GLOBAL);
}

/*
 * gtube eager shim.
 *
 * The YouTube binary has LC_LOAD_DYLIB @rpath/MOD.dylib, so this file must
 * stay dependency-free (no Swift, no UIKit). It loads lazily:
 *   1) MODCore.dylib  - original mod from ttet.ipa (preserved)
 *   2) GTubeTweak.dylib - gtube SwiftUI tweak (Material 3 / Liquid Glass / retro 2021)
 */
__attribute__((constructor))
static void gtube_shim_ctor(void) {
    Dl_info info;
    if (dladdr((const void *)&gtube_shim_ctor, &info) == 0 || info.dli_fname == NULL) {
        return;
    }
    gtube_load_sibling(info.dli_fname, "MODCore.dylib");
    gtube_load_sibling(info.dli_fname, "GTubeTweak.dylib");
}
