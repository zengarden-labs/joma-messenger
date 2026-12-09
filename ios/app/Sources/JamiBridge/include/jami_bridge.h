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

// Calls' video. libjami asks for the camera (start) and lets it go (stop) on its threads.
typedef void (*joma_camera_cb)(const char *device, bool start, void *user);
// Call before joma_jami_init.
void joma_ios_camera(joma_camera_cb cb, void *user);
// The camera libjami may ask for, in BGRA pictures of width x height, and the default.
void joma_ios_add_camera(const char *name, int width, int height, int rate);
// One BGRA picture of the camera (rows `stride` bytes apart); 0 when libjami took it.
int joma_ios_camera_frame(const char *device, const uint8_t *bgra, size_t stride, int width, int height);
// The shim's: the latest BGRA picture of a sink (attachSink) when newer than *serial:
// 1 copied, 0 nothing new, -1 dst too small (*width, *height say what is needed).
int joma_jami_sink_frame(const char *id, uint64_t *serial, uint8_t *dst, size_t cap, int *width, int *height);

#ifdef __cplusplus
}
#endif
