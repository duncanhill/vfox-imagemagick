# ImageMagick

A custom plugin for [mise](https://mise.jdx.dev) that downloads and installs specific versions of ImageMagick.
There is an [existing plugin](https://github.com/mise-plugins/mise-imagemagick) for installing ImageMagick
with `mise`, but it unforuntately does not support macOS.

This plugin **only** supports macOS, but can be combined with the other to get full coverage.

## Example (`mise.toml`)

```toml
[tools]
"asdf:mise-plugins/mise-imagemagick" = { version = "7.1.2", os = ["linux"] }
"vfox:duncanhill/vfox-imagemagick" = { version = "7.1.2", os = ["macos"] }
```
