# Logo ideas as SVG on a 100 x 100 tile. F is the mark, B is what shows through it.
IDEAS = {
 'Oops!': '''<g transform="rotate(10 50 50)"><rect fill="F" x="32" y="8" width="36" height="48" rx="11"/><rect fill="F" x="32" y="61" width="36" height="32" rx="11"/></g>''',
 'Key for a key': '''<rect fill="F" x="13" y="22" width="74" height="68" rx="19"/><rect fill="F" stroke="B" stroke-width="9" x="13" y="9" width="74" height="68" rx="19" style="paint-order:stroke"/><rect fill="F" x="13" y="9" width="74" height="68" rx="19"/><circle fill="B" cx="50" cy="35" r="10.500"/><path fill="B" d="M45.500 40H54.500L60 61H40Z"/>''',
 'Key of keys': '''<g transform="translate(47 50) scale(.88) rotate(-42) translate(-50 -50)"><path fill="F" fill-rule="evenodd" d="M16 27H38A13 13 0 0 1 51 40V43.500H97V56.500H51V60A13 13 0 0 1 38 73H16A13 13 0 0 1 3 60V40A13 13 0 0 1 16 27ZM22 42A5 5 0 0 0 17 47V53A5 5 0 0 0 22 58H32A5 5 0 0 0 37 53V47A5 5 0 0 0 32 42Z"/><rect fill="F" x="64" y="60.500" width="14.500" height="14.500" rx="4"/><rect fill="F" x="82.500" y="60.500" width="14.500" height="14.500" rx="4"/></g>''',
 'Cursor flag': '''<path fill="none" stroke="F" stroke-width="9.500" d="M27 15V85M15 15.500H39M15 84.500H39"/><path fill="F" d="M36.500 26C52 17 64 35 89 25V58C64 68 52 50 36.500 59Z"/>''',
 'Undo O': '''<path fill="none" stroke="F" stroke-width="18" d="M49 28A27 27 0 1 1 23 55"/><path fill="F" stroke="F" stroke-width="5" stroke-linejoin="round" d="M50 10V46L24 28Z"/>''',
 'Loose key': '''<rect fill="F" x="12" y="12" width="35" height="35" rx="10.500"/><rect fill="F" x="52" y="12" width="35" height="35" rx="10.500"/><rect fill="F" x="12" y="52" width="35" height="35" rx="10.500"/><rect fill="F" x="56" y="57" width="35" height="35" rx="10.500" transform="rotate(24 73.500 74.500)"/>''',
 'Typing talk': '''<path fill="F" d="M30 12H70A19 19 0 0 1 89 31V51A19 19 0 0 1 70 70H42L20 89V67A19 19 0 0 1 11 51V31A19 19 0 0 1 30 12Z"/><path fill="none" stroke="B" stroke-width="6.500" d="M50 27V55M41 27H59M41 55H59"/>''',
 'Pinned key': '''<g transform="translate(49 51) scale(.9) rotate(38) translate(-50 -50)"><rect fill="F" x="27" y="4" width="46" height="26" rx="9"/><path fill="F" d="M36 34.500H64L67 52H33Z"/><rect fill="F" x="20" y="52" width="60" height="12" rx="6"/><path fill="F" d="M46 68.500H54L50 98Z"/></g>''',
 'Quote keys': '''<path fill="F" d="M21 22H36A11 11 0 0 1 47 33V54C47 69 39 77 24 81L20.500 71.500C28 69.500 32 66 33 59H21A11 11 0 0 1 10 48V33A11 11 0 0 1 21 22Z"/><path fill="F" transform="translate(43 0)" d="M21 22H36A11 11 0 0 1 47 33V54C47 69 39 77 24 81L20.500 71.500C28 69.500 32 66 33 59H21A11 11 0 0 1 10 48V33A11 11 0 0 1 21 22Z"/>''',
 'Jumped key': '''<rect fill="F" x="25" y="18" width="50" height="28" rx="11"/><rect fill="F" stroke="B" stroke-width="9" x="25" y="9" width="50" height="28" rx="11" style="paint-order:stroke"/><rect fill="F" x="25" y="9" width="50" height="28" rx="11"/><path fill="none" stroke="F" stroke-width="7" stroke-linejoin="round" stroke-linecap="round" d="M36 54L64 60L36 67L64 74"/><rect fill="F" x="15" y="80" width="70" height="12" rx="6"/>''',
}
import sys, pathlib
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        (out / f"{i:02d}_{name}_{kind}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{bg}{body}</svg>'.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
