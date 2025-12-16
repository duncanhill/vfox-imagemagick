function PLUGIN:Available(ctx)
    local http = require("http")

    -- Fetch GitHub releases
    local resp, err = http.get({
        url = "https://api.github.com/repos/ImageMagick/ImageMagick/releases?per_page=100"
    })

    if err ~= nil or resp.status_code ~= 200 then
        local status_message_fallback = "HTTP " .. resp.status_code
        error("Failed to fetch ImageMagick releases: " .. (err or status_message_fallback))
    end

    local json = require("json")
    local releases = json.decode(resp.body)

    local versions = {}
    for _, release in ipairs(releases) do
        if not release.prerelease and not release.draft then
            local version = release.tag_name

            table.insert(versions, {
                version = version,
                note = release.name or version
            })
        end
    end

    return versions
end
