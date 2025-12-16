# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a vfox plugin for installing ImageMagick. It compiles ImageMagick from source along with delegate libraries that provide image format support. The plugin is designed for use with mise (`mise plugins link imagemagick-dev ~/Source/vfox-imagemagick`).

## Testing the Plugin

```bash
# Install a specific version (fetches from GitHub releases)
mise install imagemagick-dev@7.1.1-47

# List available versions
mise ls-remote imagemagick-dev
```

## Architecture

The plugin follows the vfox plugin structure with Lua hooks:

- **`metadata.lua`** - Plugin metadata (name, version, homepage)
- **`hooks/available.lua`** - Fetches available versions from GitHub releases API
- **`hooks/pre_install.lua`** - Returns the source tarball URL for the requested version
- **`hooks/post_install.lua`** - Main build orchestration: creates deps directory, builds delegate libraries via helper, then configures/compiles/installs ImageMagick
- **`hooks/env_keys.lua`** - Defines environment variables (PATH, MAGICK_HOME, LD_LIBRARY_PATH, DYLD_LIBRARY_PATH, PKG_CONFIG_PATH)
- **`lib/helper.lua`** - Contains delegate library definitions and build functions for both autotools and CMake-based projects

## Build Flow

1. `pre_install` provides the GitHub source tarball URL
2. vfox downloads and extracts the source
3. `post_install` runs:
   - Creates `deps/` directory for delegate libraries
   - Calls `helper.build_all_delegates()` to build dependencies (zlib, libpng, libjpeg, etc.)
   - Finds extracted ImageMagick source directory
   - Runs `./configure` with flags from `helper.get_imagemagick_configure_flags()`
   - Runs `make -j<nproc>` and `make install`
   - Copies delegate libraries to final installation

## Delegate Libraries

Defined in `lib/helper.lua` in the `M.delegates` table. Each delegate specifies:
- `name`, `version`, `url` - Download info
- `dir_name` (optional) - Extracted directory name if different from `name-version`
- `build_system` - "autotools" (default), "cmake", or "zlib" (zlib has a custom configure script)
- `configure_opts` - Additional build options

Currently only zlib is enabled; other delegates (libpng, libjpeg, libtiff, libwebp, freetype, libaom, libavif) are commented out.

## Platform Support

Currently macOS-only:
- Uses `sysctl -n hw.ncpu` for CPU count
- Uses `clang`/`clang++` compilers
- Sets `DYLD_LIBRARY_PATH` for dynamic library loading

## mise/vfox API Notes

Key implementation details for mise's vfox backend:

- **`cmd.exec(command)`**: Returns stdout on success, throws Lua error on failure. Does NOT return `(result, err)` tuple.
- **`RUNTIME.osType`**: Returns lowercase "darwin" on macOS (not "Darwin")
- **`PKG_CONFIG_LIBDIR`**: Must be set as environment variable prefix (`PKG_CONFIG_LIBDIR="..." ./configure`) not as a configure argument, to prevent finding system libraries
- **mise extraction**: mise renames extracted directories - source ends up directly in `ctx.path`, not in a subdirectory
