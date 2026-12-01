#ifndef WAIMMORTAL_JAILED_HOOK_H
#define WAIMMORTAL_JAILED_HOOK_H

#import <objc/runtime.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

struct waimmortal_rebinding {
    const char *name;
    void *replacement;
    void **replaced;
};

#ifdef WAIMMORTAL_JAILED
void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
int waimmortal_rebind_symbols(struct waimmortal_rebinding rebindings[], size_t rebindings_nel);

#ifdef __cplusplus
}
#endif

#endif
