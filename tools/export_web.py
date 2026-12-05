#!/usr/bin/env python3
"""Export KERDL as a ZIP for itch.io or a static website."""

import argparse
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile


PROJECT = Path(__file__).resolve().parent.parent
GODOT_CONFIG = re.compile(r"^const GODOT_CONFIG = (\{.*\});$", re.MULTILINE)


def compress_pack(page):
    pack = page.with_suffix(".pck")
    compressed_pack = pack.with_suffix(".pck.br")
    subprocess.run(
        ["brotli", "-q", "9", "-o", str(compressed_pack), str(pack)],
        check=True,
    )

    html = page.read_text(encoding="utf-8")
    match = GODOT_CONFIG.search(html)
    if match is None:
        raise ValueError("Could not find Godot's loader configuration in the exported HTML.")
    config = json.loads(match[1])
    config["mainPack"] = compressed_pack.name
    # The browser reports download progress as it reads the decoded pack.
    config["fileSizes"][compressed_pack.name] = config["fileSizes"].pop(pack.name)
    html = html[:match.start(1)] + json.dumps(config, separators=(",", ":")) + html[match.end(1):]
    page.write_text(html, encoding="utf-8")
    pack.unlink()


def export_web(output, use_brotli=True):
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix=".kerdl-web-", dir=output.parent) as scratch:
        scratch = Path(scratch)
        build = scratch / "web"
        build.mkdir()
        page = build / "index.html"
        subprocess.run(
            ["godot", "--headless", "--path", str(PROJECT), "--export-release", "Web", str(page)],
            check=True,
        )
        if use_brotli:
            compress_pack(page)

        files = sorted(build.iterdir())
        largest = max(files, key=lambda file: file.stat().st_size)
        largest_size = largest.stat().st_size
        if largest_size > 200_000_000:
            raise ValueError(f"{largest.name} exceeds itch.io's 200 MB extracted file limit.")
        archive = scratch / "web.zip"
        with ZipFile(archive, "w", compression=ZIP_DEFLATED, compresslevel=9) as bundle:
            for file in files:
                mode = ZIP_STORED if file.suffix == ".br" else ZIP_DEFLATED
                bundle.write(file, file.name, compress_type=mode, compresslevel=9)
        archive.replace(output)

    print(f"{output} ({output.stat().st_size / 1_000_000:.1f} MB)")
    print(f"Largest file after ZIP extraction: {largest.name} ({largest_size / 1_000_000:.1f} MB)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="Path of the upload ZIP")
    parser.add_argument("--plain", action="store_true", help="Use a standard .pck for static hosts such as GitHub Pages.")
    args = parser.parse_args()
    if args.output.suffix.lower() != ".zip":
        parser.error("The output path must end in .zip.")
    export_web(args.output.resolve(), use_brotli=not args.plain)
