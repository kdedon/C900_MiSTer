"""PC keyboard to C900 keyboard map (docs/img/keymap-c900.svg).

  gen_kbd_img.py [outdir]

The map is parsed from rtl/host/ps2_kbd_matrix.sv. The PNG is the SVG
rendered at 2x (headless Firefox).

Drawing code from VT420_MiSTer's gen_kbd_img.py, relicensed GPL-2 by its author.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.join(HERE, '..', 'rtl', 'host', 'ps2_kbd_matrix.sv')

U = 72           # pixels per key unit
PAD = 3          # gap between keys
BLACK, GREY = '#000', '#888'
UP, LEFT, RIGHT, DOWN = '\u2191', '\u2190', '\u2192', '\u2193'

# C900 code -> keycap legend; '\n' splits lines, upper legend first
LEGEND = {
    0x01: 'Esc', 0x02: '!\n1', 0x03: '@\n2', 0x04: '\u00a3 #\n3', 0x05: '$\n4',
    0x06: '%\n5', 0x07: '^\n6', 0x08: '&\n7', 0x09: '*\n8', 0x0A: '(\n9',
    0x0B: ')\n0', 0x0C: '_\n-', 0x0D: '+\n=', 0x0E: LEFT, 0x0F: '\u21e5',
    0x1A: '{\n[', 0x1B: '}\n]', 0x1C: '\u21b5', 0x27: ':\n;', 0x28: '"\n\'',
    0x29: '~\n`', 0x2B: '|\n\\', 0x33: '<\n,', 0x34: '>\n.', 0x35: '?\n/',
    0x37: '*\nPF3', 0x39: '',
    0x45: 'F14\nScreen/Print', 0x46: 'F15\nStop/Continue',
    0x47: '7', 0x48: '8', 0x49: '9', 0x4A: '-', 0x4B: '4', 0x4C: '5', 0x4D: '6',
    0x4E: '+', 0x4F: '1', 0x50: '2', 0x51: '3', 0x52: '0', 0x53: '.',
    0x54: 'F11\nHelp', 0x55: 'Del', 0x56: 'F12\nClear/Home', 0x57: 'F13\nPop/Push',
    0x58: 'CE\nPF1', 0x59: 'PF2', 0x5A: '/\nPF4', 0x5B: 'W1', 0x5C: 'W2', 0x5D: 'W3',
    0x5E: 'Enter', 0x5F: UP, 0x60: LEFT, 0x61: RIGHT, 0x62: DOWN,
    'lshift': '\u21e7', 'rshift': '\u21e7', 'caps': 'Caps\nLock', 'ctrl': 'Ctrl', 'alt': 'Alt',
}
LEGEND.update({c: n for c, n in zip(range(0x10, 0x1A), 'QWERTYUIOP')})
LEGEND.update({c: n for c, n in zip(range(0x1E, 0x27), 'ASDFGHJKL')})
LEGEND.update({c: n for c, n in zip(range(0x2C, 0x33), 'ZXCVBNM')})
LEGEND.update({0x3B + i: 'F%d' % (i + 1) for i in range(10)})

MODS = ('lshift', 'caps', 'rshift', 'ctrl', 'alt')   # mods[0..4]


def parse_rtl(path=RTL):
    """(E0, set-2 code) -> C900 code, or a MODS name."""
    text = open(path).read()
    out, slot = {}, {}
    for e0, sc, idx, code in re.findall(
            r"\{1'b([01]), 8'h([0-9A-F]{2})\}: begin hit = 1'b1; idx = 7'd(\d+); end"
            r"\s*// (?:XT|C900) ([0-9A-F]{2})", text):
        code = int(code, 16)
        assert slot.setdefault(code, idx) == idx, hex(code)
        out[(int(e0), int(sc, 16))] = code
    for keys, sel in re.findall(r"((?:\{1'b[01], 8'h[0-9A-F]{2}\}, )*\{1'b[01], 8'h[0-9A-F]{2}\}):"
                                r" mod_sel = 5'b([01]{5});", text):
        for e0, sc in re.findall(r"\{1'b([01]), 8'h([0-9A-F]{2})\}", keys):
            out[(int(e0), int(sc, 16))] = MODS[4 - sel.index('1')]
    assert len(out) > 90, 'table not found in ' + path
    return out


# US 104-key layout: (x, y, w, h, PC name, (E0, set-2 code))
def pc_layout():
    k = []

    def row(y, x, keys):
        for name, w, code in keys:
            k.append((x, y, w, 1, name, code))
            x += w
    row(0, 0, [('Esc', 1, (0, 0x76))])
    codes = {'F1': 0x05, 'F2': 0x06, 'F3': 0x04, 'F4': 0x0C, 'F5': 0x03, 'F6': 0x0B,
             'F7': 0x83, 'F8': 0x0A, 'F9': 0x01, 'F10': 0x09, 'F11': 0x78, 'F12': 0x07}
    for x0, names in ((2, 'F1 F2 F3 F4'), (6.5, 'F5 F6 F7 F8'), (11, 'F9 F10 F11 F12')):
        row(0, x0, [(n, 1, (0, codes[n])) for n in names.split()])
    row(0, 15.25, [('PrtSc', 1, (1, 0x7C)), ('ScrLk', 1, (0, 0x7E)), ('Pause', 1, (1, 0x77))])
    y = 1.5
    row(y, 0, [(n, 1, (0, c)) for n, c in zip('` 1 2 3 4 5 6 7 8 9 0 - ='.split(),
               (0x0E, 0x16, 0x1E, 0x26, 0x25, 0x2E, 0x36, 0x3D, 0x3E, 0x46, 0x45, 0x4E, 0x55))]
        + [('Backspace', 2, (0, 0x66))])
    row(y + 1, 0, [('Tab', 1.5, (0, 0x0D))] + [(n, 1, (0, c)) for n, c in zip(
        'Q W E R T Y U I O P [ ]'.split(),
        (0x15, 0x1D, 0x24, 0x2D, 0x2C, 0x35, 0x3C, 0x43, 0x44, 0x4D, 0x54, 0x5B))]
        + [('\\', 1.5, (0, 0x5D))])
    row(y + 2, 0, [('Caps Lock', 1.75, (0, 0x58))] + [(n, 1, (0, c)) for n, c in zip(
        "A S D F G H J K L ; '".split(),
        (0x1C, 0x1B, 0x23, 0x2B, 0x34, 0x33, 0x3B, 0x42, 0x4B, 0x4C, 0x52))]
        + [('Enter', 2.25, (0, 0x5A))])
    row(y + 3, 0, [('Shift', 2.25, (0, 0x12))] + [(n, 1, (0, c)) for n, c in zip(
        'Z X C V B N M , . /'.split(), (0x1A, 0x22, 0x21, 0x2A, 0x32, 0x31, 0x3A, 0x41, 0x49, 0x4A))]
        + [('Shift', 2.75, (0, 0x59))])
    row(y + 4, 0, [('Ctrl', 1.25, (0, 0x14)), ('Win', 1.25, (1, 0x1F)), ('Alt', 1.25, (0, 0x11)),
                   ('Space', 6.25, (0, 0x29)), ('Alt', 1.25, (1, 0x11)), ('Win', 1.25, (1, 0x27)),
                   ('Menu', 1.25, (1, 0x2F)), ('Ctrl', 1.25, (1, 0x14))])
    row(y, 15.25, [('Insert', 1, (1, 0x70)), ('Home', 1, (1, 0x6C)), ('PgUp', 1, (1, 0x7D))])
    row(y + 1, 15.25, [('Delete', 1, (1, 0x71)), ('End', 1, (1, 0x69)), ('PgDn', 1, (1, 0x7A))])
    row(y + 3, 16.25, [(UP, 1, (1, 0x75))])
    row(y + 4, 15.25, [(LEFT, 1, (1, 0x6B)), (DOWN, 1, (1, 0x72)), (RIGHT, 1, (1, 0x74))])
    row(y, 18.5, [('Num', 1, (0, 0x77)), ('/', 1, (1, 0x4A)), ('*', 1, (0, 0x7C)), ('-', 1, (0, 0x7B))])
    row(y + 1, 18.5, [('7', 1, (0, 0x6C)), ('8', 1, (0, 0x75)), ('9', 1, (0, 0x7D))])
    row(y + 2, 18.5, [('4', 1, (0, 0x6B)), ('5', 1, (0, 0x73)), ('6', 1, (0, 0x74))])
    row(y + 3, 18.5, [('1', 1, (0, 0x69)), ('2', 1, (0, 0x72)), ('3', 1, (0, 0x7A))])
    row(y + 4, 18.5, [('0', 2, (0, 0x70)), ('.', 1, (0, 0x71))])
    k.append((21.5, y + 1, 1, 2, '+', (0, 0x79)))
    k.append((21.5, y + 3, 1, 2, 'Enter', (1, 0x5A)))
    return k


def lines(code):
    return [(t, BLACK) for t in LEGEND[code].split('\n')] if code in LEGEND else []


def fit(text, w, size):
    """Font size that fits text in w pixels (sans glyphs ~0.6 em)."""
    return min(size, w / (0.62 * max(len(text), 1)))


def key_svg(x, y, w, h, corner, lab, size=15):
    px, py, pw, ph = x * U + PAD, y * U + PAD, w * U - 2 * PAD, h * U - 2 * PAD
    s = ['<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="6" fill="#fff" '
         'stroke="#222" stroke-width="1.5"/>' % (px, py, pw, ph)]
    corner = corner.split('\n') if corner else []
    lab = [(u, c) for t, c in lab for u in split(t, pw - 10, size)]
    for i, t in enumerate(corner):
        s.append('<text x="%.1f" y="%.1f" font-size="9" fill="%s">%s</text>'
                 % (px + 4, py + 11 + 10 * i, GREY, esc(t)))
    if lab:
        sizes = [fit(t, pw - 10, size if len(lab) < 3 else 12) for t, _ in lab]
        top = 2 + 10 * len(corner) if corner else 0
        shrink = min(1, (ph - top - 4) / (sum(sizes) * 1.15))
        sizes = [sz * shrink for sz in sizes]
        total = sum(sizes) * 1.15
        ty = py + top + (ph - top - total) / 2
        for (t, c), sz in zip(lab, sizes):
            ty += sz * 1.15
            s.append('<text x="%.1f" y="%.1f" font-size="%.1f" fill="%s" text-anchor="middle">%s</text>'
                     % (px + pw / 2, ty - sz * 0.25, sz, c, esc(t)))
    return s


def split(t, w, size):
    """Break a long 'a/b' legend after the slash."""
    i = t.find('/')
    return [t[:i + 1], t[i + 1:]] if 0 < i < len(t) - 1 and fit(t, w, size) < 10 else [t]


def esc(t):
    return t.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def svg(keys, width, height, note):
    s = ['<?xml version="1.0" encoding="UTF-8"?>',
         '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" '
         'font-family="DejaVu Sans, Verdana, Arial, sans-serif">' % (width, height, width, height),
         '<rect width="100%" height="100%" fill="#fff"/>']
    for k in keys:
        s += key_svg(*k)
    s.append('<text x="%d" y="%d" font-size="13">' % (PAD, height - 10) + ''.join(
        '<tspan fill="%s">%s</tspan>' % (c, esc(t)) for t, c in note) + '</text>')
    s.append('</svg>')
    return '\n'.join(s) + '\n'


def pc_map(ps2):
    keys = [(x, y, w, h, name, lines(ps2[code]) if code in ps2 else [])
            for x, y, w, h, name, code in pc_layout()]
    missing = set(ps2) - {k[5] for k in pc_layout()} - {(0, 0x61)}   # ISO key
    assert not missing, missing
    note = [('Black: C900 key.  ', BLACK), ('Grey: PC key.', GREY)]
    return svg(keys, int(22.5 * U) + 2 * PAD, int(6.5 * U) + 30, note)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'docs', 'img')
    ps2 = parse_rtl()
    with open(os.path.join(out, 'keymap-c900.svg'), 'w', encoding='ascii',
              errors='xmlcharrefreplace') as f:
        f.write(pc_map(ps2))
    print('keymap-c900.svg')


if __name__ == '__main__':
    main()
