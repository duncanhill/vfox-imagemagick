local M = {}

function M.get_arch()
    local arch = RUNTIME.archType
    if arch == "amd64" then
        return "x86_64"
    elseif arch == "arm64" then
        return "arm64"
    else
        return arch
    end
end

function M.get_os()
    return RUNTIME.osType
end

function M.is_darwin()
    local os = M.get_os()
    -- mise/vfox might use "darwin" (lowercase) or "Darwin"
    return os == "Darwin" or os == "darwin"
end

-- Delegate library versions and download URLs
M.delegates = {
    {
        name = "zlib",
        version = "1.3.1",
        url = "https://zlib.net/zlib-1.3.1.tar.gz",
        build_system = "zlib", -- zlib has a custom configure script
        configure_opts = {}
    },
    -- {
    --     name = "libpng",
    --     version = "1.6.43",
    --     url = "https://download.sourceforge.net/libpng/libpng-1.6.43.tar.gz",
    --     configure_opts = {}
    -- },
    -- {
    --     name = "jpeg",
    --     version = "9f",
    --     url = "https://www.ijg.org/files/jpegsrc.v9f.tar.gz",
    --     dir_name = "jpeg-9f",
    --     configure_opts = {}
    -- },
    -- {
    --     name = "libtiff",
    --     version = "4.6.0",
    --     url = "https://download.osgeo.org/libtiff/tiff-4.6.0.tar.gz",
    --     dir_name = "tiff-4.6.0",
    --     configure_opts = {}
    -- },
    -- {
    --     name = "libwebp",
    --     version = "1.4.0",
    --     url = "https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-1.4.0.tar.gz",
    --     configure_opts = {}
    -- },
    -- {
    --     name = "freetype",
    --     version = "2.13.2",
    --     url = "https://download.savannah.gnu.org/releases/freetype/freetype-2.13.2.tar.gz",
    --     configure_opts = { "--without-harfbuzz" }
    -- },
    -- {
    --     name = "libaom",
    --     version = "3.9.1",
    --     url = "https://storage.googleapis.com/aom-releases/libaom-3.9.1.tar.gz",
    --     build_system = "cmake",
    --     configure_opts = {}
    -- },
    -- {
    --     name = "libavif",
    --     version = "1.0.4",
    --     url = "https://github.com/AOMediaCodec/libavif/archive/refs/tags/v1.0.4.tar.gz",
    --     build_system = "cmake",
    --     configure_opts = {}
    -- }
}

-- Build zlib (has a custom configure script)
function M.build_zlib_delegate(delegate, deps_path, prefix, nproc)
    local cmd = require("cmd")
    local dir_name = delegate.dir_name or (delegate.name .. "-" .. delegate.version)
    local source_dir = deps_path .. "/" .. dir_name

    -- zlib's configure only supports --prefix (no --enable-shared/--disable-static)
    local configure_cmd = string.format("cd %s && ./configure --prefix=%s", source_dir, prefix)
    cmd.exec(configure_cmd)

    -- Build
    local make_cmd = "cd " .. source_dir .. " && make -j" .. nproc
    cmd.exec(make_cmd)

    -- Install
    local install_cmd = "cd " .. source_dir .. " && make install"
    cmd.exec(install_cmd)
end

-- Build a single delegate library using autotools
function M.build_autotools_delegate(delegate, deps_path, prefix, nproc)
    local cmd = require("cmd")
    local name = delegate.name
    local dir_name = delegate.dir_name or (name .. "-" .. delegate.version)
    local source_dir = deps_path .. "/" .. dir_name

    -- Configure
    local configure_opts = table.concat(delegate.configure_opts, " ")
    local configure_cmd = string.format(
        "cd %s && ./configure --prefix=%s --enable-shared --disable-static %s " ..
        "CPPFLAGS='-I%s/include' LDFLAGS='-L%s/lib'",
        source_dir, prefix, configure_opts, prefix, prefix
    )

    cmd.exec(configure_cmd)

    -- Build
    local make_cmd = "cd " .. source_dir .. " && make -j" .. nproc
    cmd.exec(make_cmd)

    -- Install
    local install_cmd = "cd " .. source_dir .. " && make install"
    cmd.exec(install_cmd)
end

