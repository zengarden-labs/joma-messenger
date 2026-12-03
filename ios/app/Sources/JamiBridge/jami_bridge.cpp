#include "jami_bridge.h"

#include <jami/jami.h>

const char *joma_jami_version(void) { return libjami::version(); }

int joma_jami_start(void) {
    auto flags = static_cast<libjami::InitFlag>(libjami::LIBJAMI_FLAG_NO_LOCAL_MEDIA
                                                | libjami::LIBJAMI_FLAG_NO_AUTOLOAD
                                                | libjami::LIBJAMI_FLAG_CONSOLE_LOG);
    if (!libjami::init(flags)) return 0;
    return libjami::start() ? 1 : 0;
}
