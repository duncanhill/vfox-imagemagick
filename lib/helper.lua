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
    return M.get_os() == "Darwin"
end

-- Delegate library versions and download URLs
M.delegates = {
    {
        name = "zlib",
        version = "1.3.1",
        url = "https://zlib.net/zlib-1.3.1.tar.gz",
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

    local conf_result, conf_err = cmd.exec(configure_cmd)
    if conf_err ~= nil and conf_err ~= "" and not conf_result then
        error("Failed to configure " .. name .. ": " .. conf_err)
    end

    -- Build
    local make_cmd = "cd " .. source_dir .. " && make -j" .. nproc
    local make_result, make_err = cmd.exec(make_cmd)
    if make_err ~= nil and make_err ~= "" and not make_result then
        error("Failed to build " .. name .. ": " .. make_err)
    end

    -- Install
    local install_cmd = "cd " .. source_dir .. " && make install"
    local inst_result, inst_err = cmd.exec(install_cmd)
    if inst_err ~= nil and inst_err ~= "" and not inst_result then
        error("Failed to install " .. name .. ": " .. inst_err)
    end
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

    local conf_result, conf_err = cmd.exec(cmake_cmd)
    if conf_err ~= nil and conf_err ~= "" and not conf_result then
        error("Failed to configure " .. name .. " with CMake: " .. conf_err)
    end

    -- Build
    local make_cmd = "cd " .. build_dir .. " && make -j" .. nproc
    local make_result, make_err = cmd.exec(make_cmd)
    if make_err ~= nil and make_err ~= "" and not make_result then
        error("Failed to build " .. name .. ": " .. make_err)
    end

    -- Install
    local install_cmd = "cd " .. build_dir .. " && make install"
    local inst_result, inst_err = cmd.exec(install_cmd)
    if inst_err ~= nil and inst_err ~= "" and not inst_result then
        error("Failed to install " .. name .. ": " .. inst_err)
    end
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
    local dl_result, dl_err = cmd.exec(download_cmd)
    if dl_err ~= nil and dl_err ~= "" and not dl_result then
        error("Failed to download " .. name .. ": " .. dl_err)
    end

    -- Extract
    local extract_cmd = "cd " .. deps_path .. " && tar xzf " .. name .. ".tar.gz"
    local ex_result, ex_err = cmd.exec(extract_cmd)
    if ex_err ~= nil and ex_err ~= "" and not ex_result then
        error("Failed to extract " .. name .. ": " .. ex_err)
    end

    local prefix = deps_path .. "/install"
    local build_system = delegate.build_system or "autotools"

    -- Build based on build system
    if build_system == "cmake" then
        M.build_cmake_delegate(delegate, deps_path, prefix, nproc)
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

    local configure_opts = {
        "CC=clang",
        "CXX=clang++",
        'CPPFLAGS="-I' .. deps_prefix .. '/include"',
        'LDFLAGS="-L' .. deps_prefix .. '/lib"',
        'PKG_CONFIG_PATH="' .. deps_prefix .. '/lib/pkgconfig"',
        "--prefix=" .. install_path,
        "--with-modules",
        "--enable-shared",
        "--disable-static",
        "--with-zlib=yes",
        "--with-jpeg=yes",
        "--with-png=yes",
        "--with-tiff=yes",
        "--with-webp=yes",
        "--with-freetype=yes",
        "--with-avif=yes",
        "--without-fontconfig", -- Would need more deps
        "--without-x"
    }

    return table.concat(configure_opts, " ")
end

return M
