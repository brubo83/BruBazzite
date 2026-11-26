# Sfondo originale "Crepuscolo": montagne nella nebbia, foresta, scia di luce.
import sys, math
import numpy as np
from PIL import Image, ImageFilter

W, H = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (3840, 2160)
rng = np.random.default_rng(42)

def noise1d(n, octaves=7, seed=0, base=6):
    r = np.random.default_rng(seed)
    x = np.linspace(0, 1, n)
    out = np.zeros(n)
    amp, freq = 1.0, base
    for _ in range(octaves):
        pts = r.random(freq + 2)
        xp = np.linspace(0, 1, freq + 2)
        layer = np.interp(x, xp, pts)
        # smooth
        out += amp * layer
        amp *= 0.5; freq *= 2
    return (out - out.min()) / (out.max() - out.min())

def noise2d(h, w, octaves=6, seed=0, base=4):
    r = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp = 1.0
    for o in range(octaves):
        gh, gw = base * 2**o + 1, int(base * 2**o * w / h) + 1
        g = r.random((gh, gw)).astype(np.float32)
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += amp * np.asarray(img, np.float32) / 255
        amp *= 0.5
    return (out - out.min()) / (out.max() - out.min())

yy = np.linspace(0, 1, H)[:, None]
xx = np.linspace(0, 1, W)[None, :]

# cielo: blu notte in alto -> lavanda all'orizzonte
top = np.array([14, 18, 52], np.float32)
mid = np.array([70, 62, 130], np.float32)
hor = np.array([176, 150, 200], np.float32)
t = np.clip(yy / 0.55, 0, 1)
sky = np.where(t[..., None] < 0.6,
               top + (mid - top) * (t[..., None] / 0.6),
               mid + (hor - mid) * ((t[..., None] - 0.6) / 0.4))
