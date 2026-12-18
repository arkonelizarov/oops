# Logo ideas as SVG on a 100 x 100 tile. F is the mark, B is what shows through it.
IDEAS = {
 "elephant": '''<path fill="F" d="M13 84V46A31 31 0 0 1 44 15C64 15 75 30 75 50V67A4 4 0 0 0 83 67V60H92V67A13.5 13.5 0 0 1 65 67C60 78 42 84 13 84Z"/><path fill="none" stroke="B" stroke-width="5" d="M40 8C60 30 54 60 8 62"/><circle fill="B" cx="61.5" cy="40" r="5.5"/>''',
 "fish": '''<path fill="F" d="M9 25A38 38 0 0 1 32 37A31 31 0 1 1 32 63A38 38 0 0 1 9 75A42 42 0 0 0 9 25Z"/><circle fill="B" cx="91" cy="55" r="9.5"/><path fill="none" stroke="B" stroke-width="5" d="M50 12Q36 50 50 88"/><circle fill="B" cx="65" cy="41" r="5.5"/>''',
 "Ё": '''<path fill="F" d="M42 37H71a6.5 6.5 0 0 1 0 13H49v5.500H71a6.5 6.5 0 0 1 0 13H49v5.500H71a6.5 6.5 0 0 1 0 13H42A20 20 0 0 1 22 67V57A20 20 0 0 1 42 37Z"/><circle fill="F" cx="38" cy="21" r="8.5"/><circle fill="F" cx="65" cy="21" r="8.5"/>''',
 "R": '''<path fill="F" d="M20 15H55A23.5 23.5 0 0 1 66 59L82 85H61L46 61H40V85H20Z"/><circle fill="B" cx="54" cy="38" r="7"/>''',
 "oh": '''<circle fill="F" cx="50" cy="50" r="36"/><circle fill="B" cx="37" cy="38" r="5.2"/><circle fill="B" cx="63" cy="38" r="5.2"/><ellipse fill="B" cx="50" cy="63" rx="9.5" ry="11.5"/>''',
 "duck": '''<path fill="F" d="M9 45C20 54 32 53 38 45A21 21 0 1 1 73 44C80 50 83 57 81 65C78 78 68 85 54 85H42C21 85 9 68 9 45Z"/><path fill="F" d="M70 20C82 22 90 27 94 34C88 42 80 44 70 42Z"/><path fill="none" stroke="B" stroke-width="5" d="M72 8Q79 28 72 44.500"/><circle fill="B" cx="59" cy="29" r="5.5"/>''',
 "snail": '''<path fill="F" d="M7 85A18 18 0 0 1 25 67H62A11 11 0 0 0 73 56V35A9.5 9.5 0 0 1 92 35V60A25 25 0 0 1 67 85Z"/><circle fill="B" cx="39" cy="43" r="34"/><circle fill="F" cx="39" cy="43" r="29"/><path fill="none" stroke="B" stroke-width="5" stroke-linecap="round" d="M39 43A5.500 5.500 0 0 1 50 43A11.500 11.500 0 0 1 27 43A17.500 17.500 0 0 1 62 43"/><circle fill="B" cx="82.500" cy="36" r="4"/>''',
 "cat": '''<path fill="F" d="M28 11L42 21H58L72 11V36C72 43 69 48 65 52C76 60 80 72 80 87H20C20 72 24 60 35 52C31 48 28 43 28 36Z"/><circle fill="B" cx="41.500" cy="35" r="4.600"/><circle fill="B" cx="58.500" cy="35" r="4.600"/><path fill="none" stroke="B" stroke-width="5" d="M84 66C62 62 44 70 42 92"/>''',
 "dog": '''<path fill="F" d="M16 85V42A27 27 0 0 1 43 15C56 15 65 21 69 31L86 35A8 8 0 0 1 92 43V46A15 15 0 0 1 77 61H65C62 77 44 85 16 85Z"/><path fill="none" stroke="B" stroke-width="5" stroke-linecap="round" d="M42 8C40 22 52 34 48 50C45 62 30 62 27 50C25 42 28 34 28 28"/><circle fill="B" cx="62" cy="36" r="5"/>''',
 "octopus": '''<path fill="F" d="M18 46A32 32 0 0 1 82 46V78.5a6.5 6.5 0 0 1 -13 0V66h-4V78.5a6.5 6.5 0 0 1 -13 0V66h-4V78.5a6.5 6.5 0 0 1 -13 0V66h-4V78.5a6.5 6.5 0 0 1 -13 0Z"/><circle fill="B" cx="38" cy="47" r="5.500"/><circle fill="B" cx="62" cy="47" r="5.500"/>''',
 "PARROT": '''<g transform="translate(-18.6 -16.7) scale(1.282)"><path fill="F" fill-rule="evenodd" d="M25 85L25 42C25 29.3 35.3 19 48 19C52 19 55.8 19.7 59.2 21.3C55.6 31.5 56.5 42 64 49.6C64.6 69 50 85 25 85Z M63.3 21.3C77.5 22.5 87.5 36 80 56C77.3 50.5 73 48 67.6 47.6C60.8 41 59.9 31 63.3 21.3Z M52 39C52 42.31 49.31 45 46 45C42.69 45 40 42.31 40 39C40 35.69 42.69 33 46 33C49.31 33 52 35.69 52 39Z"/></g>''',
}
IDEAS.pop("PARROT")  # only for comparing while drawing
import sys, pathlib
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        (out / f"{i:02d}-{name}-{kind}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{bg}{body}</svg>'.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
