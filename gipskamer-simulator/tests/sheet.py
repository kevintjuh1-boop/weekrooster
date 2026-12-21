"""python3 tests/sheet.py uit.png kolommen breedte a.png b.png ... : contactblad voor visuele controle"""
import sys
from PIL import Image
o, c, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); im = [Image.open(f).convert("RGB") for f in sys.argv[4:]]
h = int(w * im[0].height / im[0].width); s = Image.new("RGB", (c * w, h * -(-len(im) // c)))
[s.paste(i.resize((w, h), 3), (k % c * w, k // c * h)) for k, i in enumerate(im)]; s.save(o)
