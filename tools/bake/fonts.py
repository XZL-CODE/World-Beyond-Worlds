"""Makes the fonts in art/fonts/ from open-licensed npm packages: only the characters the game can need, as woff2.

    python3 tools/bake/fonts.py        (needs npm and fonttools)

Chinese: all of GB2312, and every character found in text/*.gd. The Chinese fonts carry no Latin letters, so these always come from
Newsreader; they do carry the quotes and dashes, which have their own width in Chinese.
"""
import glob
import os
import shutil
import subprocess
import tarfile
import tempfile

from fontTools import subset
from fontTools.merge import Merger
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "fonts")
FROM = os.path.join(ROOT, "build", "fonts")
PACKAGES = ["noto-serif-sc", "newsreader", "ma-shan-zheng"]
MARKS = "，。、；：？！“”‘’（）《》〈〉【】「」—…·　"

# file, package, weight and style, what it holds
FONTS = [
    ("noto_serif_sc_400", "noto-serif-sc", "400-normal", "han"),
    ("noto_serif_sc_600", "noto-serif-sc", "600-normal", "han"),
    ("ma_shan_zheng", "ma-shan-zheng", "400-normal", "all"),
    ("newsreader_400", "newsreader", "400-normal", "latin"),
    ("newsreader_600", "newsreader", "600-normal", "latin"),
    ("newsreader_400_italic", "newsreader", "400-italic", "latin"),
]


def fetch():
    os.makedirs(FROM, exist_ok=True)
    for p in PACKAGES:
        if os.path.isdir(os.path.join(FROM, p)):
            continue
        name = subprocess.run(["npm", "pack", "--silent", "@fontsource/" + p], cwd=FROM, check=True, capture_output=True, text=True).stdout.split()[-1]
        with tarfile.open(os.path.join(FROM, name)) as t:
            t.extractall(os.path.join(FROM, p), filter="data")


def han():
    """GB2312, both levels, and whatever else the texts use."""
    out = set()
    for a in range(0xB0, 0xF8):
        for b in range(0xA1, 0xFF):
            try:
                out.add(bytes([a, b]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    for path in glob.glob(os.path.join(ROOT, "text", "*.gd")):
        with open(path, encoding="utf-8") as f:
            out |= {c for c in f.read() if ord(c) >= 0x2E80}
    return {ord(c) for c in out} | {ord(c) for c in MARKS}


def cut(path, want, to):
    """The wanted characters of one file, without layout tables: the merger needs plain fonts."""
    o = subset.Options()
    o.layout_features = [] if to.endswith("_bare.ttf") else ["kern", "liga", "mark", "mkmk", "ccmp"]
    o.hinting = False
    o.drop_tables += ["STAT", "BASE", "vhea", "vmtx"] + (["GSUB", "GPOS", "GDEF"] if to.endswith("_bare.ttf") else [])
    f = subset.load_font(path, o)
    s = subset.Subsetter(o)
    s.populate(unicodes=want)
    s.subset(f)
    f.flavor = None
    f.save(to)


def make(name, package, cut_name, holds):
    files = os.path.join(FROM, package, "package", "files")
    want = han() | (set(range(0x20, 0x250)) if holds == "all" else set())
    if holds == "latin":
        want = set(range(0x20, 0x250)) | set(range(0x2010, 0x2040)) | {0x2212, 0x2032, 0x2033, 0x20AC, 0x2122}
    left = set(want)
    # whole scripts first, then the numbered pieces for what is still missing
    pieces = sorted(glob.glob(os.path.join(files, "%s-*-%s*.woff2" % (package, cut_name))), key=lambda p: (not p.endswith("normal.woff2") and not p.endswith("italic.woff2"), "extra" in p, p))
    with tempfile.TemporaryDirectory() as tmp:
        parts = []
        for p in pieces:
            have = set(TTFont(p, lazy=True).getBestCmap()) & left
            if have:
                parts.append(os.path.join(tmp, "%d%s.ttf" % (len(parts), "_bare" if holds != "latin" else "")))
                cut(p, have, parts[-1])
                left -= have
        font = Merger().merge(parts) if len(parts) > 1 else TTFont(parts[0])
        font.flavor = "woff2"
        to = os.path.join(OUT, name + ".woff2")
        font.save(to)
    lost = "".join(chr(c) for c in sorted(left) if c > 0x2E80)
    print("%-24s %5d characters %5d kB  missing: %s" % (name, len(want) - len(left), os.path.getsize(to) // 1024, lost if len(lost) < 60 else len(lost)))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    fetch()
    for f in FONTS:
        make(*f)
    for p in PACKAGES:
        shutil.copy(os.path.join(FROM, p, "package", "LICENSE"), os.path.join(OUT, "LICENSE_%s.txt" % p.replace("-", "_")))
