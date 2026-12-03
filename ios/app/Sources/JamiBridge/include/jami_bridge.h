// C interface to libjami for Swift. The calls are the desktop's shim
// (crates/joma-jami/shim/jami_shim.cpp, compiled here too): JSON in, JSON out.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Signals: {"s": "<signal>", "a": [args...]}, on libjami's threads.
typedef void (*joma_event_cb)(const char *json, void *user);

// libjami::init(flags), the signal handlers, libjami::start.
bool joma_jami_init(uint16_t flags, joma_event_cb cb, void *user);
void joma_jami_fini(void);
// {"m": "<method>", "a": [args...]} -> {"r": result} or {"e": "error"}; free the result.
char *joma_jami_call(const char *request);
void joma_jami_free(char *s);

// libjami's folders on iOS (GetAppDataPath: files, config, cache) and this device's
// name (GetDeviceName). Call before joma_jami_init.
void joma_ios_paths(const char *files, const char *config, const char *cache, const char *device);

// Argon2id (version 0x13) into out[out_len]; 0 on success (argon2's error code otherwise).
int joma_argon2id(const char *password, size_t password_len, const uint8_t *salt, size_t salt_len,
                  uint32_t t_cost, uint32_t m_kib, uint32_t parallelism, uint8_t *out, size_t out_len);

// A voice message's sound (an .ogg, .opus, .webm, .m4a …) decoded with libjami's FFmpeg
// into a 16-bit PCM .wav at `out`, which iOS plays; 0 on success.
int joma_audio_to_wav(const char *in, const char *out);

#ifdef __cplusplus
}
#endif
