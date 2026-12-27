# MachineBlocks SCAD Library

This repository is `@machineblocks/scad-library`, the hand-written MachineBlocks V3 OpenSCAD library.

- `lib/` is the source of truth for the library. Edit it directly. `lib/block.scad` is the entry file.
- `pattern/` holds the SVG assets. `lib/shape/svg3d.scad` imports them relative to its own folder, so do not move `lib/` or `pattern/`.
- `scad/` is generated from BlockML in the repository `machineblocks-renderer`. Do not edit it by hand; run `npm run scad:examples` there.
- The library must stay usable in OpenSCAD alone. Do not add npm dependencies, a build step, or BML files.
- Parameter names and value shapes of `mb_block()` are an interface: the render target in `machineblocks-renderer` writes them, and `NativeBlock.bml` in `@machineblocks/core` describes them. Report a change there as well.
- Do not commit, push, reset, or rewrite user git state unless asked.
