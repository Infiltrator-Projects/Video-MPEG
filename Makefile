# SPDX-License-Identifier: GPL-3.0-or-later
.DEFAULT_GOAL := all
.DELETE_ON_ERROR:
CXX ?= c++
CC ?= cc
OUTPUT := build/sample-video-mpeg.so
HEADERS := $(wildcard include/infiltratr/*.h)
FLAGS := -O2 -Iinclude -Wall -Wextra -Wpedantic -Werror -Wshadow
MODULE_FLAGS := -ffreestanding -fno-builtin -fno-exceptions -fno-rtti -fPIC -fvisibility=hidden \
	-fno-threadsafe-statics -fno-asynchronous-unwind-tables -fno-unwind-tables \
	-fno-stack-protector -nostdlib -shared -Wl,-z,defs,-z,noexecstack,-z,relro,-z,now

.PHONY: all check audit clean
all: audit

build:
	mkdir -p "$@"

$(OUTPUT): provider.cpp $(HEADERS) Makefile | build
	$(CXX) -std=c++20 $(FLAGS) $(MODULE_OPT) $(MODULE_FLAGS) "$<" -o "$@"

build/check: tests/check.c $(HEADERS) Makefile | build
	$(CC) -std=c11 $(FLAGS) "$<" -ldl -o "$@"

audit: $(OUTPUT)
	sha256sum --check CONTRACT.sha256
	LC_ALL=C readelf -d "$<" > build/dynamic.txt
	nm -D --undefined-only "$<" > build/imports.txt
	nm -D --defined-only --format=posix "$<" > build/exports.txt
	@test "$$(awk '{print $$1, $$2}' build/exports.txt)" = 'infiltratr_video_provider_v1 T' || { cat build/exports.txt; exit 1; }
	@test ! -s build/imports.txt || { cat build/imports.txt; exit 1; }
	@if grep -E '\((NEEDED|INIT|FINI|INIT_ARRAY|FINI_ARRAY|PREINIT_ARRAY|TEXTREL|RPATH|RUNPATH)\)' build/dynamic.txt; then exit 1; fi

check: audit build/check
	./build/check "./$(OUTPUT)"

clean:
	rm -rf build

.PHONY: release check-package
release:
	bash packaging/release.sh

check-package: release
	bash tests/check-package.sh
