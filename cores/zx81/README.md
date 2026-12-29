# ZX81 core

From https://github.com/Viktor318/zx81-ios, commit d810c73:

- `core/`: the files of [81-libretro](https://github.com/libretro/81-libretro) (`23d3c04`) that are needed; its own changes have a `zx81-ios` comment.
- `engine/`: the layer between the core and the application. Ready uses only the functions of `zx81_ios.h`, so that the core behind it can be replaced.

Changed here, to be taken over by zx81-ios:

- Sound: the ZON X-81 sound box is always there, `zx81_ios_read_sound()` gives its sound.
- Loading: the last byte of a `.p` or `.tzx` file is passed on (`core/81/tzx/tzxEventGeneral.cpp`). Without it, the ROM waits for it and starts again, and most programs can't be loaded.
- A reset also silences the sound chip.
- The engine can be started again after it was stopped; nothing is left of the machine before.

The compiler flags of the target `zx81-core` are those of `sources.sh` in zx81-ios.
