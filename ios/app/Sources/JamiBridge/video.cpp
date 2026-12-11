// The iPhone's camera in calls. On iOS libjami does not open cameras: the app adds one
// (addVideoDevice: its format, size and rate), libjami asks for it with StartCapture and
// StopCapture, and the app hands it each picture (getNewFrame, then publishFrame), as
// Jami's iOS app does. The other side's pictures come out of the shim's sinks
// (attachSink, copper_jami_sink_frame).
#include <TargetConditionals.h>

#include "jami_bridge.h"

#include <jami.h>
#include <videomanager_interface.h>

extern "C" {
#include <libavutil/frame.h>
#include <libavutil/pixfmt.h>
}

#include <cstring>
#include <map>
#include <memory>
#include <string>
#include <vector>

static copper_camera_cb g_camera_cb = nullptr;
static void *g_camera_user = nullptr;

extern "C" void copper_ios_camera(copper_camera_cb cb, void *user) {
    g_camera_cb = cb;
    g_camera_user = user;
    using namespace libjami;
    std::map<std::string, std::shared_ptr<CallbackWrapperBase>> h;
    h.insert(exportable_callback<VideoSignal::StartCapture>([](const std::string &device) {
        if (g_camera_cb) g_camera_cb(device.c_str(), true, g_camera_user);
    }));
    h.insert(exportable_callback<VideoSignal::StopCapture>([](const std::string &device) {
        if (g_camera_cb) g_camera_cb(device.c_str(), false, g_camera_user);
    }));
    registerSignalHandlers(h);
}

extern "C" void copper_ios_add_camera(const char *name, int width, int height, int rate) {
    std::vector<std::map<std::string, std::string>> info {{
        {"format", "BGRA"},
        {"width", std::to_string(width)},
        {"height", std::to_string(height)},
        {"rate", std::to_string(rate)},
    }};
    libjami::addVideoDevice(name, info);
    libjami::setDefaultDevice(name);
}

extern "C" int copper_ios_camera_frame(const char *device, const uint8_t *bgra, size_t stride, int width, int height) {
    auto *frame = libjami::getNewFrame(device);
    if (!frame) return -1;
    frame->reserve(AV_PIX_FMT_BGRA, width, height);
    AVFrame *f = frame->pointer();
    if (!f || !f->data[0]) return -2;
    size_t row = (size_t) width * 4;
    for (int y = 0; y < height; ++y)
        std::memcpy(f->data[0] + (size_t) f->linesize[0] * y, bgra + stride * y, row);
    libjami::publishFrame(device);
    return 0;
}