-- Build a single delegate library using CMake
function M.build_cmake_delegate(delegate, deps_path, prefix, nproc)
    local cmd = require("cmd")
    local name = delegate.name
    local dir_name = delegate.dir_name or (name .. "-" .. delegate.version)
    local source_dir = deps_path .. "/" .. dir_name
    local build_dir = source_dir .. "/build"

    -- Create build directory
    cmd.exec("mkdir -p " .. build_dir)

    -- Configure with CMake
    local cmake_cmd = string.format(
        "cd %s && cmake .. " ..
        "-DCMAKE_INSTALL_PREFIX=%s " ..
        "-DCMAKE_BUILD_TYPE=Release " ..
        "-DBUILD_SHARED_LIBS=ON " ..
        "-DCMAKE_PREFIX_PATH=%s " ..
        "-DCMAKE_C_FLAGS='-I%s/include' " ..
        "-DCMAKE_CXX_FLAGS='-I%s/include' " ..
        "-DCMAKE_EXE_LINKER_FLAGS='-L%s/lib' " ..
        "-DCMAKE_SHARED_LINKER_FLAGS='-L%s/lib'",
        build_dir, prefix, prefix, prefix, prefix, prefix, prefix
    )

    -- Add specific CMake options for different libraries
    if name == "libaom" then
        cmake_cmd = cmake_cmd .. " -DENABLE_TESTS=0 -DENABLE_EXAMPLES=0"
    elseif name == "libavif" then
        cmake_cmd = cmake_cmd .. " -DAVIF_CODEC_AOM=ON -DAVIF_BUILD_APPS=OFF -DAVIF_BUILD_TESTS=OFF"
    end

    cmd.exec(cmake_cmd)

    -- Build
    local make_cmd = "cd " .. build_dir .. " && make -j" .. nproc
    cmd.exec(make_cmd)

    -- Install
    local install_cmd = "cd " .. build_dir .. " && make install"
    cmd.exec(install_cmd)
end

-- Build a single delegate library
function M.build_delegate(delegate, deps_path, nproc)
    local cmd = require("cmd")
    local name = delegate.name
    local version = delegate.version
    local url = delegate.url
    local dir_name = delegate.dir_name or (name .. "-" .. version)

    print("Building " .. name .. " " .. version .. "...")

    -- Download
    local download_cmd = "cd " .. deps_path .. " && curl -L -o " .. name .. ".tar.gz '" .. url .. "'"
    cmd.exec(download_cmd)

    -- Extract
    local extract_cmd = "cd " .. deps_path .. " && tar xzf " .. name .. ".tar.gz"
    cmd.exec(extract_cmd)

    local prefix = deps_path .. "/install"
    local build_system = delegate.build_system or "autotools"

    -- Build based on build system
    if build_system == "cmake" then
        M.build_cmake_delegate(delegate, deps_path, prefix, nproc)
    elseif build_system == "zlib" then
        M.build_zlib_delegate(delegate, deps_path, prefix, nproc)
    else
        M.build_autotools_delegate(delegate, deps_path, prefix, nproc)
    end

    print("✓ " .. name .. " built successfully")
end

-- Build all delegate libraries
function M.build_all_delegates(deps_path, nproc)
    local cmd = require("cmd")

    -- Create deps directory structure
    cmd.exec("mkdir -p " .. deps_path)
    cmd.exec("mkdir -p " .. deps_path .. "/install")

    for _, delegate in ipairs(M.delegates) do
        M.build_delegate(delegate, deps_path, nproc)
    end
end

-- Build configure flags for ImageMagick
function M.get_imagemagick_configure_flags(install_path, deps_path)
    if not M.is_darwin() then
        return ""
    end

    local deps_prefix = deps_path .. "/install"

    -- PKG_CONFIG_LIBDIR must be set as an environment variable to prevent
    -- configure from finding system-installed libraries
    local env_prefix = 'PKG_CONFIG_LIBDIR="' .. deps_prefix .. '/lib/pkgconfig" '

    local configure_opts = {
        "CC=clang",
        "CXX=clang++",
        'CPPFLAGS="-I' .. deps_prefix .. '/include"',
        'LDFLAGS="-L' .. deps_prefix .. '/lib"',
        "--prefix=" .. install_path,
        "--without-modules", -- modules require libltdl
        "--enable-shared",
        "--disable-static",
        "--with-zlib=yes",
        -- Disable features we don't have libraries for yet
        "--without-jpeg",
        "--without-png",
        "--without-tiff",
        "--without-webp",
        "--without-freetype",
        "--without-jxl",
        "--without-heic",
        "--without-raw",
        "--without-openjp2",
        "--without-lzma",
        "--without-bzlib",
        "--without-fontconfig",
        "--without-x"
    }

    return env_prefix .. table.concat(configure_opts, " ")
end

return M
