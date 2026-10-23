from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
S = 2048
def lerp(a, b, t): return tuple(int(a[i] + (b[i]-a[i])*t) for i in range(len(a)))
def vgrad(w, h, top, bot):
    g = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(g)
    for y in range(h): d.line([(0, y), (w, y)], fill=lerp(top, bot, y/(h-1)))
    return g
def rmask(w, h, r):
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w-1, h-1], r, fill=255); return m

icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
# macOS icon grid: 1648px body on 2048 canvas
B, off = 1648, (S-1648)//2
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle([off, off+30, off+B, off+B+30], 370, fill=(0, 0, 0, 150))
icon.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(40)))
body = vgrad(B, B, (52, 58, 74, 255), (14, 16, 22, 255))
icon.paste(body, (off, off), rmask(B, B, 370))

# Platinum CRT bezel (classic all-in-one computer silhouette)
bx, by, bw, bh = off+250, off+190, B-500, 1150
bez = vgrad(bw, bh, (232, 228, 216, 255), (190, 183, 168, 255))
icon.paste(bez, (bx, by), rmask(bw, bh, 90))
d = ImageDraw.Draw(icon)
d.rounded_rectangle([bx, by, bx+bw, by+bh], 90, outline=(120, 114, 102, 255), width=6)
# chin details: badge + floppy slot
font_badge = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", 70)
d.text((bx+90, by+bh-150), "HK", font=font_badge, fill=(120, 114, 102, 255))
d.rounded_rectangle([bx+bw-430, by+bh-120, bx+bw-110, by+bh-95], 12, fill=(110, 104, 94, 255))

# Screen
sx, sy, sw, sh = bx+110, by+110, bw-220, 760
d.rounded_rectangle([sx-14, sy-14, sx+sw+14, sy+sh+14], 70, fill=(150, 143, 130, 255))
screen = vgrad(sw, sh, (12, 30, 16, 255), (4, 12, 6, 255))
# phosphor content drawn on its own layer for glow
txt = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
t = ImageDraw.Draw(txt)
green = (90, 255, 120, 255)
mono = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
big = ImageFont.truetype(mono, 330)
small = ImageFont.truetype(mono, 54)
for i, w in enumerate([520, 380, 640, 300]):
    t.rounded_rectangle([70, 70+i*70, 70+w, 100+i*70], 12, fill=(90, 255, 120, 70 if i % 2 else 110))
t.text((60, 330), ">", font=big, fill=green)
t.rectangle([300, 590, 520, 640], fill=green)                    # block cursor
t.text((sw-300, sh-110), "HK_TERM", font=small, fill=(90, 255, 120, 150))
glow = txt.filter(ImageFilter.GaussianBlur(22))
screen.alpha_composite(glow); screen.alpha_composite(glow); screen.alpha_composite(txt)
# scanlines + vignette
sl = Image.new("RGBA", (sw, sh), (0, 0, 0, 0)); sd = ImageDraw.Draw(sl)
for y in range(0, sh, 9): sd.rectangle([0, y, sw, y+3], fill=(0, 0, 0, 70))
screen.alpha_composite(sl)
vig = Image.new("L", (sw, sh), 0); ImageDraw.Draw(vig).ellipse([-sw*0.25, -sh*0.35, sw*1.25, sh*1.35], fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(120))
dark = Image.new("RGBA", (sw, sh), (0, 0, 0, 200)); dark.putalpha(ImageChops.invert(vig).point(lambda v: v*0.8))
screen.alpha_composite(dark)
# glass highlight
hl = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
ImageDraw.Draw(hl).ellipse([-sw*0.2, -sh*0.9, sw*0.9, sh*0.35], fill=(255, 255, 255, 22))
screen.alpha_composite(hl)
icon.paste(screen, (sx, sy), rmask(sw, sh, 60))

# Modern accent: floating translucent "pinned pane" card, top-right
cw, ch = 520, 330
cx, cy = off+B-cw-120, off+B-ch-150
card_sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(card_sh).rounded_rectangle([cx, cy+24, cx+cw, cy+ch+24], 60, fill=(0, 0, 0, 140))
icon.alpha_composite(card_sh.filter(ImageFilter.GaussianBlur(30)))
card = vgrad(cw, ch, (122, 162, 247, 255), (88, 112, 230, 255))
icon.paste(card, (cx, cy), rmask(cw, ch, 60))
d = ImageDraw.Draw(icon)
for i, c in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
    d.ellipse([cx+40+i*62, cy+38, cx+80+i*62, cy+78], fill=c+(255,))
for i, w in enumerate([cw-110, cw-210, cw-160]):          # plain content lines, no number
    d.rounded_rectangle([cx+44, cy+125+i*62, cx+44+w, cy+153+i*62], 14, fill=(255, 255, 255, 200 if i == 0 else 120))

out = icon.resize((1024, 1024), Image.LANCZOS)
out.save("AppIcon.png")
out.resize((256, 256), Image.LANCZOS).save("/home/claude/icon_preview.png")
print("ok")
