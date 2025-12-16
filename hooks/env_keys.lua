function PLUGIN:EnvKeys(ctx)
    local install_path = ctx.path

    return {
        {
            key = "PATH",
            value = install_path .. "/bin",
        },
        {
            key = "MAGICK_HOME",
            value = install_path,
        },
        {
            key = "LD_LIBRARY_PATH",
            value = install_path .. "/lib",
        },
        {
            key = "DYLD_LIBRARY_PATH", -- MacOS dynamic library path
            value = install_path .. "/lib",
        },
        {
            key = "PKG_CONFIG_PATH",
            value = install_path .. "/lib/pkgconfig",
        }
    }
end
