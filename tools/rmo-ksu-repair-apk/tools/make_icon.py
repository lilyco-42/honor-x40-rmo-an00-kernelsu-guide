from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

out = Path(__file__).resolve().parent.parent / "res" / "mipmap-xxxhdpi" / "ic_launcher.png"
out.parent.mkdir(parents=True, exist_ok=True)
img = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)
draw.rounded_rectangle((5, 5, 186, 186), radius=42, fill=(16, 117, 72, 255))
draw.rounded_rectangle((15, 15, 176, 176), radius=33, outline=(154, 220, 179, 255), width=3)
font = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 110)
text = "K"
box = draw.textbbox((0, 0), text, font=font, stroke_width=0)
w, h = box[2] - box[0], box[3] - box[1]
draw.text(((192 - w) / 2 - box[0], (192 - h) / 2 - box[1] - 4), text, font=font, fill="white")
# Small green check badge in the lower-right.
draw.ellipse((121, 121, 180, 180), fill=(245, 251, 247, 255), outline=(16, 117, 72, 255), width=4)
draw.line([(133, 151), (145, 163), (168, 138)], fill=(16, 117, 72, 255), width=10, joint="curve")
img.save(out, "PNG")
print(out, out.stat().st_size)
