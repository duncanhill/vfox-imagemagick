function PLUGIN:PostInstall(ctx)
    local path = ctx.path or ctx.rootPath
    local install_path = ctx.path or ctx.rootPath
    local helper = require("helper")
    local cmd = require("cmd")

    -- Create a deps directory for building delegate libraries
    local deps_path = path .. "/deps"
    cmd.exec("mkdir -p " .. deps_path)

    -- Get number of CPU cores for parallel compilation
    local nproc = cmd.exec("sysctl -n hw.ncpu"):gsub("%s+", "") or "4"

    print("=" .. string.rep("=", 70))
    print("Building delegate libraries (this will take 10-20 minutes)...")
    print("=" .. string.rep("=", 70))

    -- Build all delegate libraries first
    helper.build_all_delegates(deps_path, nproc)

    print("\n" .. string.rep("=", 72))
    print("All delegates built successfully!")
    print("Now building ImageMagick...")
    print(string.rep("=", 72) .. "\n")

    -- Find the ImageMagick source directory
    -- mise extracts and renames the directory, so source may be directly in path
    -- or in a subdirectory named ImageMagick-*
    local source_path = path

    -- Check if configure exists directly in path (mise moved the contents)
    local check_configure = "test -f " .. path .. "/configure && echo yes || echo no"
    local has_configure = cmd.exec(check_configure):gsub("%s+", "")

    if has_configure ~= "yes" then
        -- Look for ImageMagick-* subdirectory
        local ls_result = cmd.exec("ls -1 " .. path)
        local extracted_dir = nil

        for line in ls_result:gmatch("[^\r\n]+") do
            if line:match("^ImageMagick%-") then
                extracted_dir = line
                break
            end
        end

        if not extracted_dir then
            error("Could not find extracted ImageMagick source directory")
        end

        source_path = path .. "/" .. extracted_dir
    end

    -- Build configure command with paths to our delegate libraries
    local configure_flags = helper.get_imagemagick_configure_flags(install_path, deps_path)
    local configure_cmd = "cd " .. source_path .. " && ./configure " .. configure_flags

    print("Configuring ImageMagick...")
    cmd.exec(configure_cmd)

    -- Compile ImageMagick
    local make_cmd = "cd " .. source_path .. " && make -j" .. nproc

    print("Compiling ImageMagick (using " .. nproc .. " cores)...")
    print("This will take 5-10 minutes...")
    cmd.exec(make_cmd)

    -- Install ImageMagick
    local install_cmd = "cd " .. source_path .. " && make install"

    print("Installing ImageMagick...")
    cmd.exec(install_cmd)

    -- Copy delegate libraries to the installation
    print("Copying delegate libraries...")
    local copy_libs_cmd = "cp -R " .. deps_path .. "/install/lib/* " .. install_path .. "/lib/"
    cmd.exec(copy_libs_cmd)

    print("\n" .. string.rep("=", 72))
    print("ImageMagick successfully installed!")
    print(string.rep("=", 72))
    print("\nInstalled with support for:")
    print("  - PNG (libpng)")
    print("  - JPEG (libjpeg)")
    print("  - TIFF (libtiff)")
    print("  - WebP (libwebp)")
    print("  - HEIC/AVIF (libheif + libaom)")
    print("  - zlib compression")
    print("\nRun 'magick --version' to verify the installation.")

    return {}
end
