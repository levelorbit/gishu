/* Only the Hellfire compiler and model engine install these hooks. */
#include "x64.h"

extern GiWord g_gs_tool(void);
extern GiWord g_gs_error(GiWord);
extern void gi_meter_hooks(void);
extern void gi_watch_interrupts(void);
extern void gi_cleanup_temps(void);
extern const unsigned char gi_bundle[];

GiWord g_os_bundle_size(void) {
    uint64_t count;
    memcpy(&count, gi_bundle, sizeof count);
    if (count > INT64_MAX) gi_fault("Overflow");
    return (GiWord)count;
}

GiWord g_os_bundle(GiWord start, GiWord size) {
    if (start < 0 || size < 0 || size > g_os_bundle_size() - start) gi_fault("Bounds");
    GiWord result = gi_sequence(GI_INTS, size);
    for (GiWord i = 0; i < size; ++i) gi_words(result)[i] = gi_bundle[8 + (size_t)start + i];
    return result;
}

static GiWord report_error(GiWord message) {
    gi_cleanup_temps();
    return g_gs_error(message);
}

int main(int argc, char **argv) {
    gi_meter_hooks();
    gi_error_handler = report_error;
    gi_argc = argc;
    gi_argv = argv;
    gi_watch_interrupts();
    int status = (int)g_gs_tool();
    gi_cleanup_temps();
    return status;
}
