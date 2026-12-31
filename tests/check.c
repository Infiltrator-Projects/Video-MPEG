// SPDX-License-Identifier: GPL-3.0-or-later
#include <infiltratr/file_providers_v1.h>
#include <infiltratr/graphics.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

#define CHECK(condition) do { if (!(condition)) { \
    fprintf(stderr, "line %d failed: %s\n", __LINE__, #condition); return 1; \
} } while (0)

static const uint8_t record[] = "sample-video-mpeg\n\x20\xe0";

static int32_t read_bytes(void *context, uint64_t offset, void *data, size_t count)
{
    if (!context) return INFILTRATR_FILE_IO_ERROR;
    if (offset >= sizeof record || count > (sizeof record - 1) - offset)
        return INFILTRATR_FILE_LIMIT;
    memcpy(data, (const uint8_t *)context + offset, count);
    return INFILTRATR_FILE_OK;
}

int main(int argc, char **argv)
{
    CHECK(argc == 2);
    void *module = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (!module) { fprintf(stderr, "%s\n", dlerror()); return 1; }
    void *symbol = dlsym(module, INFILTRATR_VIDEO_PROVIDER_SYMBOL);
    InfiltratrVideoProviderEntryV1 entry = NULL;
    CHECK(symbol && sizeof symbol == sizeof entry);
    memcpy(&entry, &symbol, sizeof entry);
    const InfiltratrVideoProviderV1 *api = entry();
    CHECK(api == entry() && infiltratr_video_provider_v1_valid(api));
    CHECK(!strcmp(api->id, "sample-video-mpeg") && !api->extensions[0]);
    CHECK(!api->repair && !api->check);

    uint8_t data[sizeof record];
    memcpy(data, record, sizeof data);
    InfiltratrFileSourceV1 source = {data, sizeof data - 1, read_bytes, NULL};
    CHECK(api->probe(NULL) == INFILTRATR_FILE_INVALID);
    CHECK(api->probe(&source) == INFILTRATR_FILE_OK);
    --source.size_bytes;
    CHECK(api->probe(&source) == INFILTRATR_FILE_NO_MATCH);
    ++source.size_bytes;
    InfiltratrVideoInfoV1 info;
    void *reader = data;
    source.context = NULL;
    CHECK(api->open(&source, &reader, &info) == INFILTRATR_FILE_IO_ERROR && !reader);
    source.context = data;
    data[0] ^= 1;
    CHECK(api->open(&source, &reader, &info) == INFILTRATR_FILE_NO_MATCH && !reader);
    data[0] ^= 1;
    CHECK(api->open(&source, &reader, &info) == INFILTRATR_FILE_OK && reader);
    void *other = NULL;
    CHECK(api->open(&source, &other, &info) == INFILTRATR_FILE_OK && other && reader != other);
    uint32_t pixels[2] = {0};
    InfiltratrSurface surface = {2, 1, 1, pixels};
    CHECK(info.frame_count == 2 && info.duration_us == 80000);
    uint64_t start = 1, duration = 0;
    CHECK(api->read_frame(reader, &surface, &start, &duration) == INFILTRATR_FILE_INVALID);
    surface.pixel_count = 2;
    CHECK(!api->read_frame(reader, &surface, &start, &duration));
    CHECK(!start && duration == 40000 && pixels[0] == 0xff202020u);
    CHECK(!api->read_frame(reader, &surface, &start, &duration));
    CHECK(start == 40000 && duration == 40000 && pixels[1] == 0xffe0e0e0u);
    CHECK(api->read_frame(reader, &surface, &start, &duration) == INFILTRATR_FILE_END);
    CHECK(!api->read_frame(other, &surface, &start, &duration) && !start);
    api->close(other);
    api->close(reader);

    void *batch[9] = {0};
    for (size_t i = 0; i < 8; ++i)
        CHECK(api->open(&source, &batch[i], &info) == INFILTRATR_FILE_OK);
    CHECK(api->open(&source, &batch[8], &info) == INFILTRATR_FILE_LIMIT && !batch[8]);
    for (size_t i = 0; i < 8; ++i) api->close(batch[i]);
    CHECK(api->open(&source, &reader, &info) == INFILTRATR_FILE_OK);
    api->close(reader);
    CHECK(!dlclose(module));
    puts("PASS Video-MPEG using Video v1");
    return 0;
}
