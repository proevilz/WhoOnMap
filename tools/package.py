"""Build the installable Forever ZIP from the TOC and the addon's icon."""
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

root = Path(__file__).resolve().parents[1]
toc = (root / "WhoOnMap.toc").read_text()
version = re.search(r"^## Version: (\d+\.\d+\.\d+)$", toc, re.M).group(1)
files = ["WhoOnMap.toc", "media/icon.tga"]
for line in toc.splitlines():
    name = line.strip()
    if name and not name.startswith("#"):
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9]*\.lua", name):
            raise ValueError(f"Unexpected TOC entry {name!r}")
        files.append(name)

archive = root / "dist" / f"WhoOnMap-{version}.zip"
archive.parent.mkdir(exist_ok=True)
with ZipFile(archive, "w") as package:
    for name in files:
        entry = ZipInfo(f"WhoOnMap/{name}")
        entry.create_system = 3
        entry.external_attr = 0o100644 << 16
        package.writestr(entry, (root / name).read_bytes(), compress_type=ZIP_DEFLATED)
with ZipFile(archive) as package:
    assert package.testzip() is None
    assert len(set(package.namelist())) == len(files)
print(archive)
