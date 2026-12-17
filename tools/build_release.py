import pathlib
import re
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLUGIN = ROOT / "whereami.koplugin"
SECRET_PATTERNS = [r"AIza[0-9A-Za-z_\-]{20,}", r"sk-[A-Za-z0-9]{20,}", r"gsk_[A-Za-z0-9]{20,}"]


def read_version():
    """Returns the version written in _meta.lua."""
    text = (PLUGIN / "_meta.lua").read_text(encoding="utf-8")
    match = re.search(r'local VERSION = "([^"]+)"', text)
    if not match:
        sys.exit("VERSION not found in _meta.lua")
    return match.group(1)


def plugin_files():
    """Returns the files that go in the release: only the Lua files of the plugin."""
    return sorted(p for p in PLUGIN.rglob("*.lua") if p.is_file())


def check_secrets(files):
    """Stops the build if a file looks like it contains an API key."""
    for path in files:
        text = path.read_text(encoding="utf-8")
        for pattern in SECRET_PATTERNS:
            if re.search(pattern, text):
                sys.exit(f"Possible API key in {path.relative_to(ROOT)}: build stopped")


def build():
    """Builds dist/whereami-v<version>.zip with the plugin folder at the top level."""
    version = read_version()
    files = plugin_files()
    check_secrets(files)
    out = ROOT / "dist" / f"whereami-v{version}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            archive.write(path, path.relative_to(ROOT))
    return out


if __name__ == "__main__":
    print(build())
