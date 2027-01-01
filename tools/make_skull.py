"""Draws Revenge's three marks (the accepted mock-ups' SVGs) into RevengeTracker/Media/:

  Skull.tga       the usual skull
  Crossbones.tga  the same skull over crossed bones, for dishonorable kills (#51)
  Swords.tga      crossed swords, for the alert that someone got revenge (#49)

All are white with a thin dark outline, and the skulls have dark eyes, so the game can
tint them with SetVertexColor (coral for you, blue for friends, yellow for guildmates,
red for a dishonorable kill) and they stay readable on nameplates and the map. 64x64,
32-bit TGA, which WoW loads from addon folders.

Usage: python -I tools/make_skull.py   (rewrites the files; the output is deterministic)
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

SIZE = 64          # pixels
VIEW = 16.0        # the skull's viewBox is 0 0 16 16
SAMPLES = 4        # supersampling per axis
OUTLINE = 0.45     # outline width, in viewBox units
EYES = [(5.8, 7.0, 1.3), (10.2, 7.0, 1.3)]
EYE_SHADE = 0.13   # eyes are near-black (#222a31 in the mock-up)
OUTLINE_ALPHA = 0.85

# The crossbones' viewBox is 0 0 20 20: bones from corner to corner, a knob at each end,
# and the skull on top, at the size it has on its own when the mark is drawn 20/16 as big.
BONES_VIEW = 20.0
BONES_SKULL_AT = (2.0, 2.6)
BONES = [((3.4, 4.2), (16.6, 15.8)), ((16.6, 4.2), (3.4, 15.8))]
KNOBS = [(2.6, 3.4), (17.4, 3.4), (2.6, 16.6), (17.4, 16.6)]
BONE_RADIUS, KNOB_RADIUS = 1.1, 1.7
BONE_EDGE, KNOB_EDGE = 0.7, 0.6   # outline width around each

# The swords' viewBox is 0 0 20 20: one sword, point at the top right, over its mirror image.
SWORDS_VIEW = 20.0
BLADE = [(17.9, 2.1), (17.3, 5.1), (8.3, 14.1), (5.9, 11.7), (14.9, 2.7)]
HILT = [((3.9, 10.9), (9.1, 16.1)), ((6.2, 13.8), (3.4, 16.6))]   # the guard, then the grip
POMMEL = (3.0, 17.0, 1.4)
HILT_RADIUS = 0.9
BLADE_EDGE, HILT_EDGE, POMMEL_EDGE = 0.7, 0.7, 0.6   # outline width around each

MEDIA = Path(__file__).resolve().parent.parent / "RevengeTracker" / "Media"


def skull_outline() -> list[tuple[float, float]]:
    """The mock-up's path 'M8 1.5c-3.3 0-5.5 2.3-5.5 5.2 ... z' as a polygon."""
    points = [(8.0, 1.5)]

    def cubic(c1, c2, end, steps=24):
        x0, y0 = points[-1]
        p1 = (x0 + c1[0], y0 + c1[1])
        p2 = (x0 + c2[0], y0 + c2[1])
        p3 = (x0 + end[0], y0 + end[1])
        for i in range(1, steps + 1):
            t = i / steps
            u = 1 - t
            points.append((
                u**3 * x0 + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                u**3 * y0 + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1],
            ))

    def rel(dx, dy):
        x, y = points[-1]
        points.append((x + dx, y + dy))

    cubic((-3.3, 0), (-5.5, 2.3), (-5.5, 5.2))
    cubic((0, 1.8), (0.9, 3.1), (2, 3.9))
    for dx, dy in [(0, 2.4), (1.8, 0), (0, -1.5), (1.4, 0), (0, 1.5), (1.6, 0), (0, -1.5),
                   (1.4, 0), (0, 1.5), (1.8, 0), (0, -2.4)]:
        rel(dx, dy)
    cubic((1.1, -0.8), (2, -2.1), (2, -3.9))
    cubic((0, -2.9), (-2.2, -5.2), (-5.5, -5.2))
    return points


