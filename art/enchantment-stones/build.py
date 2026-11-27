"""Rebuild the inventory atlas and ground symbols with Pillow and Klei Mod Tools.

Run: python build.py "<Don't Starve Mod Tools>/mod_tools"
The source strip has one square cell per symbol, in the order below.
"""

import argparse
import io
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

from PIL import Image, ImageOps


SYMBOLS = ("hh_effect_stone", "hh_effect_stone_rare", "hh_effect_stone_set")
BUILD = "hh_enchantment_stones"
SOURCE = Path(__file__).resolve().parent
MOD = SOURCE.parents[1]
CELL = 128
SHAPES = ("hook", "crosscut", "shear", "veiled-core", "echo", "keystone", "tide")
TIERS = ("common", "rare", "set")
PALETTE = {"amber": "#FFBB27", "frost": "#64C6FA", "jade": "#69CA89",
           "ember": "#F47358", "violet": "#BD8AEF", "rose": "#EE73AC",
           "pearl": "#CCD4DB", "lime": "#B6DC53"}
CATALOG = "hh_stone_catalog"


def compile_atlas(tools, staging, atlas, atlas_xml, name, destination):
    atlas.save(staging / "atlas.png")
    subprocess.run([tools / "tools/bin/TextureConverter.exe", "--swizzle", "--format", "bc3",
                    "--platform", "opengl", "--premultiply", "--mipmap", "-i", "atlas.png",
                    "-o", name + ".tex"], cwd=staging, check=True)
    destination.mkdir(parents=True, exist_ok=True)
    ET.indent(atlas_xml)
    (destination / (name + ".xml")).write_bytes(ET.tostring(atlas_xml) + b"\n")
    shutil.copyfile(staging / (name + ".tex"), destination / (name + ".tex"))


def recolor(tier, color, shape=None):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
        raise ValueError("Use a six-digit hex color, for example #659FE8.")
    directory = SOURCE / "families" / shape if shape else SOURCE
    sheet = Image.open(directory / "stones.png")
    mask = Image.open(directory / "rune-mask.png")
    if mask.size != sheet.size:
        raise ValueError("rune-mask.png must match the source strip.")
    i = TIERS.index(tier)
    box = (i * sheet.height, 0, (i + 1) * sheet.height, sheet.height)
    stone = sheet.crop(box)
    rune = ImageOps.colorize(ImageOps.grayscale(stone), black="#191619",
                             mid=color, white="#fff8eb", midpoint=177)
    result = Image.composite(rune, stone.convert("RGB"), mask.crop(box))
    result.putalpha(stone.getchannel("A"))
    return result


def build_catalog(tools, staging):
    count = len(SHAPES) * len(TIERS) * len(PALETTE)
    grid = 1
    while grid * grid < count:
        grid *= 2
    atlas = Image.new("RGBA", (grid * CELL, grid * CELL))
    xml = ET.Element("Atlas")
    ET.SubElement(xml, "Texture", filename=CATALOG + ".tex")
    elements = ET.SubElement(xml, "Elements")
    for shape in SHAPES:
        for tier in TIERS:
            for theme, color in PALETTE.items():
                row, col = divmod(len(elements), grid)
                image = recolor(tier, color, shape).resize((CELL, CELL), Image.Resampling.LANCZOS)
                atlas.paste(image, (col * CELL, row * CELL))
                name = f"hh_stone_{shape.replace('-', '_')}_{tier}_{theme}.tex"
                ET.SubElement(elements, "Element", name=name, u1=str(col / grid),
                              u2=str((col + 1) / grid), v1=str(1 - (row + 1) / grid),
                              v2=str(1 - row / grid))
    compile_atlas(tools, staging, atlas, xml, CATALOG, MOD / "images/hh_icon")


def build_mod_icon(tools, staging, icon, name, mod_dir):
    if not re.fullmatch(r"[a-z0-9_]+", name):
        raise ValueError("Use a namespaced file name with lowercase letters, digits and underscores.")
    if not (mod_dir / "modinfo.lua").is_file():
        raise ValueError("--mod-dir must point to a DST mod containing modinfo.lua")
    icon.thumbnail((CELL, CELL), Image.Resampling.LANCZOS)
    atlas = Image.new("RGBA", (CELL, CELL))
    atlas.paste(icon, ((CELL - icon.width) // 2, (CELL - icon.height) // 2))
    xml = ET.Element("Atlas")
    ET.SubElement(xml, "Texture", filename=name + ".tex")
    ET.SubElement(ET.SubElement(xml, "Elements"), "Element", name=name + ".tex",
                  u1="0", u2="1", v1="0", v2="1")
    compile_atlas(tools, staging, atlas, xml, name, mod_dir / "images/inventoryimages")
    print(f'stone_style = {{ atlas = "images/inventoryimages/{name}.xml", image = "{name}" }}')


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

    subprocess.run([tools / "buildtools/windows/Python27/python.exe", "-B",
                    tools / "tools/scripts/buildanimation.py", archive,
                    "--outputdir", staging / "compiled", "--force"], cwd=staging, check=True)
    compile_atlas(tools, staging, atlas, atlas_xml, BUILD, MOD / "images/hh_icon")
    shutil.copyfile(staging / "compiled/anim" / archive.name, MOD / "anim" / archive.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mod_tools", type=Path)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--icon", type=Path, help="A transparent PNG for another mod")
    source.add_argument("--tier", choices=TIERS, help="Recolor a built-in stamp")
    source.add_argument("--catalog", action="store_true", help="Build the bundled visual catalog")
    parser.add_argument("--shape", choices=SHAPES, help="Use this stone family with --tier")
    parser.add_argument("--color", help="Rune color, for example #659FE8")
    parser.add_argument("--name", help="Unique output texture name")
    parser.add_argument("--mod-dir", type=Path, help="Destination DST mod")
    args = parser.parse_args()
    if args.shape and not args.tier:
        parser.error("--shape requires --tier")
    if bool(args.icon or args.tier) != bool(args.mod_dir):
        parser.error("--icon or --tier requires --mod-dir")
    if bool(args.tier) != bool(args.color) or (args.tier and not args.name):
        parser.error("use --tier with --color and --name")
    if args.name and not args.mod_dir:
        parser.error("--name requires --mod-dir")
    with tempfile.TemporaryDirectory() as tmp:
        if args.mod_dir:
            if args.tier:
                icon = recolor(args.tier, args.color, args.shape)
            else:
                with Image.open(args.icon) as source_image:
                    icon = source_image.convert("RGBA")
            build_mod_icon(args.mod_tools.resolve(), Path(tmp), icon, args.name or args.icon.stem, args.mod_dir)
        elif args.catalog:
            build_catalog(args.mod_tools.resolve(), Path(tmp))
        else:
            build(args.mod_tools.resolve(), Path(tmp))
