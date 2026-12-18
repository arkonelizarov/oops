# Logo ideas as SVG on a 100 x 100 tile. F is the mark, B is what shows through it.
# All of them are a lock that keeps EN.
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

def E(cx, cy, h, c="F"):
    t, w = h * .255, h * .66; x, y, g = cx - w / 2, cy - h / 2, (h - 3 * t) / 2; s, m = x + t * 1.1, x + w * .93
    return poly([(x, y), (x + w, y), (x + w, y + t), (s, y + t), (s, y + t + g), (m, y + t + g), (m, y + 2 * t + g), (s, y + 2 * t + g),
                 (s, y + h - t), (x + w, y + h - t), (x + w, y + h), (x, y + h)], c)

def N(cx, cy, h, c="F"):
    w, b, k = h * .82, h * .268, h * .42; n, y, r = cx - w / 2, cy - h / 2, cx + w / 2
    return poly([(n, y), (n + b, y), (r - b, y + h - k), (r - b, y), (r, y), (r, y + h), (r - b, y + h), (n + b, y + k), (n + b, y + h), (n, y + h)], c)

def R(cx, cy, h, c="F", back="B"):
    k = h / 70
    return f'<g transform="translate({cx - 51 * k:.2f} {cy - 50 * k:.2f}) scale({k:.4f})"><path fill="{c}" d="M20 15H55A23.5 23.5 0 0 1 66 59L82 85H60L46 61H40V85H20Z"/>' \
        f'<path fill="{back}" d="M40 32H54a6.500 6.500 0 0 1 0 13H40Z"/></g>'

def U(cx, cy, h, c="F"):
    w, t = h * .76, h * .27; r = (w - t) / 2; y = cy - h / 2
    return f'<path fill="none" stroke="{c}" stroke-width="{t:.2f}" d="M{cx - r:.2f} {y:.2f}V{y + h - r - t / 2:.2f}A{r:.2f} {r:.2f} 0 0 0 {cx + r:.2f} {y + h - r - t / 2:.2f}V{y:.2f}"/>'

def windows(y, h, inside):
    """Two dials of a combination lock."""
    w = f'<rect x="17.500" y="{y}" width="30.500" height="{h}" rx="7"/><rect x="52" y="{y}" width="30.500" height="{h}" rx="7"/>'
    return f'<g fill="B">{w}</g><clipPath id="w">{w}</clipPath><g clip-path="url(#w)">{inside}</g>'

IDEAS = {
    "Code lock": shackle(46, 19, 11, 11) + rect(9, 41, 82, 50, 14) + windows(49, 34, E(32.75, 66, 23) + N(67.25, 66, 23)),
    "Code lock, turning": shackle(44, 19, 11, 10) + rect(9, 39, 82, 53, 14)
        + windows(46, 39, "".join(E(32.75, y, 19) + N(67.25, y, 19) if y == 65.5 else R(32.75, y, 19) + U(67.25, y, 19) for y in (41.5, 65.5, 89.5))),
    "Letters lock": shackle(48.2, 27.15, 11.6, .2) + en(50, 69, 42, "F", .13),
    "Arch lock": '<path fill="F" d="M14 43A36 34 0 0 1 86 43Z"/><path fill="B" d="M35 44A15 15 0 0 1 65 44Z"/><path fill="F" d="M14 48H86V77A14 14 0 0 1 72 91H28A14 14 0 0 1 14 77Z"/>' + en(50, 69.5, 27),
    "One piece": '<path fill="F" d="M14 45A36 36 0 0 1 86 45V77A14 14 0 0 1 72 91H28A14 14 0 0 1 14 77Z"/><path fill="B" d="M33 43A17 17 0 0 1 67 43Z"/>' + en(50, 67, 29),
    "World lock": '<path fill="F" d="M14 45A36 36 0 0 1 86 45Z"/><path fill="none" stroke="B" stroke-width="4.5" d="M50 6V46M31 46C31 28 38 14 50 7C62 14 69 28 69 46M16 28.500H84"/>'
        + rect(10, 50, 80, 41, 12) + en(50, 70.5, 25),
    "Spoken lock": shackle(42, 18, 11, 10) + '<path fill="F" d="M26 36H74A16 16 0 0 1 90 52V62A16 16 0 0 1 74 78H44L24 95V78A15 15 0 0 1 10 62V52A16 16 0 0 1 26 36Z"/>' + en(50, 57, 25),
    "Key lock": shackle(39, 18, 11, 8) + rect(12, 50, 76, 43, 15) + '<rect fill="F" stroke="B" stroke-width="8" x="12" y="34" width="76" height="49" rx="15"/>' + rect(12, 34, 76, 49, 15) + en(50, 58.5, 28),
    "Leaf lock": shackle(47, 20, 13, 12) + '<path fill="F" d="M12 41H64A24 24 0 0 1 88 65V67A24 24 0 0 1 64 91H12Z"/>' + en(48, 66, 28),
    "App lock": shackle(42, 18, 11, 9) + rect(10, 36, 80, 56, 13) + '<path stroke="B" stroke-width="4.500" d="M8 51.500H92"/>'
        + "".join(f'<circle fill="B" cx="{x}" cy="43.500" r="2.600"/>' for x in (21, 29.5, 38)) + en(50, 71.5, 24),
}

out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        shape = '<clipPath id="c"><rect width="100" height="100" rx="23.5"/></clipPath><g clip-path="url(#c)">'
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{shape}{bg}{body}</g></svg>'
        (out / f"{i:02d}_{name}_{kind}.svg").write_text(svg.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
