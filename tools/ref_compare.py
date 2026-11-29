"""Crop a region of a reference PNG and build a side-by-side sheet. Evidence only; never ship these crops."""
import argparse
import json
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[1]
REGIONS = json.loads((ROOT / "tools" / "ref_regions.json").read_text(encoding="utf-8"))


def crop(ref: str, region: str, out: pathlib.Path) -> None:
    spec = REGIONS[ref]
    img = Image.open(ROOT / spec["file"]).convert("RGB")
    out.parent.mkdir(parents=True, exist_ok=True)
    img.crop(tuple(spec["regions"][region])).save(out)


def sheet(ours: pathlib.Path, theirs: pathlib.Path, out: pathlib.Path) -> None:
    a, b = Image.open(ours).convert("RGB"), Image.open(theirs).convert("RGB")
    h = 900
    a = a.resize((int(a.width * h / a.height), h))
    b = b.resize((int(b.width * h / b.height), h))
    canvas = Image.new("RGB", (a.width + b.width + 60, h + 60), (24, 24, 26))
    canvas.paste(a, (20, 40))
    canvas.paste(b, (a.width + 40, 40))
    d = ImageDraw.Draw(canvas)
    d.text((20, 12), "NETFUSE (ours)", fill=(245, 245, 246))
    d.text((a.width + 40, 12), "REFERENCE", fill=(245, 245, 246))
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("crop")
    c.add_argument("--ref", required=True)
    c.add_argument("--region", required=True)
    c.add_argument("--out", required=True)
    s = sub.add_parser("sheet")
    s.add_argument("--ours", required=True)
    s.add_argument("--theirs", required=True)
    s.add_argument("--out", required=True)
    a = p.parse_args()
    if a.cmd == "crop":
        crop(a.ref, a.region, pathlib.Path(a.out))
    else:
        sheet(pathlib.Path(a.ours), pathlib.Path(a.theirs), pathlib.Path(a.out))
