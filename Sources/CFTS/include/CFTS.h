// Swift's Glibc module does not export <fts.h>; this header does, so the core
// can walk directory trees with fts(3) on Linux as it does on macOS.
#include <sys/types.h>
#include <sys/stat.h>
#include <fts.h>
