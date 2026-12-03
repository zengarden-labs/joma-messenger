// C interface to libjami for Swift (libjami's own headers are C++).
#pragma once
#ifdef __cplusplus
extern "C" {
#endif

const char *joma_jami_version(void);
// libjami::init (no local media, no autoload) and start; 1 on success.
int joma_jami_start(void);

#ifdef __cplusplus
}
#endif
