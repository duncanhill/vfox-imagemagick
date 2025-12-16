function PLUGIN:PreInstall(ctx)
    local version = ctx.version
    local url = "https://github.com/ImageMagick/ImageMagick/archive/refs/tags/" .. version .. ".tar.gz"

    return {
        version = version,
        url = url,
        note = "Downloading ImageMagick " .. version .. " source for compilation.\n" ..
               "This will compile ImageMagick and all required delegate libraries from source.\n" ..
               "Requirements:\n" ..
               "  - Xcode Command Line Tools (xcode-select --install)\n" ..
               "  - No other dependencies needed!\n\n" ..
               "Build time: 20-35 minutes (includes zlib, libpng, libjpeg, libtiff, libwebp, freetype, libaom, libavif)"
    }
end
