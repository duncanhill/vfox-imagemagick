function PLUGIN:PostInstall(ctx)
    local path = ctx.path or ctx.rootPath
    local install_path = ctx.install_path or ctx.rootPath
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

    -- Find the extracted ImageMagick directory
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

    local source_path = path .. "/" .. extracted_dir

    -- Build configure command with paths to our delegate libraries
    local configure_flags = helper.get_imagemagick_configure_flags(install_path, deps_path)
    local configure_cmd = "cd " .. source_path .. " && ./configure " .. configure_flags

    print("Configuring ImageMagick...")
    local configure_result, configure_err = cmd.exec(configure_cmd)

    if configure_err ~= nil and configure_err ~= "" and not configure_result then
        error("Configuration failed: " .. configure_err)
    end

    -- Compile ImageMagick
    local make_cmd = "cd " .. source_path .. " && make -j" .. nproc

    print("Compiling ImageMagick (using " .. nproc .. " cores)...")
    print("This will take 5-10 minutes...")
    local make_result, make_err = cmd.exec(make_cmd)

    if make_err ~= nil and make_err ~= "" and not make_result then
        error("Compilation failed: " .. make_err)
    end

    -- Install ImageMagick
    local install_cmd = "cd " .. source_path .. " && make install"

    print("Installing ImageMagick...")
    local install_result, install_err = cmd.exec(install_cmd)

    if install_err ~= nil and install_err ~= "" and not install_result then
        error("Installation failed: " .. install_err)
    end

    -- Copy delegate libraries to the installation
    print("Copying delegate libraries...")
    local copy_libs_cmd = "cp -R " .. deps_path .. "/install/lib/* " .. install_path .. "/lib/"
    cmd.exec(copy_libs_cmd)

    print("\n" .. string.rep("=", 72))
    print("✓ ImageMagick successfully installed!")
    print(string.rep("=", 72))
    print("\nInstalled with support for:")
    print("  • JPEG (libjpeg)")
    print("  • PNG (libpng)")
    print("  • TIFF (libtiff)")
    print("  • WebP (libwebp)")
    print("  • AVIF (libaom + libavif)")
    print("  • TrueType fonts (FreeType)")
    print("\nRun 'magick --version' to verify the installation.")

    return {}
end
