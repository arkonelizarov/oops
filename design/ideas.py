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

def arch(r, inner, top, foot, bend=None):
    """A solid shackle: outer half-width r, opening half-width inner, feet at foot."""
    o, i = bend or r, min(inner, bend or inner)
    t = top + r - inner
    return f'<path fill="F" fill-rule="evenodd" d="M{50 - r} {foot}V{top + o}A{o} {o} 0 0 1 {50 - r + o} {top}H{50 + r - o}A{o} {o} 0 0 1 {50 + r} {top + o}V{foot}H{50 + inner}V{t + i}A{i} {i} 0 0 0 {50 + inner - i} {t}H{50 - inner + i}A{i} {i} 0 0 0 {50 - inner} {t + i}V{foot}Z"/>'

IDEAS = {
    "Shoulders": arch(29, 16, 8, 46) + rect(12, 43, 76, 49, 13) + en(50, 67.5, 29),
    "Tall opening": arch(36, 22, 6, 46.5) + '<path fill="F" d="M14 46H86V79A14 14 0 0 1 72 93H28A14 14 0 0 1 14 79Z"/>' + en(50, 69.5, 29),
    "Soft shoulders": arch(27, 14.5, 7, 48) + '<path fill="F" d="M23 32C23 41 11 40 11 52V78A14 14 0 0 0 25 92H75A14 14 0 0 0 89 78V52C89 40 77 41 77 32H76V44H24V32Z"/>' + en(50, 67.5, 29),
    "Seam": arch(31, 17, 7, 41.5) + rect(11, 46, 78, 46, 13) + en(50, 69, 29),
    "High shackle": arch(27, 15, 5, 52) + rect(15, 49, 70, 45, 12) + en(50, 71.5, 27),
    "Round body": arch(27, 15.5, 4, 48) + '<circle fill="F" cx="50" cy="62" r="33"/>' + en(50, 63.5, 27),
    "Square shackle": arch(28, 15, 8, 46, 14) + rect(12, 42, 76, 50, 13) + en(50, 67, 29),
    "Sharp body": arch(29, 16, 8, 46) + rect(12, 43, 76, 49, 3) + en(50, 67.5, 30),
    "Heavy": arch(33, 16, 6, 46) + rect(7, 43, 86, 50, 16) + en(50, 68, 33),
    "Keyhole": arch(29, 16, 6, 42) + rect(12, 39, 76, 54, 13) + en(50, 58.5, 25)
        + '<circle fill="B" cx="50" cy="79" r="4.500"/><path fill="B" d="M48 80H52L54 94H46Z"/>',
}

out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        shape = '<clipPath id="c"><rect width="100" height="100" rx="23.5"/></clipPath><g clip-path="url(#c)">'
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{shape}{bg}{body}</g></svg>'
        (out / f"{i:02d}_{name}_{kind}.svg").write_text(svg.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
