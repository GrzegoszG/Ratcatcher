#!/usr/bin/env python3
"""Buduje wersje LOVE: generuje love/game/sprites.lua i web/sprites.js z grafiki w tools/build.py,
sklada dist/szczurolap.love i paczke PortMaster dist/szczurolap.zip.
Uzycie: python3 tools/build_love.py"""
import os
import zipfile

from build import ROOT, S

GAME = os.path.join(ROOT, "love", "game")
PORT = os.path.join(ROOT, "love", "port")
DIST = os.path.join(ROOT, "dist")


def add(z, name, data, mode=0o644):
    # stala data: ten sam kod daje te sama paczke
    i = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
    i.external_attr = (0o100000 | mode) << 16
    i.compress_type = zipfile.ZIP_DEFLATED
    z.writestr(i, data)


def read(*p):
    with open(os.path.join(*p), "rb") as f:
        return f.read()


with open(os.path.join(GAME, "sprites.lua"), "w", newline="\n") as f:
    f.write("-- wygenerowane przez tools/build_love.py, nie edytuj\nreturn {\n")
    for n, rows in sorted(S.items()):
        f.write("  [%d] = { %s },\n" % (n, ", ".join('"%s"' % r for r in rows)))
    f.write("}\n")

with open(os.path.join(ROOT, "web", "sprites.js"), "w", newline="\n") as f:
    f.write("// wygenerowane przez tools/build_love.py, nie edytuj\nconst SPRITES = {\n")
    for n, rows in sorted(S.items()):
        f.write("  %d: [%s],\n" % (n, ", ".join('"%s"' % r for r in rows)))
    f.write("};\n")

os.makedirs(DIST, exist_ok=True)
love = os.path.join(DIST, "szczurolap.love")
with zipfile.ZipFile(love, "w") as z:
    for n in sorted(os.listdir(GAME)):
        add(z, n, read(GAME, n))

sh = read(PORT, "Szczurolap.sh")
assert b"\r" not in sh, "CRLF w skrypcie = czarny ekran na konsoli"
with zipfile.ZipFile(os.path.join(DIST, "szczurolap.zip"), "w") as z:
    add(z, "Szczurolap.sh", sh, 0o755)
    add(z, "szczurolap/port.json", read(PORT, "port.json"))
    add(z, "szczurolap/szczurolap.love", read(love))
    for n in sorted(os.listdir(os.path.join(PORT, "licenses"))):
        add(z, "szczurolap/licenses/" + n, read(PORT, "licenses", n))
print("zapisano dist/szczurolap.love i dist/szczurolap.zip")
