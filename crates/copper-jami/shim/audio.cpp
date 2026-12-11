// Voice messages on the phones: iOS cannot play the desktop's Ogg Opus and neither phone
// gives the level bars, so libjami's FFmpeg (its ogg and matroska demuxers, libopus,
// vorbis, aac, mp3, flac) decodes a voice message into a plain 16-bit .wav. From the
// SwiftUI app (ios/app/Sources/JamiBridge/audio.cpp); built for Android and iOS only.
extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libswresample/swresample.h>
}

#include <cstdio>
#include <cstring>
#include <vector>

namespace {

void put32(std::vector<uint8_t> &b, size_t at, uint32_t v) {
    for (int i = 0; i < 4; i++) b[at + i] = uint8_t(v >> (8 * i));
}

// A 44-byte RIFF header for `bytes` of 16-bit PCM.
std::vector<uint8_t> wav_header(int rate, int channels, uint32_t bytes) {
    std::vector<uint8_t> h(44, 0);
    std::memcpy(&h[0], "RIFF", 4);
    put32(h, 4, 36 + bytes);
    std::memcpy(&h[8], "WAVEfmt ", 8);
    put32(h, 16, 16);
    h[20] = 1;                      // PCM
    h[22] = uint8_t(channels);
    put32(h, 24, uint32_t(rate));
    put32(h, 28, uint32_t(rate * channels * 2));
    h[32] = uint8_t(channels * 2);  // block align
    h[34] = 16;                     // bits
    std::memcpy(&h[36], "data", 4);
    put32(h, 40, bytes);
    return h;
}

struct Decoder {
    AVFormatContext *fmt = nullptr;
    AVCodecContext *ctx = nullptr;
    SwrContext *swr = nullptr;
    AVPacket *pkt = av_packet_alloc();
    AVFrame *frame = av_frame_alloc();
    ~Decoder() {
        swr_free(&swr);
        avcodec_free_context(&ctx);
        avformat_close_input(&fmt);
        av_packet_free(&pkt);
        av_frame_free(&frame);
    }
};

} // namespace

// 0 when `out` was written; a negative step number when not.
extern "C" int copper_audio_to_wav(const char *in, const char *out) {
    Decoder d;
    if (!d.pkt || !d.frame) return -1;
    if (avformat_open_input(&d.fmt, in, nullptr, nullptr) < 0) return -2;
    if (avformat_find_stream_info(d.fmt, nullptr) < 0) return -3;
    const AVCodec *codec = nullptr;
    int stream = av_find_best_stream(d.fmt, AVMEDIA_TYPE_AUDIO, -1, -1, &codec, 0);
    if (stream < 0 || !codec) return -4;
    d.ctx = avcodec_alloc_context3(codec);
    if (!d.ctx || avcodec_parameters_to_context(d.ctx, d.fmt->streams[stream]->codecpar) < 0) return -5;
    if (avcodec_open2(d.ctx, codec, nullptr) < 0) return -6;

    // Mono stays mono, anything else becomes stereo; the rate stays.
    int channels = d.ctx->ch_layout.nb_channels == 1 ? 1 : 2;
    AVChannelLayout layout;
    av_channel_layout_default(&layout, channels);
    int rate = d.ctx->sample_rate > 0 ? d.ctx->sample_rate : 48000;
    if (swr_alloc_set_opts2(&d.swr, &layout, AV_SAMPLE_FMT_S16, rate, &d.ctx->ch_layout,
                            d.ctx->sample_fmt, d.ctx->sample_rate, 0, nullptr) < 0 ||
        swr_init(d.swr) < 0)
        return -7;

    std::vector<uint8_t> pcm;
    auto drain = [&]() {
        while (avcodec_receive_frame(d.ctx, d.frame) == 0) {
            int room = swr_get_out_samples(d.swr, d.frame->nb_samples);
            if (room <= 0) continue;
            size_t at = pcm.size();
            pcm.resize(at + size_t(room) * channels * 2);
            uint8_t *dst = pcm.data() + at;
            int got = swr_convert(d.swr, &dst, room, (const uint8_t **)d.frame->extended_data,
                                  d.frame->nb_samples);
            pcm.resize(at + size_t(got > 0 ? got : 0) * channels * 2);
        }
    };
    while (av_read_frame(d.fmt, d.pkt) >= 0) {
        if (d.pkt->stream_index == stream && avcodec_send_packet(d.ctx, d.pkt) >= 0) drain();
        av_packet_unref(d.pkt);
    }
    avcodec_send_packet(d.ctx, nullptr);
    drain();
    if (pcm.empty()) return -8;

    FILE *f = std::fopen(out, "wb");
    if (!f) return -9;
    auto head = wav_header(rate, channels, uint32_t(pcm.size()));
    bool ok = std::fwrite(head.data(), 1, head.size(), f) == head.size() &&
              std::fwrite(pcm.data(), 1, pcm.size(), f) == pcm.size();
    return std::fclose(f) == 0 && ok ? 0 : -10;
}
