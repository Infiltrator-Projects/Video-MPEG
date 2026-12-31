<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# Video-MPEG

This InfiltratorOS starter demonstrates the **Video v1** ABI for a future MPEG video provider. It exports `infiltratr_video_provider_v1` from `build/sample-video-mpeg.so`. The calling program selects the provider and supplies the input bytes.

**Sample only.** Real MPEG video files are unsupported. This module advertises no filename extensions.

## Try the sample

Run `make check` on Linux with GNU Make, binutils, coreutils, a C11 compiler and a C++20 compiler. The module has no runtime library dependencies. The C test program loads it and checks the returned function table.

The sample record consists of the ASCII string `sample-video-mpeg`, one line feed and two data bytes. Each byte gives the grey level of a 40 ms video frame. The test uses bytes `20 e0` in hexadecimal. Opening a ninth simultaneous reader returns `INFILTRATR_FILE_LIMIT`. Closing a reader frees its slot. Unimplemented optional functions are null.

## Install the sample

Choose either release asset. Both install one file at `/System/Resources/DataTypes/Video/sample-video-mpeg.so`. The Debian package manager tracks the module under `infiltrator-video-mpeg`. Removing it leaves other providers in place.

- For the prebuilt amd64 package, run `sudo dpkg --install ./infiltrator-video-mpeg_0.0.2_amd64.deb`.
- For a local CPU build, run `bash ./video-mpeg-0.0.2-native-installer.run`. It fetches the exact public source commit, builds and tests the module, then installs a native package with the version suffix `+native1`. If build tools are missing, the installer requests them through APT.
- To build without installing or changing system packages, add `--build-only --output ./packages` to the native installer command. The build needs Git, GNU Make, GCC, G++, binutils, coreutils and dpkg.

Use `make release` from a clean, committed amd64 checkout to generate both files in `dist/`. Run `make check-package` to test the native download and both packages in a temporary installation root. Real MPEG file support remains pending.

## Format work

Decode MPEG-1 and MPEG-2 video pictures in presentation order with their timing. Keep the sample identity until real files, invalid inputs and resource limits have been tested. Run `make clean` to remove the temporary build outputs.

The [published ABI](https://github.com/Infiltrator-Projects/Libraries/blob/6c8afb0a16d3aa74ee05d486f06afc63dd8b8ecf/docs/Provider-ABIs-v1.md) and headers come from Libraries 1.19.99. `make check` verifies the bundled headers against `CONTRACT.sha256` and audits the module's imports and exports.

Licensed under [GPL-3.0-or-later](LICENSE).