sky = np.broadcast_to(sky, (H, W, 3)).copy()
# alone luminoso al centro dell'orizzonte
glow = np.exp(-(((xx - 0.5) / 0.35) ** 2 + ((yy - 0.52) / 0.12) ** 2))
sky += glow[..., None] * np.array([40, 30, 45], np.float32)
# nuvole morbide
cl = noise2d(H // 4, W // 4, seed=3, base=3)
cl = np.asarray(Image.fromarray((cl * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255
cmask = np.clip((cl - 0.55) * 2.5, 0, 1) * np.clip(1 - np.abs(yy - 0.3) / 0.25, 0, 1)
sky = sky * (1 - 0.35 * cmask[..., None]) + cmask[..., None] * 0.35 * np.array([120, 110, 170], np.float32)
# stelle discrete in alto
stars = rng.random((H, W)) > 0.9997
sb = rng.random((H, W)) * stars * np.clip(1 - yy / 0.4, 0, 1)
sb = np.asarray(Image.fromarray(np.clip(sb*255,0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.3)), np.float32)/255*4
img = sky + (np.clip(sb,0,1)[..., None] * 230)

def blend(img, mask, color):
    return img * (1 - mask[..., None]) + mask[..., None] * np.array(color, np.float32)

def ridge(seed, base_y, amp, octaves=8, base=5, sharp=1.0):
    n = noise1d(W, octaves, seed, base)
    n = n ** sharp
    return (base_y - amp * n) * H

def fog_band(y_center, height, strength, seed):
    f = noise2d(H // 4, W // 4, seed=seed, base=4)
    f = np.asarray(Image.fromarray((f * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255
    band = np.exp(-((yy - y_center) / height) ** 2)
    return np.clip(band * (0.5 + 0.8 * f) * strength, 0, 1)

rows = np.arange(H)[:, None]
layers = [
    # (seed, base_y, amp, colore, nebbia_y)
    (11, 0.60, 0.20, (98, 86, 142), 0.60),
    (12, 0.66, 0.17, (72, 64, 118), 0.66),
    (13, 0.73, 0.15, (50, 46, 92), 0.73),
    (14, 0.80, 0.12, (34, 32, 70), 0.80),
]
for i, (s, by, a, col, fy) in enumerate(layers):
    r = ridge(s, by, a, sharp=1.6)
    m = (rows >= r[None, :]).astype(np.float32)
    m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
    # leggero gradiente verticale nella montagna
    img = blend(img, m, col)
    img = blend(img, fog_band(fy + 0.01, 0.045, 0.75, 100 + i), (170, 150, 205))

# scia di luce magica che scende nella valle
river = np.zeros((H, W), np.float32)
ys = np.linspace(0.60, 0.92, 900)
xs = 0.47 + 0.05 * np.sin(ys * 22) + 0.015 * np.sin(ys * 61)
for y0, x0 in zip(ys, xs):
    cx, cy = int(x0 * W), int(y0 * H)
    rad = int(3 + 70 * (y0 - 0.6))
    y1, y2 = max(0, cy - rad), min(H, cy + rad)
    x1, x2 = max(0, cx - rad * 3), min(W, cx + rad * 3)
    if y1 < y2 and x1 < x2:
        river[y1:y2, x1:x2] = np.maximum(river[y1:y2, x1:x2], 1.0)
river = np.asarray(Image.fromarray((river * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18)), np.float32) / 255
sparks = (rng.random((H, W)) > 0.996).astype(np.float32) * (river > 0.15)
sparks = np.asarray(Image.fromarray((sparks * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.2)), np.float32) / 255 * 3
img = img + river[..., None] * np.array([40, 110, 210], np.float32) * 1.3 + np.clip(sparks, 0, 1)[..., None] * np.array([150, 210, 255], np.float32)

# foresta di abeti in primo piano (due file)
def forest(base_y, hmin, hmax, density, color, seed):
    r = np.random.default_rng(seed)
    m = Image.new("L", (W, H), 0)
    from PIL import ImageDraw
    d = ImageDraw.Draw(m)
    hill = noise1d(W, 5, seed, 3) * 0.05 * H
    x = -50
    while x < W + 50:
        h = r.uniform(hmin, hmax) * H
        gy = base_y * H - hill[min(max(int(x), 0), W - 1)]
        w = h * r.uniform(0.18, 0.26)
        tiers = int(r.integers(9, 14))
        for k in range(tiers):
            ty = gy - h * 0.08 - (h * 0.92) * (k / tiers)
            tw = w * (1 - k / tiers) ** 1.1 * r.uniform(0.85, 1.15)
            lean = r.uniform(-0.08, 0.08) * tw
            d.polygon([(x - tw + lean, ty), (x - tw * 0.3, ty - h / tiers * 0.6),
                       (x + tw * 0.3, ty - h / tiers * 0.6), (x + tw + lean, ty),
                       (x, ty - h / tiers * 2.2)], fill=255)
        d.rectangle([x - w * 0.05, gy - h * 0.1, x + w * 0.05, H], fill=255)
        x += r.uniform(0.3, 1.0) * density
    d.rectangle([0, min(int((base_y - 0.06) * H), H - 1), W, H], fill=255)
    a = np.asarray(m.filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255
    return a

img = blend(img, fog_band(0.86, 0.05, 0.6, 201), (150, 132, 190))
img = blend(img, forest(0.90, 0.06, 0.13, 45, None, 7), (24, 24, 52))
img = blend(img, fog_band(0.92, 0.04, 0.35, 202), (120, 108, 170))
img = blend(img, forest(1.0, 0.11, 0.22, 70, None, 8), (12, 13, 30))

# vignettatura morbida
vig = 1 - 0.35 * (((xx - 0.5) / 0.7) ** 2 + ((yy - 0.5) / 0.8) ** 2)
img = np.clip(img * vig[..., None], 0, 255)
# grana leggerissima contro il banding
img = np.clip(img + rng.normal(0, 1.2, img.shape), 0, 255).astype(np.uint8)
out = Image.fromarray(img, "RGB")
out.save(sys.argv[1], quality=92, optimize=True, progressive=True)
out.resize((W // 4, H // 4), Image.LANCZOS).save(sys.argv[2])
