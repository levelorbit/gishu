/* Shared ABI of the x64 value runtime and the native host services.
   The regeneration step uses the compiler's freestanding headers only. */
#ifndef HELLFIRE_X64_H
#define HELLFIRE_X64_H

#include <limits.h>
#include "portable.h"

void *malloc(size_t);
void *calloc(size_t, size_t);
void *realloc(void *, size_t);
void free(void *);
void *memcpy(void *, const void *, size_t);
void *memmove(void *, const void *, size_t);
void *memset(void *, int, size_t);
void *memchr(const void *, int, size_t);
int memcmp(const void *, const void *, size_t);
int strcmp(const char *, const char *);
size_t strlen(const char *);
_Noreturn void exit(int);

typedef struct { GiWord refs, kind, length, capacity; } GiHeader;
typedef struct { GiWord value, reference; } GiField;
enum { GI_TEXT, GI_RECORD, GI_INTS, GI_REFS };

static inline GiWord gi_word(const void *p) { return (GiWord)(uintptr_t)p; }
static inline GiHeader *gi_header(GiWord h) { return (GiHeader *)(uintptr_t)h; }
static inline unsigned char *gi_data(GiWord h) { return (unsigned char *)((uintptr_t)h + sizeof(GiHeader)); }
static inline GiWord *gi_words(GiWord h) { return (GiWord *)(void *)gi_data(h); }
static inline GiField *gi_fields(GiWord h) { return (GiField *)(void *)gi_data(h); }
static inline GiWord gi_byte_count(GiWord h) { return gi_header(h)->length; }

/* Accessors borrow their inputs. Concatenation consumes only the prefix. */
int gi_valid_utf8(const unsigned char *, size_t);
GiWord gi_sequence(GiWord, GiWord);
GiWord gi_at(GiWord, GiWord);
GiWord gi_concat(GiWord, GiWord);
GiWord gi_write(int, const void *, size_t);
intptr_t gi_read_stdin(void *, size_t);
_Noreturn void gi_fail(GiWord);
_Noreturn void gi_fault_line(const char *, size_t);
#define gi_fault(reason) gi_fault_line(reason "\n", sizeof(reason "\n") - 1)

/* The compiler and counted trials install an allocator. Only the compiler handles diagnostics. */
typedef struct {
    void *(*alloc)(size_t);
    void *(*zero)(size_t, size_t);
    void *(*resize)(void *, size_t);
    void (*release)(void *);
} GiAllocator;
extern const GiAllocator *gi_allocator;
extern GiWord (*gi_error_handler)(GiWord);
extern int gi_argc;
extern char **gi_argv;

#endif
