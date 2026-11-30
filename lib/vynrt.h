// vyn/lib/vynrt.h — Vyn runtime library header.
//
// C5: Precompiled static library (libvynrt) containing the Vyn
// runtime.  User Vyn code never calls libc directly — it goes
// through these __vyn_* symbols, which are the only libc clients
// in the system.  The compiler (codegen) emits `declare` for the
// symbols it references and links libvynrt by default; the linker
// drops unused symbols from the static archive automatically.
//
//   - Allocator  : __vyn_alloc / __vyn_free   (wrap libc malloc/free)
//   - I/O         : __vyn_write_str / __vyn_write_char / __vyn_write_newline
//                   __vyn_fmt_int / __vyn_fmt_float / __vyn_fmt_bool
//   - Panic       : __vyn_panic
//
// Raw I/O uses the CRT _write primitive (POSIX write / Windows
// _write) — never printf — so the call site controls formatting.

#ifndef VYN_LIB_VYNRT_H
#define VYN_LIB_VYNRT_H

#include <stddef.h>   /* size_t */

#ifdef __cplusplus
extern "C" {
#endif

/* ── Allocator ─────────────────────────────────────────────────── */

/* Allocate `n` bytes.  Returns null on failure (like malloc). */
void* __vyn_alloc(unsigned long long n);

/* Free a pointer previously returned by __vyn_alloc.
 * Null is a no-op (unlike libc free). */
void __vyn_free(void* p);

/* ── Raw I/O ───────────────────────────────────────────────────── */

/* Write a NUL-terminated C string to file descriptor `fd`. */
void __vyn_write_str(int fd, const char* s);

/* Write a single character byte to `fd`. */
void __vyn_write_char(int fd, char ch);

/* Write a newline ('\n') to `fd`. */
void __vyn_write_newline(int fd);

/* ── Format helpers ────────────────────────────────────────────── */
/* Each returns a pointer to a NUL-terminated C string in a static
 * scratch buffer (overwritten on the next call).  Callers must
 * consume the result before formatting again.                   */

/* Format a signed 64-bit integer in decimal. */
char* __vyn_fmt_int(long long v);

/* Format a double-precision float. */
char* __vyn_fmt_float(double v);

/* Format a boolean as "true" or "false". */
char* __vyn_fmt_bool(_Bool b);

/* ── Panic ─────────────────────────────────────────────────────── */

/* Print `msg` to stdout and abort the process.  `line` is reserved
 * for future source-location diagnostics. */
void __vyn_panic(const char* msg, int line);

/* ── String operations ─────────────────────────────────────────── */
/* Thin wrappers over libc string functions, exposed to Vyn code
 * (std/string.vyn) so user code never calls libc directly.        */

/* Length of a NUL-terminated C string. */
unsigned long long __vyn_strlen(const char* s);

/* Copy `n` bytes from `src` to `dst`.  The buffers must not overlap. */
void __vyn_memcpy(void* dst, const void* src, unsigned long long n);

/* Fill `n` bytes of `dst` with byte value `c`. */
void __vyn_memset(void* dst, int c, unsigned long long n);

/* Compare two NUL-terminated C strings.  Returns 0 if equal, <0 if
 * a < b, >0 if a > b (lexicographic, like libc strcmp). */
int __vyn_strcmp(const char* a, const char* b);

/* Duplicate a NUL-terminated string: allocate `len+1` bytes via
 * __vyn_alloc, copy `s` into it, return the new buffer.  Returns
 * null if `s` is null or allocation fails. */
char* __vyn_strdup(const char* s);

/* ── Stdin ────────────────────────────────────────────────────── */

/* Read a line from stdin.  Returns a NUL-terminated C string
 * allocated via __vyn_alloc (caller must free).  The newline
 * character is stripped.  Returns null on EOF. */
char* __vyn_read_line(void);

/* ── File I/O ──────────────────────────────────────────────────── */

/* Opaque file handle (wraps FILE*). */
typedef struct __vyn_file __vyn_file;

/* Open a file for reading.  Returns null on failure. */
__vyn_file* __vyn_file_open_read(const char* path);

/* Open a file for writing (truncates).  Returns null on failure. */
__vyn_file* __vyn_file_open_write(const char* path);

/* Close a file handle opened by __vyn_file_open_*.  Null-safe. */
void __vyn_file_close(__vyn_file* f);

/* Read up to `n` bytes from a file into `buf`.  Returns number of
 * bytes read (0 at EOF). */
unsigned long long __vyn_file_read(__vyn_file* f, void* buf,
                                    unsigned long long n);

/* Write `n` bytes from `buf` to a file.  Returns number of bytes
 * written. */
unsigned long long __vyn_file_write(__vyn_file* f, const void* buf,
                                     unsigned long long n);

/* Read an entire file into a buffer allocated via __vyn_alloc.
 * Sets *outLen to the byte count.  Returns null on failure.
 * Caller must free the returned buffer. */
char* __vyn_read_file(const char* path, unsigned long long* outLen);

/* Write `n` bytes to a file (truncates existing).  Returns 0 on
 * success, non-zero on failure. */
int __vyn_write_file(const char* path, const void* buf,
                      unsigned long long n);

/* ── Math (D7) ────────────────────────────────────────────────
 * Thin wrappers around libc math functions.  Declared with __vyn_
 * prefix so Vyn modules can define same-named wrapper functions
 * (e.g. `export double sqrt(double x)`) without infinite recursion. */

double __vyn_sqrt(double x);
double __vyn_sin(double x);
double __vyn_cos(double x);
double __vyn_tan(double x);
double __vyn_pow(double base, double exp);
double __vyn_floor(double x);
double __vyn_ceil(double x);
double __vyn_round(double x);
double __vyn_trunc(double x);
double __vyn_exp(double x);
double __vyn_log(double x);
double __vyn_log2(double x);
double __vyn_log10(double x);
double __vyn_atan(double x);
double __vyn_asin(double x);
double __vyn_acos(double x);
double __vyn_atan2(double y, double x);
double __vyn_fmod(double a, double b);
double __vyn_fabs(double x);

#ifdef __cplusplus
}
#endif

#endif  // VYN_LIB_VYNRT_H