def inside(poly, x, y) -> bool:
    hit = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def segment_distance(a, b, x, y) -> float:
    (ax, ay), (bx, by) = a, b
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / length))
    return math.hypot(x - (ax + t * dx), y - (ay + t * dy))


def edge_distance(poly, x, y) -> float:
    return min(segment_distance(poly[i - 1], poly[i], x, y) for i in range(len(poly)))


# Each mark is a function from a point to (shade, alpha): shade 1 takes the tint, 0 is black.
def skull_at(poly, x, y) -> tuple[float, float]:
    if inside(poly, x, y):
        eye = any(math.hypot(x - ex, y - ey) <= r for ex, ey, r in EYES)
        return (EYE_SHADE if eye else 1.0), 1.0
    if edge_distance(poly, x, y) <= OUTLINE:
        return 0.0, OUTLINE_ALPHA
    return 0.0, 0.0


def bones_at(x, y) -> tuple[float, float]:
    # How far outside the bones' shape the point is, in outline widths: 0 or less is inside.
    out = min(min(segment_distance(a, b, x, y) - BONE_RADIUS for a, b in BONES) / BONE_EDGE,
              min(math.hypot(x - kx, y - ky) - KNOB_RADIUS for kx, ky in KNOBS) / KNOB_EDGE)
    if out <= 0:
        return 1.0, 1.0
    return 0.0, OUTLINE_ALPHA if out <= 1 else 0.0


def over(top, under) -> tuple[float, float]:
    shade, alpha = top
    if alpha == 1.0:
        return top
    under_shade, under_alpha = under
    total = alpha + under_alpha * (1 - alpha)
    return (shade * alpha + under_shade * under_alpha * (1 - alpha)) / total if total else 0.0, total


def crossbones_at(poly, x, y) -> tuple[float, float]:
    # The skull's outline lies over the bones.
    return over(skull_at(poly, x - BONES_SKULL_AT[0], y - BONES_SKULL_AT[1]), bones_at(x, y))


def sword_at(x, y) -> tuple[float, float]:
    px, py, radius = POMMEL
    # How far outside the sword's shape the point is, in outline widths: 0 or less is inside.
    out = min(0.0 if inside(BLADE, x, y) else edge_distance(BLADE, x, y) / BLADE_EDGE,
              min(segment_distance(a, b, x, y) - HILT_RADIUS for a, b in HILT) / HILT_EDGE,
              (math.hypot(x - px, y - py) - radius) / POMMEL_EDGE)
    if out <= 0:
        return 1.0, 1.0
    return 0.0, OUTLINE_ALPHA if out <= 1 else 0.0


def swords_at(_, x, y) -> tuple[float, float]:
    return over(sword_at(x, y), sword_at(SWORDS_VIEW - x, y))


def render(mark, view) -> bytes:
    poly = skull_outline()
    pixels = bytearray()
    for row in range(SIZE):
        for col in range(SIZE):
            shade_sum = alpha_sum = 0.0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    x = (col + (sx + 0.5) / SAMPLES) * view / SIZE
                    y = (row + (sy + 0.5) / SAMPLES) * view / SIZE
                    shade, alpha = mark(poly, x, y)
                    shade_sum += shade * alpha
                    alpha_sum += alpha
            n = SAMPLES * SAMPLES
            alpha = alpha_sum / n
            shade = shade_sum / alpha_sum if alpha_sum else 0.0
            value = round(255 * shade)
            pixels += bytes((value, value, value, round(255 * alpha)))  # BGRA
    return bytes(pixels)


def write(name, mark, view) -> None:
    # Uncompressed true-colour TGA, 32 bits, 8 alpha bits, origin top-left.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    out = MEDIA / name
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(header + render(mark, view))
    print(f"wrote {out} ({out.stat().st_size} bytes)")


def main() -> None:
    write("Skull.tga", skull_at, VIEW)
    write("Crossbones.tga", crossbones_at, BONES_VIEW)
    write("Swords.tga", swords_at, SWORDS_VIEW)


if __name__ == "__main__":
    main()
