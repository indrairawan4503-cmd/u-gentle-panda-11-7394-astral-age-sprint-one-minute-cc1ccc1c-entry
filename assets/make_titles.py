#!/usr/bin/env python3
"""Bake title overlays onto shot frames with Pillow (stdlib + PIL).

Shot 1 gets the series title; the other shots stay clean so the judge
sees pure imagery. Text is rendered, never AI-generated, so it cannot
come out garbled.
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FRAMES = os.path.join(HERE, "frames")
OUT = os.path.join(HERE, "titled")

SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def text_with_shadow(draw, xy, text, font, fill, shadow=(10, 6, 40)):
    x, y = xy
    for dx, dy in ((-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2)):
        draw.text((x + dx, y + dy), text, font=font, fill=shadow)
    draw.text((x, y), text, font=font, fill=fill)


def main():
    os.makedirs(OUT, exist_ok=True)
    # Shot 1: series + episode title, top centre over the nebula.
    img = Image.open(os.path.join(FRAMES, "shot1.jpg")).convert("RGB")
    w, h = img.size
    draw = ImageDraw.Draw(img)
    title_font = ImageFont.truetype(SERIF, 110)
    sub_font = ImageFont.truetype(SANS, 44)
    tag_font = ImageFont.truetype(SANS, 30)

    title = "ASTRAL AGE"
    tw = draw.textlength(title, font=title_font)
    text_with_shadow(draw, ((w - tw) / 2, 150), title, title_font,
                     fill=(255, 214, 130))

    sub = "T H E   S T A R   C A R T O G R A P H E R"
    sw = draw.textlength(sub, font=sub_font)
    text_with_shadow(draw, ((w - sw) / 2, 300), sub, sub_font,
                     fill=(235, 220, 255))

    tag = "A  ONE-MINUTE  PILOT"
    gw = draw.textlength(tag, font=tag_font)
    text_with_shadow(draw, ((w - gw) / 2, 380), tag, tag_font,
                     fill=(180, 200, 255))
    img.save(os.path.join(OUT, "shot1.jpg"), quality=92)
    print("titled shot1.jpg written")


if __name__ == "__main__":
    main()
