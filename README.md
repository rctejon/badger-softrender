# badger-softrender

Pure-Rattle 3D software rasterizer rendering triangles to an RGBA framebuffer with Z-buffer

## Role in Badger Engine

This is the default renderer: a 3D software rasterizer that draws triangles into an RGBA framebuffer with a Z-buffer. Pure Rattle.

Part of [Badger Engine](https://github.com/rctejon/badger), a pure-Rattle 3D game engine.

## Status

Triangles with one colour each, clipped, depth-tested and drawn by 8 x 8 tiles, on one thread.

Rattle proves that every pixel index is in range, that no sum overflows, that no division is by zero, and that a clipped triangle has at most 9 corners. That the tiles draw the same picture as the simple rule is tested, not proved.

## Use

```rust
use badger_softrender::{Faces, Target, Vertex, triangle};

let mut target = Target::new(640, 360).unwrap(); // each side 1 to 4096
target.clear([20, 20, 30, 255]);
triangle(&mut target, [a, b, c], [255, 80, 0, 255], Faces::Front); // a, b, c: Vertex { x, y, z, w } in clip space
let rgba: &[u8] = target.bytes(); // width * height * 4
```

[PIPELINE.md](PIPELINE.md) defines each pixel exactly. `triangle_simple` is that rule as written, and slow: use it to compare.

## Checks

They run in the Badger VM, with `badger-math` in the folder beside this one, or in `BADGER_ROOT`:

| Command | What it shows |
|---|---|
| `tools/check.sh` | Source rules, proof rules, and the build with 0 open goals |
| `tools/tests.sh` | Shared edges, tiles against the simple rule, order, sizes, a stored picture |
| `tools/negative-control.sh` | Four broken copies are rejected, each for its expected reason |
