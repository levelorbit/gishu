#ifndef HELLFIRE_PORTABLE_H
#define HELLFIRE_PORTABLE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Declare each exported or host function as GiWord g_name(GiWord, ...).
   Int and Bool are immediate. Text, lists and records are reference counted.
   Exports borrow their arguments. Host functions consume their arguments.
   Each returned reference is owned by the caller. */
typedef int64_t GiWord;

GiWord gi_string(const char *utf8, size_t byte_count);
GiWord gi_retain(GiWord object);
GiWord gi_drop(GiWord object);

/* Construct a record or list in declaration order. Append consumes the old
   aggregate and its element. Set reference to 1 for an object, 0 for a scalar. */
GiWord gi_empty(void);
GiWord gi_append(GiWord aggregate, GiWord element, GiWord reference);

/* Accessors borrow their arguments and return borrowed values. Count is the
   byte count for Text. UTF-8 data can contain NUL and has no end sentinel. */
GiWord gi_count(GiWord object);
GiWord gi_get(GiWord aggregate, GiWord index);
const char *gi_utf8(GiWord text);

#ifdef __cplusplus
}
#endif
#endif
