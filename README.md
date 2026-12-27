# MachineBlocks SCAD Library

This repository is `@machineblocks/scad-library`: the MachineBlocks V3 OpenSCAD library. It provides `mb_block()` and the modules behind it, and depends on nothing but OpenSCAD.

To design bricks, start from the [V3 Alpha guide](https://machineblocks.com/v3-alpha) instead. There you describe a brick in BlockML, and the MachineBlocks compiler writes the OpenSCAD file that uses this library.

## What this repository contains

| Path | Content |
|---|---|
| `lib/` | The library. `lib/block.scad` is the entry file. |
| `pattern/` | SVG files for stud icons and surface patterns. The library imports them relative to `lib/`, so both folders stay side by side. |
| `scad/` | Example bricks, generated from BlockML. Not part of the npm package. |

## Develop the library

Open a file under `scad/` in an OpenSCAD development snapshot, for example `scad/com/machineblocks/bml/examples/Connector.scad`. It uses `lib/block.scad` by relative path, so a change in `lib/` shows up on reload. Node.js, npm, and BlockML are not needed.

The files under `scad/` are generated. Their source is `@machineblocks/core` in the repository [machineblocks-renderer](https://github.com/pks5/machineblocks-renderer). With both repositories checked out side by side, `npm run scad:examples` there rewrites them.

## Use a checkout in a BlockML project

The compiler takes the installed npm package by default. Point `mbLibPath` in the project's `package.json` at a checkout to compile against it:

```json
"blockml": {
  "targets": {
    "machineblocks-v3-scad": { "mbLibPath": "../machineblocks" }
  }
}
```

## License

[Apache License 2.0](LICENSE)

The icons `pattern/*-solid-full.svg` are from [Font Awesome Free](https://fontawesome.com/license/free) and stay under their own license, CC BY 4.0. Keep the attribution comment inside those files.
