# Logo ideas as SVG on a 100 x 100 tile. F is the mark, B is what shows through it.
# Row 1 develops the switch that stands on EN, row 2 the lock.
import pathlib, sys

def poly(points, c):
    return f'<path fill="{c}" d="M' + "L".join(f"{round(x, 2)} {round(y, 2)}" for x, y in points) + 'Z"/>'

def en(cx, cy, h, c="B", gap=.17):
    t, we, wn = h * .255, h * .62, h * .82
    x, y, g = cx - (we + gap * h + wn) / 2, cy - h / 2, (h - 3 * t) / 2
    s, m, n = x + t * 1.1, x + we * .93, x + we + gap * h
    k, b, r = h * .42, t * 1.05, x + we + gap * h + wn
    return poly([(x, y), (x + we, y), (x + we, y + t), (s, y + t), (s, y + t + g), (m, y + t + g), (m, y + 2 * t + g), (s, y + 2 * t + g),
                 (s, y + h - t), (x + we, y + h - t), (x + we, y + h), (x, y + h)], c) \
        + poly([(n, y), (n + b, y), (r - b, y + h - k), (r - b, y), (r, y), (r, y + h), (r - b, y + h), (n + b, y + k), (n + b, y + h), (n, y + h)], c)

def ru(cx, cy, h, c="B", back="F"):
    k = h / 70; wu = h * .74; t = h * .27; w = 62 * k + h * .13 + wu; x, y = cx - w / 2, cy - h / 2
    u = x + w - wu + t / 2; r = (wu - t) / 2
    return f'<g transform="translate({x - 20 * k:.2f} {y - 15 * k:.2f}) scale({k:.4f})"><path fill="{c}" d="M20 15H55A23.5 23.5 0 0 1 66 59L82 85H60L46 61H40V85H20Z"/>' \
        f'<path fill="{back}" d="M40 32H54a6.500 6.500 0 0 1 0 13H40Z"/></g>' \
        f'<path fill="none" stroke="{c}" stroke-width="{t:.2f}" d="M{u:.2f} {y:.2f}V{y + h - r - t / 2:.2f}A{r:.2f} {r:.2f} 0 0 0 {u + 2 * r:.2f} {y + h - r - t / 2:.2f}V{y:.2f}"/>'

def rect(x, y, w, h, r, c="F"):
    return f'<rect fill="{c}" x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"/>'

def shackle(y, r, w, leg, cx=50, c="F"):
    return f'<path fill="none" stroke="{c}" stroke-width="{w}" d="M{cx - r} {y}V{y - leg}A{r} {r} 0 0 1 {cx + r} {y - leg}V{y}"/>'

IDEAS = {
    "Two languages": rect(5, 27, 90, 46, 23) + rect(47, 32, 43, 36, 18, "B") + en(68.5, 50, 18.5, "F") + ru(27.5, 50, 17),
    "Key switch": rect(6, 24, 88, 52, 17) + rect(37, 30, 51, 40, 12, "B") + en(62.5, 50, 23, "F"),
    "Up and down": rect(21, 7, 58, 86, 24) + rect(27, 13, 46, 40, 18, "B") + en(50, 33, 21, "F") + ru(50, 71.5, 18),
    "Lock in a switch": rect(5, 18, 90, 64, 32) + shackle(44, 10, 6.5, 6, 64, "B") + rect(42, 42, 44, 29, 9, "B") + en(64, 56.5, 18, "F"),
    "Close-up": rect(-40, 16, 128, 68, 34) + rect(22, 23, 59, 54, 27, "B") + en(51.5, 50, 28, "F"),
    "Letters lock": shackle(50, 27.2, 11.6, 2) + en(50, 69, 42, "F", .13),
    "Key lock": shackle(40, 17, 11, 9) + rect(12, 48, 76, 44, 15) + f'<rect fill="F" stroke="B" stroke-width="8" x="12" y="36" width="76" height="46" rx="15"/>' + rect(12, 36, 76, 46, 15) + en(50, 59, 27),
    "Switch lock": shackle(46, 20, 11, 11) + rect(8, 41, 84, 48, 14) + rect(36, 47, 50, 36, 9, "B") + en(61, 65, 21.5, "F"),
    "Round lock": shackle(44, 17, 11, 12) + '<circle fill="B" cx="50" cy="62" r="35"/><circle fill="F" cx="50" cy="62" r="30.5"/>' + en(50, 62, 25.5),
    "Arch lock": '<path fill="F" d="M14 44A36 36 0 0 1 86 44V90H14Z"/><path fill="B" d="M35 44A15 15 0 0 1 65 44Z"/><path stroke="B" stroke-width="5" d="M10 46H90"/>' + en(50, 69, 28),
}

out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        shape = '<clipPath id="c"><rect width="100" height="100" rx="23.5"/></clipPath><g clip-path="url(#c)">'
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{shape}{bg}{body}</g></svg>'
        (out / f"{i:02d}_{name}_{kind}.svg").write_text(svg.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
