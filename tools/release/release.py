#!/usr/bin/env python3
"""Everything about a release that is not building it. Needs nothing but Python. The steps are told in docs/MAKING.md.

  release.py set 1.4.1          writes the version into project.godot and export_presets.cfg
  release.py check              the version is the same everywhere, and tools/release/notes.md is about it, in both languages
  release.py version            prints it
  release.py body               the text of the release page
  release.py manifest DIR       writes DIR/manifest.json: what the game is told, with size and SHA-256 of the packages in DIR
  release.py seal DIR           puts DIR/manifest.json and its signature DIR/manifest.json.sig into DIR/latest.json
"""
import datetime, hashlib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPO = os.environ.get("GITHUB_REPOSITORY", "XZL-CODE/World-Beyond-Worlds")
PACKAGES = {"macos-arm64": "World-Beyond-Worlds-macOS.zip", "windows-x86_64": "World-Beyond-Worlds-Windows.exe"}
LINES = {"project.godot": [r'(config/version=")[^"]*(")'],
         "export_presets.cfg": [r'(application/short_version=")[^"]*(")', r'(application/version=")[^"]*(")',
                                r'(application/file_version=")[^"]*(\.0")', r'(application/product_version=")[^"]*(\.0")']}
NUMBER = r"\d{1,5}\.\d{1,5}\.\d{1,5}"
INSTALL = """
---

## 怎么装

- **Mac**（Apple 芯片，macOS 13 或更新）：下载 [World-Beyond-Worlds-macOS.zip]({base}World-Beyond-Worlds-macOS.zip)，解压，把应用拖进“应用程序”文件夹。它没有经过 Apple 公证，第一次双击会被拦下；这时打开“系统设置 → 隐私与安全性”，拉到底，点“仍要打开”。
- **Windows**（64 位 Windows 10 或 11）：下载 [World-Beyond-Worlds-Windows.exe]({base}World-Beyond-Worlds-Windows.exe)，放进一个自己的文件夹，双击。如果弹出蓝色的提示，点“更多信息”，再点“仍要运行”。
- 1.4.0 以前的版本不会自己更新，要手动换一次；存档会留着。

## How to install

- **Mac** (Apple silicon, macOS 13 or later): download [World-Beyond-Worlds-macOS.zip]({base}World-Beyond-Worlds-macOS.zip), unzip it and drag the app into Applications. It is not notarised by Apple, so the first double-click is stopped: open System Settings → Privacy & Security, scroll down and click Open Anyway.
- **Windows** (64-bit Windows 10 or 11): download [World-Beyond-Worlds-Windows.exe]({base}World-Beyond-Worlds-Windows.exe), put it in a folder of its own and double-click it. If a blue notice appears, click "More info", then "Run anyway".
- Versions before 1.4.0 do not update themselves: replace them by hand once. Your saved journey stays.

`latest.json` is for the game itself.
"""


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def version():
    return re.search(LINES["project.godot"][0].replace("[^\"]*", "([^\"]*)"), read("project.godot")).group(2)


def put(new):
    if not re.fullmatch(NUMBER, new):
        sys.exit("a version looks like 1.4.1")
    for path, lines in LINES.items():
        text = read(path)
        for l in lines:
            text, n = re.subn(l, lambda m: m.group(1) + new + m.group(2), text)
            if n != 1:
                sys.exit(f"{path}: {n} places for {l}, there should be one")
        with open(os.path.join(ROOT, path), "w", encoding="utf-8") as f:
            f.write(text)
    print(f"{new}. Now say what is new in tools/release/notes.md")


def notes():
    """What is new: the version it is about, then the Chinese and the English text."""
    m = re.fullmatch(rf"# ({NUMBER})\s+## 中文\s+(.+?)\s+## English\s+(.+?)\s*", read("tools/release/notes.md").replace("\r\n", "\n"), re.S)
    if not m:
        sys.exit("tools/release/notes.md: it should have '# <version>', '## 中文' and '## English', in this order, with text below both")
    return m.group(1), {"zh": m.group(2), "en": m.group(3)}


def check():
    v, wrong = version(), []
    if not re.fullmatch(NUMBER, v):
        wrong.append(f"project.godot: {v!r} is no version")
    for path, lines in LINES.items():
        for l in lines:
            found = re.findall(l.replace("[^\"]*", "([^\"]*)"), read(path))
            if [f[1] for f in found] != [v]:
                wrong.append(f"{path}: {l.split('=')[0].strip('(')} should be {v}")
    about, text = notes()
    if about != v:
        wrong.append(f"tools/release/notes.md is about {about}, the game is {v}")
    for lang, t in text.items():
        if t.count("\n") > 6 or len(t) > (420 if lang == "zh" else 900):
            wrong.append(f"tools/release/notes.md, {lang}: too long for the page in the game; 7 lines and {420 if lang == 'zh' else 900} letters at most")
    for l in wrong:
        print(l)
    sys.exit(1 if wrong else 0)


def manifest(folder):
    v, text = notes()
    plain = {lang: re.sub(r"[*`]", "", re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", t)).replace("\n- ", "\n·  ").replace("- ", "·  ", 1) for lang, t in text.items()}
    out = {"app": "com.worldbeyondworlds.game", "version": version(), "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d"), "notes": plain, "packages": {}}
    for system, name in PACKAGES.items():
        path, h = os.path.join(folder, name), hashlib.sha256()
        with open(path, "rb") as f:
            while piece := f.read(1 << 20):
                h.update(piece)
        out["packages"][system] = {"url": f"https://github.com/{REPO}/releases/download/v{v}/{name}", "size": os.path.getsize(path), "sha256": h.hexdigest()}
    with open(os.path.join(folder, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    print(json.dumps(out, ensure_ascii=False, indent=1))


def seal(folder):
    with open(os.path.join(folder, "manifest.json"), encoding="utf-8") as f, open(os.path.join(folder, "manifest.json.sig"), encoding="utf-8") as g:
        out = {"manifest": f.read(), "signature": g.read().strip()}
    with open(os.path.join(folder, "latest.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


def body():
    v, text = notes()
    print(f"## 新内容\n\n{text['zh']}\n\n## What's new\n\n{text['en']}\n" + INSTALL.format(base=f"https://github.com/{REPO}/releases/download/v{v}/"))


if __name__ == "__main__":
    what = sys.argv[1:] or [""]
    todo = {"set": put, "check": check, "version": lambda: print(version()), "body": body, "manifest": manifest, "seal": seal}
    if what[0] not in todo or len(what) != (2 if what[0] in ("set", "manifest", "seal") else 1):
        sys.exit(__doc__)
    todo[what[0]](*what[1:])
