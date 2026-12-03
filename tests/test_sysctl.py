"""Exercise the actual sysctl wrappers with an in-process stand-in for the kernel."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
header = (root / "WAImmortal/WAVersionRuntime.h").read_text()
wrappers = header[header.index("static int waimmortal_writeSysctlString"):]
setup = r"""
#include <assert.h>
#include <errno.h>
#include <string.h>
#include <sys/types.h>
static int gShouldSpoofNetwork = 1;
static int gBuildVersionMIB[] = {1, 2};
static size_t gBuildVersionMIBLen = 2;
static char gNetworkOSBuildCStr[] = "sample";
static int sysctlbyname(const char *key, void *out, size_t *len, void *in, size_t n) { return 51; }
static int sysctl(int *key, unsigned count, void *out, size_t *len, void *in, size_t n) { return 52; }
#define _orig_sysctl sysctl
#define _orig_sysctlbyname sysctlbyname
"""
checks = r"""
int main(void) {
    char buffer[8];
    size_t len = 0;
    memset(buffer, 0x55, sizeof(buffer));
    assert(_new_sysctlbyname("kern.osversion", NULL, &len, NULL, 0) == 0 && len == 7);
    assert(_new_sysctl(gBuildVersionMIB, 2, buffer, &len, NULL, 0) == 0);
    assert(!strcmp(buffer, "sample") && buffer[7] == 0x55);
    len = 3;
    memset(buffer, 0x55, sizeof(buffer));
    assert(_new_sysctlbyname("kern.osversion", buffer, &len, NULL, 0) == -1);
    assert(errno == ENOMEM && len == 3 && !memcmp(buffer, "sam", 3) && buffer[3] == 0x55);
    len = 0;
    assert(_new_sysctl(gBuildVersionMIB, 2, buffer, &len, NULL, 0) == -1 && len == 0);
    assert(_new_sysctlbyname("kern.osversion", buffer, NULL, NULL, 0) == -1 && errno == EFAULT);
    assert(_new_sysctlbyname("kern.osversion", NULL, &len, buffer, 1) == 51);
    assert(_new_sysctl(gBuildVersionMIB, 2, NULL, &len, buffer, 1) == 52);
    assert(_new_sysctlbyname("kern.osproductversion", buffer, &len, NULL, 0) == 51);
    gShouldSpoofNetwork = 0;
    assert(_new_sysctlbyname("kern.osversion", buffer, &len, NULL, 0) == 51);
    assert(_new_sysctl(gBuildVersionMIB, 2, buffer, &len, NULL, 0) == 52);
}
"""
with tempfile.TemporaryDirectory() as tmp:
    source = Path(tmp) / "sysctl.c"
    binary = Path(tmp) / "checks"
    source.write_text(setup + wrappers + checks)
    subprocess.run(["cc", "-std=gnu11", str(source), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
print("Sysctl read, write forwarding, buffer bounds and disabled mode passed")
