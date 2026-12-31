/* Only the Hellfire compiler and model engine install these hooks. */
#include "x64.h"

extern GiWord g_gs_tool(void);
extern GiWord g_gs_error(GiWord);
extern void gi_meter_hooks(void);
extern void gi_watch_interrupts(void);
extern void gi_cleanup_temps(void);
extern const unsigned char gi_bundle[];

GiWord g_os_bundle(void) {
    uint64_t count;
    memcpy(&count, gi_bundle, sizeof count);
    if (count > (INT64_MAX - sizeof(GiHeader)) / sizeof(GiWord)) gi_fault("Overflow");
    GiWord result = gi_sequence(GI_INTS, (GiWord)count);
    for (size_t i = 0; i < count; ++i) gi_words(result)[i] = gi_bundle[8 + i];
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
