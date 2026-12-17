"""Regenerate the message sample images with Pillow."""

from pathlib import Path

from PIL import Image, ImageColor, ImageDraw


OUTPUT = Path(__file__).resolve().parent
PALETTES = [
    ("#758bc7", "#fce0bd", "#717bc0", "#375a78"),
    ("#627ba9", "#f3b99f", "#966ca4", "#594a74"),
    ("#537d99", "#d0dfb9", "#77a796", "#305c65"),
    ("#5a5292", "#efb9cb", "#8c75b6", "#48366f"),
    ("#698db7", "#e6d2ba", "#cd947e", "#926265"),
    ("#627bb0", "#cfdeeb", "#779ab9", "#39597f"),
]


def gradient(size, top, bottom):
    image = Image.new("RGB", size)
    draw = ImageDraw.Draw(image)
    start, end = ImageColor.getrgb(top), ImageColor.getrgb(bottom)
    width, height = size
    for y in range(height):
        color = tuple(round(a + (b - a) * y / (height - 1)) for a, b in zip(start, end))
        draw.line((0, y, width, y), fill=color)
    return image


for index, (top, bottom, ridge, foreground) in enumerate(PALETTES):
    width, height = (640, 388) if index == 0 else (418, 405)
    image = gradient((width, height), top, bottom)
    draw = ImageDraw.Draw(image)

    def points(vertices):
        return [(round(x * width), round(y * height)) for x, y in vertices]

    sun = 0.16 + 0.11 * index
    draw.ellipse(points([(sun, 0.17), (sun + 0.16, 0.17 + 0.16 * width / height)]), fill="#fff0c8")
    draw.polygon(points([(0, .69), (.23, .43), (.38, .64), (.62, .36), (1, .76), (1, 1), (0, 1)]), fill=ridge)
    draw.polygon(points([(0, .83), (.21, .64), (.49, .83), (.8, .61), (1, .74), (1, 1), (0, 1)]), fill=foreground)
    path = OUTPUT / f"photo-{index}.jpg"
    image.save(path, quality=84, optimize=True)
    assert path.stat().st_size < 15_000

sticker = gradient((360, 360), "#a99eec", "#f4c4dc").convert("RGBA")
mask = Image.new("L", sticker.size)
ImageDraw.Draw(mask).ellipse((12, 12, 347, 347), fill=255)
sticker.putalpha(mask)
draw = ImageDraw.Draw(sticker)
draw.ellipse((50, 50, 309, 309), fill="#ffe287")
for x in (129, 206):
    draw.ellipse((x, 132, x + 24, 160), fill="#543e6a")
draw.arc((125, 147, 235, 245), start=18, end=162, fill="#543e6a", width=8)
for x in (94, 227):
    draw.ellipse((x, 177, x + 38, 196), fill="#f5a491")
path = OUTPUT / "sticker.webp"
sticker.save(path, method=6)
assert path.stat().st_size < 15_000
