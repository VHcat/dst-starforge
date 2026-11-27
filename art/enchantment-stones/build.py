"""Rebuild the inventory atlas and ground symbols with Pillow and Klei Mod Tools.

Run: python build.py "<Don't Starve Mod Tools>/mod_tools"
The source strip has one square cell per symbol, in the order below.
"""

import argparse
import io
from pathlib import Path
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

from PIL import Image


SYMBOLS = ("hh_effect_stone", "hh_effect_stone_rare", "hh_effect_stone_set")
BUILD = "hh_enchantment_stones"
SOURCE = Path(__file__).resolve().parent
MOD = SOURCE.parents[1]
CELL = 128


def build(tools, staging):
    sheet = Image.open(SOURCE / "stones.png")
    assert sheet.mode == "RGBA" and sheet.width == len(SYMBOLS) * sheet.height
    columns = 1 << (len(SYMBOLS) - 1).bit_length()
    atlas = Image.new("RGBA", (columns * CELL, CELL))
    build_xml = ET.Element("Build", name=BUILD)
    atlas_xml = ET.Element("Atlas")
    ET.SubElement(atlas_xml, "Texture", filename=BUILD + ".tex")
    elements = ET.SubElement(atlas_xml, "Elements")
    archive = staging / (BUILD + ".zip")
    with zipfile.ZipFile(archive, "w") as source_zip:
        for i, symbol in enumerate(SYMBOLS):
            side = sheet.height
            cell = sheet.crop((i * side, 0, (i + 1) * side, side))
            atlas.paste(cell.resize((CELL, CELL), Image.Resampling.LANCZOS), (i * CELL, 0))
            ET.SubElement(elements, "Element", name=symbol + ".tex",
                          u1=str(i / columns), u2=str((i + 1) / columns), v1="0", v2="1")

            # Keep the ground contact point from the original hh_items idle animation.
            sprite = cell.crop(cell.getchannel("A").getbbox())
            sprite.thumbnail((250, 241), Image.Resampling.LANCZOS)
            node = ET.SubElement(build_xml, "Symbol", name=symbol)
            ET.SubElement(node, "Frame", image=symbol, framenum="0", duration="1",
                          w=str(sprite.width), h=str(sprite.height), x="23.9",
                          y=str(23.4 - sprite.height / 2))
            png = io.BytesIO()
            sprite.save(png, "PNG")
            source_zip.writestr(symbol + ".png", png.getvalue())
        source_zip.writestr("build.xml", ET.tostring(build_xml))

    atlas.save(staging / "atlas.png")
    subprocess.run([tools / "tools/bin/TextureConverter.exe", "--swizzle", "--format", "bc3",
                    "--platform", "opengl", "--premultiply", "--mipmap", "-i", "atlas.png",
                    "-o", BUILD + ".tex"], cwd=staging, check=True)
    subprocess.run([tools / "buildtools/windows/Python27/python.exe", "-B",
                    tools / "tools/scripts/buildanimation.py", archive,
                    "--outputdir", staging / "compiled", "--force"], cwd=staging, check=True)
    image_dir = MOD / "images/hh_icon"
    ET.indent(atlas_xml)
    (image_dir / (BUILD + ".xml")).write_bytes(ET.tostring(atlas_xml) + b"\n")
    shutil.copyfile(staging / (BUILD + ".tex"), image_dir / (BUILD + ".tex"))
    shutil.copyfile(staging / "compiled/anim" / archive.name, MOD / "anim" / archive.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mod_tools", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        build(args.mod_tools.resolve(), Path(tmp))
