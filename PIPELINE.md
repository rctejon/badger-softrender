# From clip space to pixels, exactly

Every step is whole-number arithmetic, so any two correct programs give the same bytes. `floor(a / b)` rounds down (toward minus infinity).
Numbers of type `Fx` are written as raw integers, in steps of 1/65536. The simple rule in step 5 is the definition; tiles are only a faster way to get it.

**1. Input.** A target of `W` x `H` pixels, each 1 to 4096. Three vertices `(x, y, z, w)` in clip space, one RGBA colour, and whether back faces are skipped.
`w` is the distance in front of the camera. A point is visible when `w >= NEAR`, `z <= w`, `|x| <= w`, `|y| <= w`; y points up.
`NEAR` = 4096 raw (1/16 unit). `clear` sets each depth to 16,777,216 (2^24) and each pixel to one colour.

**2. Clip.** The polygon starts as the three vertices in order and is cut by six planes, in this order. A point is inside when `d >= 0`:

| # | Plane | d |
|---|---|---|
| 1 | near | `w - NEAR` |
| 2 | far | `w - z` |
| 3, 4 | guard, right and left | `3w - x`, `3w + x` |
| 5, 6 | guard, top and bottom | `3w - y`, `3w + y` |

Cut the polygon `P[0] .. P[n-1]` (cyclic: after the last comes the first) by one plane like this:

1. No point outside (`d < 0`): keep the polygon as it is. All points outside: nothing is left.
2. Otherwise take the point with the smallest `d`, the lowest index on a tie, and the whole unbroken run of outside points around it, from `P[s]` to `P[e]` cyclically.
3. The new polygon is: the cut from `P[e+1]` toward `P[e]`, then `P[e+1], P[e+2], ..., P[s-1]` in cyclic order, then the cut from `P[s-1]` toward `P[s]`.

So a plane removes at least one point and adds two, and six planes give at most 9 points. A convex polygon has only one outside run. Rounding in earlier cuts can
leave a second one, whose points are past the plane by rounding only; they are kept, and the limits in step 3 take care of them. (Cutting at every crossing instead
could give more than 9 points.)

A cut always goes from the inside end `a` (distance `da >= 0`) toward the outside end `b` (distance `db < 0`):
each of x, y, z, w is `a + floor((b - a) * da / (da - db))`. On plane 1, w is then set to `NEAR` exactly.
With one inside point, it appears once and both cuts start from it. The products need more than 64 bits for extreme vertices: every number here is exact, whatever its width.

**3. To the screen**, in 1/16 pixel, y down:
`X = 8W + floor(x * 8W / w)`, `Y = 8H - floor(y * 8H / w)`, both limited to -65,536 .. 131,072 (rounding in cuts can pass a guard plane by a few steps).
`Z = floor(z * 16,777,215 / w)`, limited to 0 .. 16,777,215.

**4. Triangles.** The polygon becomes a fan: `(P[0], P[i], P[i+1])` for i = 1, 2, ... For each one,
`A = (X1 - X0)(Y2 - Y0) - (Y1 - Y0)(X2 - X0)`. `A = 0`: skip. `A > 0` is a back face (clockwise as seen with y up is back; counter-clockwise is front): skip it if
back faces are skipped. `A < 0`: swap vertices 1 and 2, so that `A > 0` from here on.

**5. The simple rule.** With `E(p, q) = (Xq - Xp)(Py - Yp) - (Yq - Yp)(Px - Xp)` at the pixel centre `(Px, Py) = (16x + 8, 16y + 8)`:
`e0 = E(v1, v2)`, `e1 = E(v2, v0)`, `e2 = E(v0, v1)`. A pixel is covered when each `e` is above 0, or is 0 on a top or left edge:
an edge from p to q is one if `Yq < Yp`, or `Yq = Yp` and `Xq > Xp`.
A covered pixel has depth `floor((e0 * Z0 + e1 * Z1 + e2 * Z2) / A)`. If that is below the stored depth, store the depth and the colour. So the nearest wins, and the first drawn wins a tie.

**6. C+, the fast way.** The box is `floor(min X / 16) .. floor(max X / 16)`, the same for Y, cut to the screen. Up to 8 x 8 pixels: test each pixel.
Larger: classify 64 x 64 blocks, then 8 x 8 tiles, as outside, partly or fully covered, and test pixels only inside the box.
Each 8 x 8 tile of the target keeps its farthest depth; a tile whose nearest possible depth isn't below that is skipped. The bytes are those of step 5.

**7. Bytes out.** RGBA, 4 bytes per pixel, top row first.
