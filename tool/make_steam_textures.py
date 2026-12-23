"""Draws the steam textures that are not photos, as grey relief on mid grey.

    pip install numpy scipy pillow
    python3 tool/make_steam_textures.py

The app keeps only detail smaller than about 3% of the picture, so there is no
point in large light and dark areas here. The pictures are square and serve
both orientations.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

SIZE = 1152
OUT = Path(__file__).parent.parent / "statics/images/steams"


def noise(rng, sigma):
    """Seamless soft noise around 0 with a deviation of 1."""
    n = gaussian_filter(rng.standard_normal((SIZE, SIZE)), sigma, mode="wrap")
    return n / n.std()


def add_drop(img, rng, x, y, r, stretch=1.0, lean=0.0, wobble=0.12):
    """A drop of water: the world upside down, so dark above, light below."""
    reach = int(r * max(stretch, 1) * 1.5) + 3
    x0, y0 = int(x) - reach, int(y) - reach
    ys, xs = np.mgrid[y0 : y0 + 2 * reach, x0 : x0 + 2 * reach]
    inside = (ys >= 0) & (ys < SIZE) & (xs >= 0) & (xs < SIZE)
    if not inside.any():
        return
    dx, dy = (xs - x) / r, (ys - y) / r
    # Narrower at the top, as water hangs, and leaning with the wind.
    dx = (dx - lean * dy) * (1 - 0.18 * np.clip(dy / stretch, -1, 1) * (stretch - 1) * 2)
    dy = dy / stretch
    angle = np.arctan2(dy, dx)
    edge = 1 + sum(
        rng.normal(0, wobble / k) * np.cos(k * angle + rng.uniform(0, 6.3))
        for k in (2, 3, 4)
    )
    rho = np.hypot(dx, dy) / edge
    cover = np.clip((1 - rho) * r / 1.5 + 0.5, 0, 1)
    shade = 0.52 + 0.42 * dy * rho**0.8
    shade -= 0.38 * np.exp(-(((rho - 0.98) / 0.13) ** 2)) * (0.75 - 0.35 * dy)
    shade += 0.75 * np.exp(-((dx + 0.3) ** 2 + (dy + 0.42) ** 2) / 0.022)
    shade += 0.25 * np.exp(-((dx - 0.15) ** 2 / 0.12 + (dy - 0.6) ** 2 / 0.03))
    at = (ys[inside], xs[inside])
    c = cover[inside]
    img[at] = img[at] * (1 - c) + np.clip(shade, 0, 1)[inside] * c


def dew(rng):
    """Round drops of all sizes, packed until hardly any glass is bare."""
    img = 0.5 + 0.02 * noise(rng, 2)
    cell = 64
    grid = {}

    def fits(x, y, r):
        cx, cy = int(x // cell), int(y // cell)
        return all(
            (x - a) ** 2 + (y - b) ** 2 > (r + c) ** 2
            for i in range(cx - 2, cx + 3)
            for j in range(cy - 2, cy + 3)
            for a, b, c in grid.get((i, j), ())
        )

    for low, high, tries in ((30, 44, 260), (17, 30, 1500), (8, 17, 7000), (3, 8, 26000)):
        for _ in range(tries):
            x, y = rng.uniform(-20, SIZE + 20, 2)
            r = rng.uniform(low, high)
            if fits(x, y, r * 1.04):
                grid.setdefault((int(x // cell), int(y // cell)), []).append((x, y, r))
                add_drop(img, rng, x, y, r, stretch=rng.uniform(1, 1.1), wobble=0.05)
    return img


def storm(rng):
    """Water driven slantwise over the glass, breaking up into beads."""
    img = 0.5 + 0.02 * noise(rng, 1.5)
    slope = 0.42
    for _ in range(1500):
        x, y = rng.uniform(0, SIZE, 2)
        add_drop(img, rng, x, y, rng.uniform(1.5, 4), stretch=1.6, lean=-slope)
    ys, xs = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    for _ in range(130):
        r = rng.uniform(3, 10)
        length = rng.uniform(120, 520) * (0.5 + r / 10)
        x, y = rng.uniform(0, SIZE + 300), rng.uniform(-300, SIZE - 60)
        phase, bend = rng.uniform(0, 6.3), rng.uniform(1, 4)
        wave = lambda t: bend * np.sin(t / 37 + phase) + bend * 0.6 * np.sin(t / 13)
        t = ys - y
        along = np.clip(t / length, 0, 1)
        half = r * (0.25 + 0.6 * along)
        across = (xs - (x - slope * t + wave(t))) / half
        cover = np.clip((1 - abs(across)) * half / 1.2, 0, 1)
        cover *= (t > 0) & (t < length)
        cover *= 0.85 * np.clip(along * 3, 0, 1)
        body = 0.55 + 0.4 * across * abs(across) - 0.25 * (abs(across) > 0.8)
        img = img * (1 - cover) + body * cover
        t = 0.0
        while t < length * 0.75:
            b = r * rng.uniform(0.25, 0.6)
            add_drop(img, rng, x - slope * t + wave(t), y + t, b, 1.5, -slope)
            t += rng.uniform(2, 7) * r
        add_drop(img, rng, x - slope * length + wave(length), y + length, r * 1.25, 1.7, -slope)
    return img


def frost(rng):
    """Ice ferns that grow together until they run into one another."""
    ss = 2
    img = Image.new("L", (SIZE * ss, SIZE * ss), 88)
    pen = ImageDraw.Draw(img)
    taken = np.zeros((SIZE, SIZE), bool)
    step = 2.0

    # Each tip: place, heading, curl, steps left, generation, side of next twig.
    tips = []
    for _ in range(90):
        x, y = rng.uniform(0, SIZE, 2)
        heading, curl = rng.uniform(0, 6.3), rng.normal(0, 0.006)
        for turn in (0, np.pi):
            tips.append([x, y, heading + turn, curl, 400, 0, 1])
    while tips:
        grown = []
        for x, y, heading, curl, left, generation, side in tips:
            # Look ahead: ice stops just short of other ice.
            ax, ay = x + 5 * np.cos(heading), y + 5 * np.sin(heading)
            if left <= 0 or not (0 <= ax < SIZE and 0 <= ay < SIZE):
                continue
            if taken[int(ay), int(ax)]:
                continue
            nx, ny = x + step * np.cos(heading), y + step * np.sin(heading)
            taken[int(min(max(ny, 0), SIZE - 1)), int(min(max(nx, 0), SIZE - 1))] = True
            pen.line(
                [x * ss, y * ss, nx * ss, ny * ss],
                fill=int(rng.uniform(*((205, 255), (165, 235), (130, 200))[generation])),
                width=(4, 3, 2)[generation],
            )
            heading += curl + rng.normal(0, 0.02)
            grown.append([nx, ny, heading, curl, left - 1, generation, side])
            if generation < 2 and rng.random() < (0.42, 0.36)[generation]:
                reach = (rng.gamma(2.2, 26), rng.gamma(2, 5))[generation]
                angle = heading + side * rng.normal(0.95, 0.07)
                bx, by = nx + 3 * np.cos(angle), ny + 3 * np.sin(angle)
                pen.line([nx * ss, ny * ss, bx * ss, by * ss], fill=170, width=2)
                grown.append([bx, by, angle, -side * 0.004, reach, generation + 1, 1])
                grown[-2][6] = -side
        tips = grown
    out = np.asarray(img.resize((SIZE, SIZE), Image.LANCZOS), float) / 255
    # Thicker in some places than in others, and lit from the upper left.
    haze = gaussian_filter(out, 5)
    gy, gx = np.gradient(gaussian_filter(out, 0.8))
    thick = np.clip(0.75 + 0.3 * noise(rng, 40), 0.25, 1.2)
    return 0.42 + thick * (0.55 * (out - 0.36) + 0.5 * (haze - 0.4) + 0.8 * (gx + gy))


def snow(rng):
    """Wet flakes on the glass, and soft ones falling behind it."""
    img = np.zeros((SIZE, SIZE))
    rough = 0.1 * noise(rng, 5) + 0.05 * noise(rng, 2)
    ys, xs = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    # How many, how big, and how sharp they are.
    for count, low, high, sharp in (
        (70, 14, 30, 0.8),
        (900, 1.5, 5, 2.0),
        (320, 5, 10, 1.8),
        (120, 10, 17, 2.0),
        (24, 17, 25, 2.2),
    ):
        for _ in range(count):
            cx, cy = rng.uniform(0, SIZE, 2)
            r = rng.uniform(low, high)
            reach = int(r * 3) + 4
            part = np.s_[
                max(0, int(cy) - reach) : int(cy) + reach,
                max(0, int(cx) - reach) : int(cx) + reach,
            ]
            field = np.full(xs[part].shape, -1.0)
            for _ in range(1 if r < 5 else 5):
                ox, oy = rng.normal(0, r * 0.3, 2) if r >= 5 else (0, 0)
                d = np.hypot(xs[part] - cx - ox, ys[part] - cy - oy)
                field = np.maximum(field, 1 - d / (r * rng.uniform(0.8, 1.15)))
            solid = sharp > 1
            # Ragged, but only near the flake itself.
            field += solid * rough[part] * min(1, r / 14) * (field > -0.15)
            cover = np.clip(field * sharp, 0, 1) * (rng.uniform(0.8, 1) if solid else 0.4)
            img[part] = np.maximum(img[part], cover)
    shaded = gaussian_filter(img, 2)
    gy, gx = np.gradient(shaded)
    return np.clip(0.4 + 0.6 * img - 0.9 * img * np.maximum(0, -gy - gx), 0, 1)


def old_glass(rng):
    """Years of dust, dried drops, wiping marks and scratches."""
    ys, xs = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    img = 0.5 + 0.035 * noise(rng, 1.2) + 0.03 * noise(rng, 7)
    # Someone once wiped it with a dry cloth, in wide arcs.
    grain = gaussian_filter(rng.standard_normal(4 * SIZE), 1.4)
    grain /= grain.std()
    for _ in range(9):
        cx, cy = rng.uniform(-0.5, 1.5, 2) * SIZE
        r = np.hypot(xs - cx, ys - cy)
        middle, width = rng.uniform(0.5, 1.1) * SIZE, rng.uniform(60, 130)
        band = np.exp(-(((r - middle) / width) ** 4))
        streaks = map_coordinates(grain, [r.ravel()], order=1, mode="wrap")
        broken = np.clip(0.6 + 0.5 * noise(rng, 45), 0, 1)
        img += 0.06 * band * broken * streaks.reshape(r.shape)
    # Dried drops leave a pale ring of lime.
    for _ in range(130):
        cx, cy = rng.uniform(0, SIZE, 2)
        r = 3 + rng.gamma(1.6, 6)
        reach = int(r * 1.6) + 4
        part = np.s_[
            max(0, int(cy) - reach) : int(cy) + reach,
            max(0, int(cx) - reach) : int(cx) + reach,
        ]
        dx, dy = xs[part] - cx, ys[part] - cy
        a = np.arctan2(dy, dx)
        edge = r * (1 + 0.1 * np.cos(2 * a + cx) + 0.12 * np.cos(3 * a + cy) + 0.06 * np.cos(5 * a))
        d = np.hypot(dx, dy) - edge
        ring = np.exp(-((d / 1.7) ** 2)) + 0.22 * (d < 0)
        img[part] += rng.uniform(0.05, 0.26) * ring
    marks = Image.new("L", (SIZE * 2, SIZE * 2), 0)
    pen = ImageDraw.Draw(marks)
    for _ in range(60):
        x, y = rng.uniform(0, SIZE * 2, 2)
        a, bend = rng.uniform(0, 6.3), rng.normal(0, 0.012)
        line = []
        for _ in range(int(rng.uniform(8, 60))):
            line.append((x, y))
            x, y, a = x + 10 * np.cos(a), y + 10 * np.sin(a), a + bend
        pen.line(line, fill=int(rng.uniform(70, 230)), width=int(rng.integers(1, 4)))
    for _ in range(1500):
        x, y = rng.uniform(0, SIZE * 2, 2)
        r = 0.8 + rng.exponential(1.6)
        pen.ellipse([x - r, y - r, x + r, y + r], fill=int(rng.uniform(90, 255)))
    marks = marks.resize((SIZE, SIZE), Image.LANCZOS)
    return np.clip(img + 0.42 * np.asarray(marks, float) / 255, 0, 1)


if __name__ == "__main__":
    for seed, draw in enumerate((dew, storm, frost, snow, old_glass)):
        pixels = np.clip(draw(np.random.default_rng(seed)), 0, 1) * 255
        path = OUT / f"{draw.__name__}.jpg"
        Image.fromarray(pixels.astype(np.uint8)).save(path, quality=72, optimize=True)
        print(path.name, path.stat().st_size // 1024, "KB")
