// What the desktop's shim does not have: the backup's key (crates/joma-backup: Argon2id,
// then ChaCha20-Poly1305, which Swift does with CryptoKit).
#include "jami_bridge.h"

#include <argon2.h>

extern "C" int joma_argon2id(const char *password, size_t password_len, const uint8_t *salt,
                             size_t salt_len, uint32_t t_cost, uint32_t m_kib, uint32_t parallelism,
                             uint8_t *out, size_t out_len) {
    return argon2id_hash_raw(t_cost, m_kib, parallelism, password, password_len, salt, salt_len,
                             out, out_len);
}
