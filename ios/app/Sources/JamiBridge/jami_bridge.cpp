// What the desktop's shim does not have.
// - Where libjami keeps its files: on iOS (and Android) it asks the app through the
//   GetAppDataPath signal ("files", "config", "cache") and GetDeviceName; with no answer
//   its paths are empty and nothing is stored. Registered before init (the shim's own
//   handlers replace only theirs).
// - The backup's key (crates/copper-backup: Argon2id, then ChaCha20-Poly1305, which Swift
//   does with CryptoKit).
#include "jami_bridge.h"

#include <argon2.h>
#include <configurationmanager_interface.h>
#include <jami.h>

#include <map>
#include <memory>
#include <string>
#include <vector>

static std::string g_files, g_config, g_cache, g_device;

extern "C" void copper_ios_paths(const char *files, const char *config, const char *cache, const char *device) {
    g_files = files;
    g_config = config;
    g_cache = cache;
    g_device = device;
    using namespace libjami;
    std::map<std::string, std::shared_ptr<CallbackWrapperBase>> h;
    h.insert(exportable_callback<ConfigurationSignal::GetAppDataPath>(
        [](const std::string &name, std::vector<std::string> *ret) {
            if (!ret) return;
            if (name == "files") ret->push_back(g_files);
            else if (name == "config") ret->push_back(g_config);
            else if (name == "cache") ret->push_back(g_cache);
        }));
    h.insert(exportable_callback<ConfigurationSignal::GetDeviceName>([](std::vector<std::string> *ret) {
        if (ret) ret->push_back(g_device);
    }));
    registerSignalHandlers(h);
}

extern "C" int copper_argon2id(const char *password, size_t password_len, const uint8_t *salt,
                             size_t salt_len, uint32_t t_cost, uint32_t m_kib, uint32_t parallelism,
                             uint8_t *out, size_t out_len) {
    return argon2id_hash_raw(t_cost, m_kib, parallelism, password, password_len, salt, salt_len,
                             out, out_len);
}
