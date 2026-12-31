// SPDX-License-Identifier: GPL-3.0-or-later
#include <infiltratr/file_providers_v1.h>
#include <infiltratr/graphics.h>

namespace {
// Only the test record belongs to this sample. Never claim a real MPEG video file.
constexpr char signature[] = "sample-video-mpeg\n";
constexpr size_t prefix = sizeof signature - 1;

int32_t probe(const InfiltratrFileSourceV1 *source)
{
    if (!source || !source->read_at) return INFILTRATR_FILE_INVALID;
    if (source->size_bytes != prefix + 2) return INFILTRATR_FILE_NO_MATCH;
    char bytes[prefix];
    const auto status = source->read_at(source->context, 0, bytes, prefix);
    if (status != INFILTRATR_FILE_OK) return status;
    for (size_t i = 0; i < prefix; ++i)
        if (bytes[i] != signature[i]) return INFILTRATR_FILE_NO_MATCH;
    return INFILTRATR_FILE_OK;
}

// A bounded pool keeps each open independent without a runtime allocator.
struct Reader {
    bool busy;
    uint8_t data[2];
    unsigned position;
};
Reader readers[8]{};

void close_reader(void *handle)
{
    if (handle) __atomic_clear(&static_cast<Reader *>(handle)->busy, __ATOMIC_RELEASE);
}

int32_t open_reader(const InfiltratrFileSourceV1 *source, void **out, InfiltratrVideoInfoV1 *info)
{
    if (!out) return INFILTRATR_FILE_INVALID;
    *out = nullptr;
    if (!info) return INFILTRATR_FILE_INVALID;
    const auto status = probe(source);
    if (status != INFILTRATR_FILE_OK) return status;
    uint8_t data[2];
    const auto result = source->read_at(source->context, prefix, data, sizeof data);
    if (result != INFILTRATR_FILE_OK) return result;
    for (auto &reader : readers) {
        if (__atomic_test_and_set(&reader.busy, __ATOMIC_ACQUIRE)) continue;
        reader.data[0] = data[0];
        reader.data[1] = data[1];
        reader.position = 0;
        *info = {{1, 1}, 80000, 2, 25, 1};
        *out = &reader;
        return INFILTRATR_FILE_OK;
    }
    return INFILTRATR_FILE_LIMIT;
}

int32_t paint(InfiltratrSurface *surface, uint8_t left, uint8_t right)
{
    if (!surface || !surface->pixels || !surface->width || !surface->height ||
        surface->width > surface->pixel_count / surface->height)
        return INFILTRATR_FILE_INVALID;
    const size_t split = surface->width / 2 + surface->width % 2;
    for (size_t y = 0; y < surface->height; ++y)
        for (size_t x = 0; x < surface->width; ++x) {
            const uint32_t grey = x < split ? left : right;
            surface->pixels[y * surface->width + x] = 0xff000000u | (grey * 0x010101u);
        }
    return INFILTRATR_FILE_OK;
}

int32_t read_frame(void *handle, InfiltratrSurface *surface,
                   uint64_t *start_us, uint64_t *duration_us)
{
    if (!handle || !start_us || !duration_us) return INFILTRATR_FILE_INVALID;
    auto &r = *static_cast<Reader *>(handle);
    if (r.position == 2) return INFILTRATR_FILE_END;
    const uint8_t value = r.data[r.position];
    const auto result = paint(surface, value, value);
    if (result != INFILTRATR_FILE_OK) return result;
    *start_us = r.position * 40000u;
    *duration_us = 40000;
    ++r.position;
    return INFILTRATR_FILE_OK;
}

constexpr InfiltratrVideoProviderV1 make_table()
{
    InfiltratrVideoProviderV1 api{};
    api.struct_size = sizeof api;
    api.abi_version = INFILTRATR_VIDEO_PROVIDER_ABI;
    api.id = "sample-video-mpeg";
    api.name = "MPEG video sample";
    api.extensions = "";
    api.probe = probe;
    api.open = open_reader;
    api.read_frame = read_frame;
    api.close = close_reader;
    return api;
}
constexpr auto table = make_table();
} // namespace

extern "C" __attribute__((visibility("default")))
const InfiltratrVideoProviderV1 *infiltratr_video_provider_v1(void)
{
    return &table;
}
