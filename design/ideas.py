# Logo ideas as SVG on a 100 x 100 tile. F is the mark, B is what shows through it.
IDEAS = {
 'N - И': '''<path fill="F" d="M14 16H38L86 84H62Z"/><rect fill="F" x="14" y="16" width="20" height="68"/><rect fill="F" x="66" y="16" width="20" height="68"/><path fill="none" stroke="B" stroke-width="4.500" d="M36.200 10V90M63.800 10V90"/>''',
 'E - Ё': '''<path fill="F" d="M22 37H72V50H42V55.500H68V67.500H42V73H72V86H22Z"/><circle fill="F" cx="34" cy="20" r="9"/><circle fill="F" cx="60" cy="20" r="9"/>''',
 'O - Щ key': '''<rect fill="F" x="11" y="11" width="78" height="78" rx="20"/><circle fill="none" stroke="B" stroke-width="8" cx="36" cy="35" r="10.500"/><path fill="none" stroke="B" stroke-width="6.500" d="M46.250 50V70.750H73.500V79M58.250 50V70M70.250 50V70"/>''',
 'Я - R': '''<path fill="F" d="M52.500 17H69A20.500 20.500 0 0 1 78 56L92 84H75.500L64 59H67.500V84H52.500Z"/><path fill="B" d="M67.500 30.500H68.500a6.500 6.500 0 0 1 0 13H67.500Z"/><g transform="translate(100 0) scale(-1 1)"><path fill="F" d="M52.500 17H69A20.500 20.500 0 0 1 78 56L92 84H75.500L64 59H67.500V84H52.500Z"/><path fill="B" d="M67.500 30.500H68.500a6.500 6.500 0 0 1 0 13H67.500Z"/></g>''',
 'Globe key': '''<rect fill="F" x="13" y="13" width="74" height="74" rx="19"/><g fill="none" stroke="B" stroke-width="5.500"><circle cx="50" cy="50" r="23"/><ellipse cx="50" cy="50" rx="9.500" ry="23"/><path d="M27 50H73"/></g>''',
 'Locked key': '''<path fill="none" stroke="F" stroke-width="11" d="M31 48V32A19 19 0 0 1 69 32V48"/><rect fill="F" x="15" y="42" width="70" height="48" rx="13"/><g transform="translate(50 66) scale(-0.45 0.45) translate(-51 -50)"><path fill="B" d="M20 15H55A23.5 23.5 0 0 1 66 59L82 85H60L46 61H40V85H20Z"/><path fill="F" d="M40 32H54a6.500 6.500 0 0 1 0 13H40Z"/></g>''',
 'Quotes': '''<path id="q" fill="F" d="M12 55C12 42 18 33 29 29L31.500 34.500C26.500 37 24 40.500 23.500 45A10 10 0 1 1 12 55Z"/><path fill="F" transform="translate(22 0)" d="M12 55C12 42 18 33 29 29L31.500 34.500C26.500 37 24 40.500 23.500 45A10 10 0 1 1 12 55Z"/><path fill="none" stroke="F" stroke-width="9.500" d="M61 30L72 47.500L61 65M76 30L87 47.500L76 65"/>''',
 'Tongue': '''<clipPath id="m"><path d="M18 24H82V42A32 32 0 0 1 18 42Z"/></clipPath><path fill="F" d="M18 18H82A7 7 0 0 1 89 25V43A39 39 0 0 1 11 43V25A7 7 0 0 1 18 18Z"/><rect fill="B" x="22" y="28" width="56" height="12" rx="4"/><path fill="B" d="M27 63A23.500 15 0 0 1 73 63A31 31 0 0 1 27 63Z"/><path stroke="F" stroke-width="4.500" stroke-linecap="round" d="M50 57V66"/>''',
 'A - Я': '''<path fill="F" d="M22 9H48A14 14 0 0 1 62 23V37A14 14 0 0 1 48 51H22L8 63V23A14 14 0 0 1 22 9Z"/><g transform="translate(29 29) scale(.36) translate(-50 -50)"><path fill="B" fill-rule="evenodd" d="M39 15H61L86 85H65L61 72H39L35 85H14ZM44 56H56L50 36Z"/></g><path fill="B" d="M53 37H92V90H36V54A17 17 0 0 1 53 37Z"/><path fill="F" d="M55 42H76A14 14 0 0 1 90 56V92L76 81H55A14 14 0 0 1 41 67V56A14 14 0 0 1 55 42Z"/><g transform="translate(65.500 61.500) scale(-.38 .38) translate(-51 -50)"><path fill="B" d="M20 15H55A23.5 23.5 0 0 1 66 59L82 85H60L46 61H40V85H20Z"/><path fill="F" d="M40 32H54a6.500 6.500 0 0 1 0 13H40Z"/></g>''',
 'O - cursor': '''<circle fill="F" cx="50" cy="50" r="38"/><ellipse fill="B" cx="50" cy="50" rx="20" ry="25"/><path fill="none" stroke="F" stroke-width="6" d="M50 36V64M42.500 35H57.500M42.500 65H57.500"/>''',
}
import sys, pathlib
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.svg"): old.unlink()
for i, (name, body) in enumerate(IDEAS.items()):
    for kind, f, b in (("tile", "#000", "#D0FF00"), ("bar", "#000", "#fff")):
        bg = '<rect width="100" height="100" rx="23.5" fill="#D0FF00"/>' if kind == "tile" else ""
        (out / f"{i:02d}_{name}_{kind}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">{bg}{body}</svg>'.replace('"F"', f'"{f}"').replace('"B"', f'"{b}"'))
