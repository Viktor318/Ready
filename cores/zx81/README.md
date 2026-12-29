# ZX81 core

From https://github.com/Viktor318/zx81-ios, commit fd6d86d (0.2):

- `core/`: the files of [81-libretro](https://github.com/libretro/81-libretro) (`23d3c04`) that are needed; its own changes have a `zx81-ios` comment.
- `engine/`: the layer between the core and the application. Ready uses only the functions of `zx81_ios.h`, so that the core behind it can be replaced.

The compiler flags of the target `zx81-core` are those of `sources.sh` in zx81-ios.
