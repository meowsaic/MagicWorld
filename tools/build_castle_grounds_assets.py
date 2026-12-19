#!/usr/bin/env python3
"""生成「城堡外场地」占位分层美术 PNG 与 asset_manifest.json（确定性、可复现）。

产出目录：assets/castle_grounds/
- l00_far_sky/   夜空星月、远景城堡塔楼（Parallax2D 0.05 / 0.15）
- l01_mid_wall_bridge/ 中景城墙、瞭望塔、拱桥剪影（Parallax2D 0.50）
- l02_ground/    草坪、溪流、石板路、石桥桥面（世界层 1.0）
- l03_props/     树、树篱、低石墙、路灯+光晕、门楼、桥栏（Y-sort 世界层）
- l04_character/ 32×48 占位角色 4 帧行走表
- l05_foreground/ 前景灌木/垂枝剪影（Parallax2D 1.25）
- l06_light_fog/ 薄雾、月光束、萤火（Parallax2D 0.80，可平铺漂移）

正式美术替换方式：替换同名同尺寸 PNG 即可；若尺寸/位置变化，同步修改
asset_manifest.json 的 size / position 字段（运行时由 castle_grounds.gd 按清单加载）。
"""
from pathlib import Path
import json
import math
import random

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BASE = ROOT / "assets" / "castle_grounds"

WORLD_W = 1920
WORLD_H = 360
HORIZON_Y = 244
WALK_LINE_Y = 300

# ---------------------------------------------------------------------------
# 调色板（夜间城堡外场地）
# ---------------------------------------------------------------------------
IRON_DARK = (20, 24, 42)
IRON_MID = (34, 40, 64)
IRON_RIM = (66, 78, 116)
WARM = (255, 206, 118)
WARM_BRIGHT = (255, 240, 190)

SKY_TOWER = (17, 23, 54)
SKY_TOWER_DARK = (10, 14, 36)
SKY_TOWER_RIM = (46, 60, 112)
SKY_ROOF = (9, 12, 32)
SKY_ROOF_RIM = (44, 58, 106)

MID_WALL = (9, 13, 32)
MID_WALL_MID = (13, 18, 42)
MID_WALL_RIM = (38, 52, 100)
MID_ROOF = (6, 9, 24)
MID_ROOF_RIM = (34, 48, 92)


def ensure_dirs():
    for sub in [
        "l00_far_sky",
        "l01_mid_wall_bridge",
        "l02_ground",
        "l03_props",
        "l04_character",
        "l05_foreground",
        "l06_light_fog",
    ]:
        (BASE / sub).mkdir(parents=True, exist_ok=True)


def rgba(c, a=255):
    if len(c) == 4:
        return c
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def interp_stops(t, stops):
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        if t0 <= t <= t1:
            f = (t - t0) / (t1 - t0) if t1 > t0 else 0.0
            return [c0[k] + (c1[k] - c0[k]) * f for k in range(3)]
    return list(stops[-1][1])


def paste_composite(dst, src):
    dst.alpha_composite(src)


def save(img, rel):
    path = BASE / rel
    img.save(path, "PNG")
    return rel


# ===========================================================================
# L00a 夜空：渐变 + 星 + 月 + 薄云
# ===========================================================================
def build_sky():
    W, H = 720, 360
    rng = np.random.default_rng(1607)
    stops = [
        (0.00, (6, 9, 27)),
        (0.24, (10, 16, 44)),
        (0.50, (18, 27, 68)),
        (0.72, (32, 38, 88)),
        (0.88, (52, 52, 104)),
        (1.00, (38, 42, 84)),
    ]
    arr = np.zeros((H, W, 3), dtype=np.float32)
    for y in range(H):
        arr[y, :, :] = interp_stops(y / (H - 1), stops)
    # 像素抖动：量化到 12 级以内，轻微有序抖动
    noise = rng.integers(-2, 3, size=(H, W, 1))
    arr = np.clip(arr + noise, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGB").convert("RGBA")
    d = ImageDraw.Draw(img, "RGBA")

    # 星
    rs = random.Random(11)
    for _ in range(190):
        x = rs.randrange(0, W)
        y = int((rs.random() ** 1.5) * 232) + 2
        if 548 < x < 676 and 12 < y < 142:
            continue
        b = rs.choice([80, 105, 130, 160, 195, 225, 255])
        col = (b, min(255, b + 6), 255 if rs.random() < 0.55 else 234)
        img.putpixel((x, y), rgba(col, rs.choice([130, 170, 210, 255])))
        if b >= 225 and rs.random() < 0.34:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < W and 0 <= y + dy < H:
                    img.putpixel((x + dx, y + dy), rgba((max(0, b - 80), max(0, b - 60), min(255, b + 15)), 105))

    # 高空薄云
    for cx, cy, cw, ch, a in [
        (120, 150, 150, 10, 34), (330, 128, 110, 7, 26), (470, 176, 170, 11, 40),
        (60, 206, 190, 12, 46), (280, 208, 170, 10, 42), (520, 214, 210, 12, 52),
        (690, 196, 120, 9, 36), (400, 190, 120, 7, 30),
    ]:
        for i in range(ch):
            t = i / max(1, ch - 1)
            ww = int(cw * (0.75 + 0.25 * math.sin(t * math.pi)))
            x0 = cx - ww // 2 + int(math.sin(t * 3.0 + cx) * 5)
            yy = cy - ch // 2 + i
            d.rectangle([x0, yy, x0 + ww, yy], fill=(58, 66, 120, int(a * (0.45 + 0.55 * math.sin(t * math.pi)))))

    # 月晕（径向叠加）
    mx, my, mr = 604, 58, 24
    halo = np.zeros((H, W, 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
    halo_a = np.clip((1.0 - dist / 96.0), 0, 1) ** 2.4 * 62
    halo[..., 0] = 176
    halo[..., 1] = 198
    halo[..., 2] = 250
    halo[..., 3] = halo_a.astype(np.uint8)
    paste_composite(img, Image.fromarray(halo, "RGBA"))
    d = ImageDraw.Draw(img, "RGBA")

    # 月球本体
    d.ellipse([mx - mr - 3, my - mr - 3, mx + mr + 3, my + mr + 3], fill=(226, 232, 255, 26))
    d.ellipse([mx - mr, my - mr, mx + mr, my + mr], fill=(244, 236, 204, 255))
    d.ellipse([mx - mr + 3, my - mr + 3, mx + mr - 3, my + mr - 3], fill=(250, 244, 218, 255))
    # 月面阴影与陨石坑
    d.ellipse([mx - 6, my - 10, mx + 14, my + 14], fill=(226, 216, 182, 255))
    d.ellipse([mx - 10, my - 14, mx + 8, my + 6], fill=(248, 240, 210, 255))
    for cx, cy, r in [(-9, -6, 4), (6, 4, 5), (-2, 11, 3), (12, -8, 3), (-13, 6, 2)]:
        d.ellipse([mx + cx - r, my + cy - r, mx + cx + r, my + cy + r], fill=(214, 204, 170, 255))
    # 月缘高光
    for a in range(200, 300, 4):
        rad = math.radians(a)
        px = int(mx + math.cos(rad) * (mr - 1))
        py = int(my + math.sin(rad) * (mr - 1))
        d.point((px, py), fill=(255, 252, 236, 255))
    return save(img, "l00_far_sky/sky_night_stars_moon_720x360.png")


# ===========================================================================
# L00b 远景城堡 + 山丘
# ===========================================================================
def _tower(d, cx, base_y, w, top_y, roof_h, body, rim, roof, roof_rim):
    x0 = cx - w // 2
    x1 = x0 + w
    d.rectangle([x0, top_y, x1 - 1, base_y], fill=rgba(body))
    d.rectangle([x0, top_y, x0 + 1, base_y], fill=rgba(rim))
    d.rectangle([x1 - 3, top_y, x1 - 2, base_y], fill=rgba(tuple(max(0, c - 6) for c in body)))
    if roof_h > 0:
        d.polygon([(x0 - 5, top_y), (cx, top_y - roof_h), (x1 + 4, top_y)], fill=rgba(roof))
        d.line([(x0 - 5, top_y), (cx, top_y - roof_h)], fill=rgba(roof_rim))
        d.line([(cx, top_y - roof_h), (x1 + 4, top_y)], fill=rgba(roof_rim))
        d.rectangle([x0 - 2, top_y, x1 + 1, top_y + 2], fill=rgba(rim))
    else:
        for mx in range(x0, x1, 10):
            d.rectangle([mx, top_y - 5, min(mx + 5, x1 - 1), top_y], fill=rgba(body))
            d.rectangle([mx, top_y - 6, min(mx + 5, x1 - 1), top_y - 5], fill=rgba(rim))
        d.rectangle([x0, top_y - 1, x1 - 1, top_y + 1], fill=rgba(rim))


def _flag(d, x, y, h, color=(190, 126, 62)):
    d.line([(x, y), (x, y - h)], fill=rgba(IRON_RIM))
    d.polygon([(x, y - h), (x + 10, y - h + 3), (x, y - h + 6)], fill=rgba(color))


def _win(d, x, y, w=3, h=5, color=WARM):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=rgba(color))
    d.point((x + w // 2, y - 1), fill=rgba((120, 96, 62)))
    d.point((x + 1, y + h), fill=rgba((214, 162, 88)))


def build_far_castle():
    W, H = 896, 360
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 远山两重
    back_ridge = [(0, 252)]
    rs = random.Random(31)
    x = 0
    while x <= W:
        back_ridge.append((x, 228 + int(8 * math.sin(x * 0.021) + 5 * math.sin(x * 0.053 + 1.3))))
        x += 16
    back_ridge += [(W, 252), (W, H), (0, H)]
    d.polygon(back_ridge, fill=(20, 27, 60, 255))

    front_ridge = [(0, 258)]
    x = 0
    while x <= W:
        y = 240 + int(5 * math.sin(x * 0.017 + 0.6) + 3 * math.sin(x * 0.061))
        front_ridge.append((x, y))
        x += 12
    front_ridge += [(W, 258), (W, H), (0, H)]
    d.polygon(front_ridge, fill=(13, 17, 40, 255))

    BASE_Y = 252
    # 远处松林剪影
    for tx in [120, 146, 170, 198, 226, 806, 834, 860, 882]:
        th = rs.randint(26, 44)
        tw = rs.randint(12, 18)
        d.polygon([(tx - tw // 2, BASE_Y - 2), (tx, BASE_Y - th), (tx + tw // 2, BASE_Y - 2)], fill=(9, 13, 32, 255))
        d.polygon([(tx - tw // 2, BASE_Y - th * 0.62), (tx, BASE_Y - th), (tx + tw // 2, BASE_Y - th * 0.62)], fill=(10, 15, 36, 255))

    # 外城墙
    wall_top = 182
    d.rectangle([250, wall_top, 842, BASE_Y], fill=rgba(SKY_TOWER))
    d.rectangle([250, wall_top, 842, wall_top + 2], fill=rgba(SKY_TOWER_RIM))
    for mx in range(250, 840, 18):
        d.rectangle([mx, wall_top - 7, mx + 9, wall_top], fill=rgba(SKY_TOWER))
        d.rectangle([mx, wall_top - 8, mx + 9, wall_top - 7], fill=rgba(SKY_TOWER_RIM))
    # 城墙砖缝
    for row_y in range(wall_top + 12, BASE_Y, 12):
        for bx in range(252 + (row_y // 12 % 2) * 12, 842, 24):
            d.line([(bx, row_y), (bx + 10, row_y)], fill=(12, 17, 42, 255))
    # 城墙小窗
    for wx in [286, 412, 448, 624, 648, 778, 808]:
        _win(d, wx, 200, 3, 5, WARM if wx % 3 else (80, 96, 148))

    # 主堡（中央高塔 + 大屋顶）
    _tower(d, 495, BASE_Y, 96, 112, 0, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    d.rectangle([447, 106, 543, 112], fill=rgba(SKY_TOWER_RIM))
    d.polygon([(440, 108), (495, 56), (550, 108)], fill=rgba(SKY_ROOF))
    d.line([(440, 108), (495, 56)], fill=rgba(SKY_ROOF_RIM))
    d.line([(495, 56), (550, 108)], fill=rgba(SKY_ROOF_RIM))
    _flag(d, 495, 54, 22, (196, 132, 66))
    # 主堡窗
    for wy in [124, 146, 168, 190, 212]:
        for wx in [462, 480, 498, 516, 534]:
            if (wx + wy) % 5 in (0, 2):
                _win(d, wx, wy, 4, 7, WARM)
            elif (wx + wy) % 3 == 0:
                _win(d, wx, wy, 4, 7, (66, 80, 132))

    # 中央门楼双塔
    _tower(d, 512, BASE_Y, 28, 142, 34, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _tower(d, 578, BASE_Y, 28, 142, 34, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    d.rectangle([526, 164, 564, BASE_Y], fill=rgba(SKY_TOWER))
    d.rectangle([526, 160, 564, 166], fill=rgba(SKY_TOWER_RIM))
    # 门楼拱门（透出夜空）
    d.rectangle([537, 206, 553, BASE_Y], fill=(0, 0, 0, 0))
    d.ellipse([537, 194, 553, 218], fill=(0, 0, 0, 0))
    d.rectangle([537, 206, 553, 246], fill=(0, 0, 0, 0))
    _win(d, 508, 156, 3, 5, WARM)
    _win(d, 573, 156, 3, 5, WARM)

    # 左侧高塔、中塔
    _tower(d, 344, BASE_Y, 46, 88, 46, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _flag(d, 344, 40, 18, (198, 136, 68))
    _win(d, 334, 108, 4, 6, WARM)
    _win(d, 350, 132, 4, 6, WARM)
    _win(d, 338, 168, 3, 5, (70, 84, 136))
    _win(d, 350, 196, 3, 5, WARM)

    _tower(d, 268, BASE_Y, 40, 146, 32, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _win(d, 262, 162, 3, 5, WARM)

    _tower(d, 398, BASE_Y, 24, 152, 26, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _win(d, 394, 166, 3, 5, WARM)

    # 右侧最高塔
    _tower(d, 686, BASE_Y, 52, 78, 50, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _flag(d, 686, 26, 20, (198, 136, 68))
    _win(d, 674, 96, 4, 6, WARM)
    _win(d, 692, 118, 4, 6, WARM)
    _win(d, 678, 146, 3, 5, (70, 84, 136))
    _win(d, 694, 172, 4, 6, WARM)
    _win(d, 676, 200, 3, 5, WARM)

    _tower(d, 752, BASE_Y, 34, 136, 28, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _win(d, 746, 154, 3, 5, WARM)
    _tower(d, 804, BASE_Y, 40, 152, 30, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)
    _win(d, 796, 170, 3, 5, WARM)
    _win(d, 806, 194, 3, 5, (70, 84, 136))

    # 城墙垛口小塔
    for tx, ty in [(318, 168), (430, 166), (612, 162), (650, 170), (722, 168)]:
        _tower(d, tx, BASE_Y, 16, ty, 14, SKY_TOWER, SKY_TOWER_RIM, SKY_ROOF, SKY_ROOF_RIM)

    # 山脚薄雾压底
    for y in range(236, 254):
        a = int(46 * (1 - abs((y - 245) / 9.0)))
        d.line([(0, y), (W, y)], fill=(118, 138, 196, max(0, a)))

    # 顶部给主堡/高塔加一点暖色窗光晕
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow, "RGBA")
    for gx, gy, gr in [(686, 108, 22), (512, 158, 20), (578, 158, 20), (344, 116, 18), (495, 170, 34)]:
        gd.ellipse([gx - gr, gy - gr, gx + gr, gy + gr], fill=(255, 186, 96, 16))
    img = Image.alpha_composite(img, glow)
    return save(img, "l00_far_sky/far_castle_towers_896x360.png")


# ===========================================================================
# L01 中景：城墙 / 塔楼 / 拱桥剪影
# ===========================================================================
def _mid_tower(d, cx, base_y, w, top_y, roof_h, windows=(), banner=None):
    x0 = cx - w // 2
    x1 = x0 + w
    d.rectangle([x0, top_y, x1 - 1, base_y], fill=rgba(MID_WALL_MID))
    d.rectangle([x0, top_y, x0 + 2, base_y], fill=rgba(MID_WALL_RIM))
    d.rectangle([x1 - 4, top_y, x1 - 3, base_y], fill=rgba(MID_WALL))
    # 砖缝
    for yy in range(top_y + 14, base_y, 14):
        for bx in range(x0 + 6, x1 - 4, 16):
            d.line([(bx, yy), (bx + 7, yy)], fill=rgba(MID_WALL))
    # 锥顶
    d.polygon([(x0 - 7, top_y), (cx, top_y - roof_h), (x1 + 6, top_y)], fill=rgba(MID_ROOF))
    d.line([(x0 - 7, top_y), (cx, top_y - roof_h)], fill=rgba(MID_ROOF_RIM))
    d.line([(x0 - 7, top_y + 1), (cx, top_y - roof_h + 1)], fill=rgba((26, 38, 76)))
    d.line([(cx, top_y - roof_h), (x1 + 6, top_y)], fill=rgba((20, 30, 64)))
    d.rectangle([x0 - 4, top_y, x1 + 3, top_y + 3], fill=rgba(MID_WALL_RIM))
    # 窗
    for wx, wy, lit in windows:
        if lit:
            d.rectangle([wx, wy, wx + 3, wy + 7], fill=rgba(WARM))
            d.rectangle([wx + 1, wy + 1, wx + 2, wy + 5], fill=rgba(WARM_BRIGHT))
            d.rectangle([wx - 1, wy - 2, wx + 4, wy - 1], fill=rgba((92, 78, 58)))
        else:
            d.rectangle([wx, wy, wx + 2, wy + 6], fill=rgba((40, 50, 88)))
    if banner:
        bx = banner
        d.rectangle([bx, top_y + 18, bx + 9, top_y + 56], fill=rgba((128, 82, 42)))
        d.rectangle([bx + 1, top_y + 20, bx + 2, top_y + 54], fill=rgba((196, 138, 74)))
        d.rectangle([bx + 6, top_y + 20, bx + 7, top_y + 54], fill=rgba((92, 58, 34)))
        d.polygon([(bx, top_y + 56), (bx + 4, top_y + 62), (bx + 9, top_y + 56)], fill=rgba((128, 82, 42)))


def build_mid_wall_bridge():
    W, H = 1280, 360
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    BASE_Y = 300

    # 主城墙
    wall_top = 190
    d.rectangle([0, wall_top, W - 1, BASE_Y], fill=rgba(MID_WALL))
    for mx in range(0, W, 16):
        d.rectangle([mx, wall_top - 6, mx + 9, wall_top], fill=rgba(MID_WALL))
        d.rectangle([mx, wall_top - 7, mx + 9, wall_top - 6], fill=rgba(MID_WALL_RIM))
    d.rectangle([0, wall_top, W - 1, wall_top + 2], fill=rgba((24, 34, 70)))
    # 砖缝与苔影
    rs = random.Random(77)
    for yy in range(wall_top + 14, BASE_Y, 16):
        for bx in range((yy // 16 % 2) * 12, W, 24):
            d.line([(bx, yy), (bx + 11, yy)], fill=rgba((6, 9, 24)))
    for _ in range(80):
        bx = rs.randrange(0, W)
        by = rs.randrange(wall_top + 12, 256)
        d.rectangle([bx, by, bx + rs.randint(2, 6), by + 1], fill=rgba((16, 24, 40)))
    # 扶壁
    for bx in range(44, W, 132):
        d.rectangle([bx, wall_top + 4, bx + 9, BASE_Y], fill=rgba(MID_WALL_MID))
        d.rectangle([bx, wall_top + 4, bx + 1, BASE_Y], fill=rgba((28, 38, 76)))

    # 墙上的暗窗 + 亮窗
    for wx, wy, lit in [
        (150, 210, True), (228, 224, False), (410, 206, True), (486, 222, True),
        (820, 214, True), (884, 226, False), (958, 208, True), (1110, 216, True),
        (1150, 228, True), (1260, 212, False),
    ]:
        if lit:
            d.rectangle([wx - 1, wy - 2, wx + 4, wy + 8], fill=rgba((34, 28, 30)))
            d.rectangle([wx, wy, wx + 3, wy + 6], fill=rgba((240, 188, 104)))
            d.rectangle([wx + 1, wy + 1, wx + 2, wy + 4], fill=rgba(WARM_BRIGHT))
        else:
            d.rectangle([wx, wy, wx + 2, wy + 6], fill=rgba((30, 38, 72)))

    # 远拱桥（T3 与 T4 之间，镂空拱洞透出远景）
    bx0, bx1 = 1058, 1188
    deck_top = 200
    d.rectangle([bx0, deck_top, bx1 - 1, BASE_Y], fill=rgba(MID_WALL_MID))
    d.rectangle([bx0, deck_top, bx1 - 1, deck_top + 3], fill=rgba((42, 56, 106)))
    for mx in range(bx0 + 2, bx1 - 6, 12):
        d.rectangle([mx, deck_top - 5, mx + 6, deck_top], fill=rgba(MID_WALL_MID))
        d.rectangle([mx, deck_top - 6, mx + 6, deck_top - 5], fill=rgba(MID_WALL_RIM))
    for ax0, ax1 in [(1072, 1110), (1126, 1174)]:
        cx = (ax0 + ax1) // 2
        rad = (ax1 - ax0) // 2
        # 半圆拱洞 + 下方延伸到地面以下，透出远景
        d.pieslice([ax0, 230, ax1, 230 + 2 * rad], 180, 360, fill=(0, 0, 0, 0))
        d.rectangle([ax0, 230 + rad, ax1 - 1, BASE_Y], fill=(0, 0, 0, 0))
        # 拱券描边
        d.arc([ax0, 230, ax1, 230 + 2 * rad], 180, 360, fill=rgba((44, 58, 108)), width=2)

    # 塔楼
    _mid_tower(d, 92, BASE_Y, 56, 150, 42,
               windows=[(82, 172, True), (100, 196, True), (86, 222, False)], banner=87)
    _mid_tower(d, 368, BASE_Y, 58, 132, 48,
               windows=[(356, 152, True), (376, 178, True), (356, 206, True), (378, 230, False)], banner=363)
    _mid_tower(d, 618, BASE_Y, 52, 112, 50,
               windows=[(608, 132, True), (622, 158, True), (608, 188, True)], banner=613)
    _mid_tower(d, 742, BASE_Y, 52, 104, 52,
               windows=[(730, 126, True), (748, 150, True), (734, 182, True)], banner=737)
    _mid_tower(d, 1028, BASE_Y, 58, 122, 50,
               windows=[(1016, 144, True), (1036, 170, True), (1018, 198, True)], banner=1023)
    _mid_tower(d, 1216, BASE_Y, 56, 154, 40,
               windows=[(1206, 176, True), (1224, 204, True)])

    # 中央门楼连接体
    d.rectangle([644, 164, 716, BASE_Y], fill=rgba(MID_WALL_MID))
    for mx in range(644, 716, 14):
        d.rectangle([mx, 157, mx + 8, 164], fill=rgba(MID_WALL_MID))
        d.rectangle([mx, 156, mx + 8, 157], fill=rgba(MID_WALL_RIM))
    d.rectangle([644, 164, 646, BASE_Y], fill=rgba((34, 46, 90)))
    # 门楼大拱门（透明镂空）
    d.rectangle([664, 214, 696, BASE_Y], fill=(0, 0, 0, 0))
    d.ellipse([664, 196, 696, 232], fill=(0, 0, 0, 0))
    d.rectangle([664, 214, 696, BASE_Y], fill=(0, 0, 0, 0))
    d.arc([662, 194, 698, 234], 180, 360, fill=rgba((44, 58, 108)), width=2)
    # 门楼铁闸
    for gx in range(668, 696, 5):
        d.line([(gx, 200), (gx, 232)], fill=rgba((26, 34, 62)))
    d.line([(666, 206), (694, 206)], fill=rgba((26, 34, 62)))
    # 门楼纹章
    d.polygon([(674, 174), (686, 174), (680, 188)], fill=rgba((188, 130, 66)))
    d.rectangle([673, 172, 687, 174], fill=rgba((72, 86, 128)))

    # 塔顶小旗
    for fx, fy in [(92, 108), (368, 84), (618, 62), (742, 52), (1028, 72)]:
        d.line([(fx, fy), (fx, fy - 16)], fill=rgba((54, 68, 112)))
        d.polygon([(fx, fy - 16), (fx + 10, fy - 13), (fx, fy - 9)], fill=rgba((176, 116, 60)))

    # 中景底部薄雾（给前景层留出层次）
    for y in range(224, 256):
        t = (y - 224) / 31.0
        a = int(40 * math.sin(t * math.pi))
        d.line([(0, y), (W, y)], fill=(128, 150, 208, max(0, a)))

    return save(img, "l01_mid_wall_bridge/mid_wall_watchtowers_bridge_1280x360.png")


# ===========================================================================
# L02 地面：草坪 / 溪流 / 石板路 / 石桥桥面
# ===========================================================================
def build_ground_lawn():
    W, H = 1920, 116
    rng = np.random.default_rng(2027)
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    # 每列顶部起伏（草沿）
    xs = np.arange(W)
    top = 4 + (1.6 * np.sin(xs * 0.037) + 1.1 * np.sin(xs * 0.11 + 0.8) + 0.8 * np.sin(xs * 0.019 + 2.0)).astype(np.int32)
    top = np.clip(top, 2, 7)
    ys = np.arange(H)[:, None]
    mask = ys >= top[None, :]
    t = np.clip((ys - top[None, :]) / 58.0, 0, 1)
    # 夜色草地渐变：上亮下暗
    top_col = np.array([27, 49, 41], dtype=np.float32)
    mid_col = np.array([19, 38, 33], dtype=np.float32)
    bot_col = np.array([11, 23, 25], dtype=np.float32)
    rgb = np.zeros((H, W, 3), dtype=np.float32)
    for c in range(3):
        rgb[..., c] = np.where(t < 0.5,
                               top_col[c] + (mid_col[c] - top_col[c]) * (t / 0.5),
                               mid_col[c] + (bot_col[c] - mid_col[c]) * ((t - 0.5) / 0.5))
    noise = rng.integers(-3, 4, size=(H, W, 1))
    rgb = np.clip(rgb + noise, 0, 255).astype(np.uint8)
    arr[..., :3] = rgb
    arr[..., 3] = np.where(mask, 255, 0)
    # 草沿高光
    for x in range(W):
        ty = top[x]
        arr[ty, x, :3] = (43, 71, 56)
        if arr[ty + 1, x, 3]:
            arr[ty + 1, x, :3] = (34, 60, 48)
    img = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(img, "RGBA")

    rs = random.Random(2027)
    # 草丛
    for _ in range(360):
        gx = rs.randrange(2, W - 4)
        gy = rs.randrange(8, H - 4)
        if not arr[gy, gx, 3]:
            continue
        col = rs.choice([(40, 72, 56), (32, 62, 50), (48, 84, 64), (26, 52, 44)])
        h = rs.randint(2, 5)
        for i in range(h):
            if gy - i >= 0:
                img.putpixel((gx, gy - i), rgba(col, 230))
        if rs.random() < 0.6:
            img.putpixel((gx + 1, gy - 1), rgba(col, 200))
            img.putpixel((gx - 1, gy - 2), rgba(tuple(c - 8 for c in col), 200))
    # 小花
    for _ in range(46):
        fx = rs.randrange(8, W - 8)
        fy = rs.randrange(10, H - 10)
        if not arr[fy, fx, 3]:
            continue
        col = rs.choice([(166, 184, 232), (226, 214, 164), (190, 170, 226), (216, 226, 240)])
        img.putpixel((fx, fy - 1), rgba(col, 245))
        img.putpixel((fx + 1, fy - 1), rgba(col, 200))
        img.putpixel((fx, fy), (24, 46, 38, 255))
    # 小石块
    for _ in range(30):
        sx = rs.randrange(8, W - 10)
        sy = rs.randrange(12, H - 8)
        if not arr[sy, sx, 3]:
            continue
        img.putpixel((sx, sy), (86, 94, 112, 255))
        img.putpixel((sx + 1, sy), (70, 78, 96, 255))
        img.putpixel((sx, sy + 1), (40, 48, 62, 255))
        img.putpixel((sx + 1, sy + 1), (34, 40, 54, 255))
    return save(img, "l02_ground/ground_lawn_1920x116.png")


def build_ground_stream():
    W, H = 160, 116
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 不规则河岸的列范围
    bank_l, bank_r = [], []
    for y in range(H):
        cl = 44 + 5 * math.sin(y * 0.11 + 0.4) + 2 * math.sin(y * 0.31)
        cr = 116 + 5 * math.sin(y * 0.09 + 1.7) + 2 * math.sin(y * 0.27 + 0.5)
        bank_l.append(int(cl))
        bank_r.append(int(cr))
    # 河岸石
    for y in range(H):
        for x in range(max(0, bank_l[y] - 9), min(W, bank_l[y] + 1)):
            if x <= bank_l[y]:
                c = (52, 58, 82) if (x + y * 3) % 7 else (72, 80, 108)
                if (x + y) % 9 == 0:
                    c = (32, 58, 48)
                img.putpixel((x, y), rgba(c, 255))
        for x in range(bank_r[y], min(W, bank_r[y] + 10)):
            c = (46, 52, 76) if (x + y * 2) % 6 else (68, 76, 104)
            if (x + y * 2) % 11 == 0:
                c = (30, 54, 46)
            img.putpixel((x, y), rgba(c, 255))
        # 岸边高光
        img.putpixel((max(0, bank_l[y] - 9), y), (86, 94, 124, 255))
        img.putpixel((min(W - 1, bank_r[y] + 9), y), (76, 84, 112, 255))
    # 水体
    rs = random.Random(41)
    for y in range(H):
        l, r = bank_l[y], bank_r[y]
        for x in range(l, r + 1):
            t = (y / H)
            band = math.sin(y * 0.28 + math.sin(x * 0.07) * 0.8)
            base = (17, 50, 72) if band > -0.2 else (12, 38, 58)
            if x <= l + 2:
                base = (10, 28, 46)
            if x >= r - 2:
                base = (10, 28, 46)
            img.putpixel((x, y), rgba(base, 255))
    # 波纹
    for _ in range(120):
        y = rs.randrange(2, H - 2)
        l, r = bank_l[y] + 4, bank_r[y] - 6
        x = rs.randrange(l, max(l + 1, r))
        w = rs.randint(3, 9)
        col = rs.choice([(44, 104, 130), (66, 138, 158), (30, 80, 104)])
        for i in range(w):
            if x + i <= r and (x + i + y) % 23 != 0:
                img.putpixel((x + i, y), rgba(col, 235))
    # 月光碎影
    for _ in range(26):
        y = rs.randrange(4, H - 4)
        x = rs.randrange(66, 96)
        if bank_l[y] + 3 < x < bank_r[y] - 3:
            img.putpixel((x, y), (196, 226, 236, 230))
            if rs.random() < 0.5:
                img.putpixel((x + 1, y), (142, 196, 214, 210))
    # 河心深色
    for y in range(H):
        cx = (bank_l[y] + bank_r[y]) // 2
        for x in range(cx - 3, cx + 4):
            if (x + y * 2) % 9 == 0:
                img.putpixel((x, y), (9, 30, 48, 255))
    return save(img, "l02_ground/ground_stream_160x116.png")


def build_ground_path():
    W, H = 1920, 64
    rs = random.Random(53)
    # 石板图案（不透明）
    stone = Image.new("RGB", (W, H), (26, 28, 44))
    sd = ImageDraw.Draw(stone)
    palette = [(66, 69, 92), (74, 77, 102), (60, 63, 86), (82, 85, 112), (70, 72, 98)]
    y = 0
    row = 0
    while y < H:
        rh = rs.randint(11, 15)
        x = -rs.randint(0, 22)
        while x < W:
            sw = rs.randint(18, 30)
            col = rs.choice(palette)
            x0, x1 = max(0, x), min(W - 1, x + sw - 2)
            y0, y1 = y, min(H - 1, y + rh - 2)
            if x1 > x0 and y1 > y0:
                sd.rectangle([x0, y0, x1, y1], fill=col)
                sd.line([(x0 + 1, y0), (x1 - 1, y0)], fill=(102, 106, 136))
                sd.line([(x0, y0 + 1), (x0, y1 - 1)], fill=(90, 94, 122))
                sd.line([(x0 + 1, y1), (x1, y1)], fill=(40, 42, 62))
                sd.line([(x1, y0 + 1), (x1, y1)], fill=(36, 38, 56))
                # 石面斑驳
                for _ in range(rs.randint(0, 3)):
                    px = rs.randint(x0 + 2, max(x0 + 2, x1 - 2))
                    py = rs.randint(y0 + 2, max(y0 + 2, y1 - 2))
                    sd.point((px, py), fill=rs.choice([(92, 96, 124), (48, 50, 70)]))
            x += sw
        y += rh
        row += 1

    stone_arr = np.asarray(stone, dtype=np.uint8)
    xs = np.arange(W)
    # 路径上下沿起伏
    t = 2.2 * np.sin(xs * 0.031 + 0.4) + 1.4 * np.sin(xs * 0.087 + 1.9) + 0.9 * np.sin(xs * 0.013)
    y_top = (7 + t).astype(np.int32)
    y_bot = (57 + (1.8 * np.sin(xs * 0.027 + 2.2) + 1.2 * np.sin(xs * 0.071)).astype(np.int32))
    ys = np.arange(H)[:, None]
    outer = (ys >= y_top[None, :]) & (ys <= y_bot[None, :])
    inner = (ys >= (y_top + 2)[None, :]) & (ys <= (y_bot - 2)[None, :])
    border = np.array([34, 36, 54], dtype=np.uint8)
    edge_light = np.array([58, 62, 84], dtype=np.uint8)
    out = np.zeros((H, W, 4), dtype=np.uint8)
    out[..., :3] = stone_arr
    out[outer & ~inner, :3] = border
    out[ys == y_top[None, :] + 1] = np.concatenate([edge_light, np.array([255], dtype=np.uint8)])
    out[..., 3] = np.where(outer, 255, 0)
    # 路径边缘碎草/缺口
    rng = np.random.default_rng(53)
    for x in range(W):
        if rng.random() < 0.12:
            yy = y_top[x] - 1
            if 0 <= yy < H:
                out[yy, x] = (32, 58, 48, 255)
        if rng.random() < 0.10:
            yy = y_bot[x] + 1
            if 0 <= yy < H:
                out[yy, x] = (24, 44, 38, 255)
    img = Image.fromarray(out, "RGBA")
    return save(img, "l02_ground/ground_path_1920x64.png")


def build_ground_bridge_deck():
    W, H = 200, 60
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(61)
    # 底部投影
    d.rectangle([2, 54, W - 3, H - 1], fill=(12, 14, 26, 255))
    # 桥面主体
    d.rectangle([0, 0, W - 1, 55], fill=(54, 58, 80, 255))
    # 上沿路缘石
    d.rectangle([0, 0, W - 1, 8], fill=(88, 94, 122, 255))
    d.line([(0, 0), (W - 1, 0)], fill=(124, 130, 160, 255))
    d.line([(0, 8), (W - 1, 8)], fill=(38, 42, 60, 255))
    for x in range(0, W, 24):
        d.line([(x, 1), (x, 7)], fill=(58, 62, 84, 255))
        d.point((x + 1, 1), fill=(150, 156, 184, 255))
    # 下沿路缘石（近景更暗）
    d.rectangle([0, 50, W - 1, 56], fill=(44, 48, 68, 255))
    d.line([(0, 50), (W - 1, 50)], fill=(74, 80, 104, 255))
    for x in range(12, W, 24):
        d.line([(x, 51), (x, 55)], fill=(28, 31, 46, 255))
    # 桥面石板
    palette = [(64, 68, 90), (72, 76, 100), (56, 60, 80), (80, 84, 110)]
    y = 10
    while y < 49:
        rh = rs.randint(9, 12)
        x = -rs.randint(0, 14)
        while x < W:
            sw = rs.randint(18, 28)
            x0, x1 = max(0, x), min(W - 1, x + sw - 2)
            y0, y1 = y, min(49, y + rh - 2)
            if x1 > x0 and y1 > y0:
                col = rs.choice(palette)
                d.rectangle([x0, y0, x1, y1], fill=col)
                d.line([(x0 + 1, y0), (x1 - 1, y0)], fill=(100, 104, 132, 255))
                d.line([(x0, y0 + 1), (x0, y1 - 1)], fill=(88, 92, 120, 255))
                d.line([(x0 + 1, y1), (x1, y1)], fill=(36, 38, 56, 255))
                d.line([(x1, y0 + 1), (x1, y1)], fill=(32, 34, 52, 255))
            x += sw
        y += rh
    # 桥面拱形高光（中部略亮）
    for i in range(26):
        d.point((70 + i * 2, 10 + (i % 3)), fill=(104, 108, 134, 180))
    # 两端苔藓与铆石
    for cx in (4, W - 5):
        d.rectangle([cx - 2, 30, cx + 2, 46], fill=(48, 54, 76, 255))
        d.point((cx, 22), fill=(34, 62, 50, 255))
        d.point((cx + 1, 24), fill=(30, 56, 46, 255))
    # 四角切圆
    for cx, cy in [(0, 0), (W - 1, 0), (0, 55), (W - 1, 55)]:
        img.putpixel((cx, cy), (0, 0, 0, 0))
    return save(img, "l02_ground/ground_bridge_deck_200x60.png")


# ===========================================================================
# L03 道具
# ===========================================================================
def build_lamppost():
    W, H = 20, 72
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 底座
    d.rectangle([3, 62, 16, 65], fill=rgba(IRON_MID))
    d.rectangle([2, 66, 17, 69], fill=rgba(IRON_DARK))
    d.rectangle([1, 70, 18, 71], fill=rgba(IRON_DARK))
    d.line([(3, 62), (16, 62)], fill=rgba(IRON_RIM))
    d.line([(1, 70), (18, 70)], fill=rgba(IRON_RIM))
    d.point((2, 64), fill=(44, 62, 54, 255))
    d.point((3, 65), fill=(38, 54, 48, 255))
    # 灯柱
    d.rectangle([8, 26, 11, 62], fill=rgba(IRON_DARK))
    d.line([(8, 26), (8, 61)], fill=rgba(IRON_RIM))
    d.line([(11, 26), (11, 61)], fill=(12, 15, 28, 255))
    # 柱环/卷饰
    d.rectangle([6, 34, 13, 36], fill=rgba(IRON_MID))
    d.line([(6, 34), (13, 34)], fill=rgba(IRON_RIM))
    d.rectangle([5, 48, 14, 50], fill=rgba(IRON_MID))
    d.line([(5, 48), (14, 48)], fill=rgba(IRON_RIM))
    d.point((6, 30), fill=rgba(IRON_RIM))
    d.point((13, 30), fill=rgba(IRON_MID))
    # 灯罩托盘
    d.rectangle([4, 22, 15, 25], fill=rgba(IRON_MID))
    d.line([(4, 22), (15, 22)], fill=rgba(IRON_RIM))
    # 灯笼
    d.rectangle([4, 7, 15, 21], fill=rgba(IRON_DARK))
    d.rectangle([5, 8, 14, 20], fill=(255, 208, 118, 255))
    d.rectangle([7, 10, 12, 19], fill=(255, 236, 178, 255))
    d.rectangle([9, 12, 10, 18], fill=(255, 248, 220, 255))
    # 窗棂
    d.line([(9, 8), (9, 20)], fill=rgba(IRON_DARK))
    d.line([(10, 8), (10, 20)], fill=rgba(IRON_DARK))
    d.line([(5, 13), (14, 13)], fill=(176, 128, 66, 255))
    # 灯帽
    d.polygon([(3, 7), (16, 7), (13, 3), (6, 3)], fill=rgba(IRON_DARK))
    d.line([(3, 7), (16, 7)], fill=rgba(IRON_RIM))
    d.line([(6, 3), (13, 3)], fill=rgba(IRON_MID))
    d.rectangle([9, 0, 10, 2], fill=rgba(IRON_MID))
    d.point((9, 0), fill=rgba(IRON_RIM))
    # 玻璃反光
    d.point((6, 10), fill=(255, 252, 232, 255))
    d.point((6, 11), fill=(255, 250, 224, 255))
    d.point((13, 17), fill=(214, 160, 84, 255))
    return save(img, "l03_props/prop_lamppost_20x72.png")


def build_lamp_glow():
    W = H = 64
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.sqrt((xx - 31.5) ** 2 + (yy - 31.5) ** 2) / 32.0
    fall = np.clip(1.0 - dist, 0, 1) ** 2.0
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[..., 0] = 255
    arr[..., 1] = 186 + (fall * 34).astype(np.uint8)
    arr[..., 2] = 96 + (fall * 70).astype(np.uint8)
    arr[..., 3] = np.clip(fall * 138, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")
    return save(img, "l03_props/prop_lamp_glow_64x64.png")


def build_tree():
    W, H = 96, 140
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(113)
    # 树干
    d.polygon([(40, 140), (43, 86), (53, 86), (57, 140)], fill=(20, 24, 40, 255))
    d.polygon([(40, 140), (43, 86), (45, 86), (44, 140)], fill=(44, 54, 84, 255))
    d.line([(44, 92), (44, 136)], fill=(28, 34, 56, 255))
    d.point((52, 100), fill=(12, 15, 28, 255))
    d.point((49, 120), fill=(12, 15, 28, 255))
    # 树根
    d.polygon([(40, 140), (36, 140), (42, 132)], fill=(16, 20, 34, 255))
    d.polygon([(57, 140), (61, 140), (55, 132)], fill=(16, 20, 34, 255))
    # 树冠：多团重叠（暗底）
    blobs = [(48, 56, 40), (30, 62, 22), (66, 62, 22), (40, 36, 26), (58, 38, 24),
             (48, 22, 20), (26, 82, 18), (70, 82, 18), (48, 78, 28)]
    for cx, cy, r in blobs:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(12, 24, 34, 255))
    # 顶部小突出破除圆滑
    for _ in range(18):
        a = rs.random() * math.tau
        rr = rs.randint(30, 46)
        cx = int(48 + math.cos(a) * rr)
        cy = int(54 + math.sin(a) * rr * 0.9)
        r = rs.randint(5, 10)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(11, 22, 32, 255))
    # 中层
    for cx, cy, r in [(46, 50, 30), (32, 60, 17), (62, 58, 16), (42, 30, 18), (56, 32, 16), (48, 72, 20)]:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(17, 33, 44, 255))
    # 受光叶簇（左上）
    for _ in range(95):
        cx, cy, r = rs.choice([(40, 44, 20), (42, 28, 15), (30, 58, 15), (52, 24, 13), (36, 70, 16)])
        ox = int(rs.gauss(0, r * 0.45))
        oy = int(rs.gauss(0, r * 0.45))
        px, py = cx + ox, cy + oy
        if 4 <= px < W - 4 and 4 <= py < H - 20:
            col = rs.choice([(28, 50, 62), (34, 60, 70), (24, 44, 56)])
            d.point((px, py), fill=rgba(col, 235))
            if rs.random() < 0.35:
                d.point((px + 1, py), fill=rgba(tuple(c - 6 for c in col), 220))
    # 暗部
    for _ in range(60):
        px = rs.randint(40, 84)
        py = rs.randint(60, 100)
        if img.getpixel((px, py))[3] > 0:
            d.point((px, py), fill=(8, 16, 25, 240))
    # 叶隙透出背景的小孔
    for _ in range(22):
        px = rs.randint(22, 76)
        py = rs.randint(30, 86)
        if img.getpixel((px, py))[3] > 0 and rs.random() < 0.6:
            img.putpixel((px, py), (0, 0, 0, 0))
    return save(img, "l03_props/prop_tree_night_96x140.png")


def build_hedge():
    W, H = 96, 46
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(127)
    # 底部暗影
    d.rectangle([2, 40, W - 3, H - 1], fill=(8, 20, 18, 255))
    # 灌木团
    blobs = [(14, 30, 14), (30, 24, 16), (48, 21, 17), (66, 24, 16), (82, 30, 14),
             (8, 37, 8), (40, 34, 16), (58, 35, 15), (88, 37, 8)]
    for cx, cy, r in blobs:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(13, 32, 27, 255))
    # 顶部亮簇
    for cx, cy, r in [(14, 28, 11), (30, 22, 12), (48, 19, 13), (66, 22, 12), (82, 28, 11)]:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(18, 42, 34, 255))
    # 裁剪到底边以下（ellipse 超出画布自动裁剪）
    # 高光叶点
    for _ in range(110):
        px = rs.randint(3, W - 4)
        py = rs.randint(8, 40)
        if img.getpixel((px, py))[3] == 0:
            continue
        lum = rs.random()
        if lum < 0.45:
            col = (30, 62, 48)
        elif lum < 0.8:
            col = (24, 50, 40)
        else:
            col = (44, 82, 60)
        d.point((px, py), fill=rgba(col, 240))
    # 暗部
    for _ in range(50):
        px = rs.randint(4, W - 5)
        py = rs.randint(28, 44)
        if img.getpixel((px, py))[3] > 0:
            d.point((px, py), fill=(9, 24, 21, 235))
    # 底部修边
    for x in range(W):
        if img.getpixel((x, H - 1))[3] > 0:
            img.putpixel((x, H - 1), (7, 17, 16, 255))
    return save(img, "l03_props/prop_hedge_96x46.png")


def build_low_wall():
    W, H = 128, 34
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(131)
    # 墙身底色
    d.rectangle([1, 8, W - 2, H - 1], fill=(30, 34, 52, 255))
    # 压顶石（高低错落）
    x = 0
    while x < W:
        w = rs.randint(20, 28)
        raise_y = rs.choice([0, 0, 1, 2])
        x1 = min(W - 1, x + w - 2)
        d.rectangle([x, raise_y, x1, 9], fill=rs.choice([(84, 92, 120), (92, 100, 130), (78, 86, 114)]))
        d.line([(x, raise_y), (x1, raise_y)], fill=(126, 134, 166, 255))
        d.line([(x, 9), (x1, 9)], fill=(28, 32, 50, 255))
        d.line([(x1, raise_y + 1), (x1, 8)], fill=(44, 50, 74, 255))
        x += w
    # 墙身石块（两行）
    for row, (y0, y1) in enumerate([(11, 21), (23, 33)]):
        x = -rs.randint(0, 10)
        while x < W:
            w = rs.randint(18, 28)
            x0, x1 = max(1, x), min(W - 2, x + w - 2)
            col = rs.choice([(58, 64, 88), (66, 72, 98), (52, 58, 80), (72, 78, 104)])
            d.rectangle([x0, y0, x1, y1], fill=col)
            d.line([(x0 + 1, y0), (x1 - 1, y0)], fill=(98, 106, 136, 255))
            d.line([(x0, y0 + 1), (x0, y1 - 1)], fill=(84, 92, 120, 255))
            d.line([(x0 + 1, y1), (x1, y1)], fill=(30, 34, 52, 255))
            d.line([(x1, y0 + 1), (x1, y1)], fill=(26, 30, 46, 255))
            x += w
    # 苔藓
    for _ in range(22):
        px = rs.randint(2, W - 4)
        py = rs.randint(10, 32)
        d.point((px, py), fill=rs.choice([(36, 66, 50), (30, 56, 44), (44, 78, 58)]))
        if rs.random() < 0.4:
            d.point((px + 1, py), fill=(30, 56, 44, 255))
    # 两端收角
    for cx, cy in [(0, 8), (W - 1, 8), (0, 9), (W - 1, 9)]:
        img.putpixel((cx, cy), (0, 0, 0, 0))
    return save(img, "l03_props/prop_low_stone_wall_128x34.png")


def build_gatehouse():
    W, H = 208, 168
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(149)
    BODY = (44, 50, 76)
    BODY_LIGHT = (58, 66, 96)
    BODY_DARK = (34, 40, 62)
    MORTAR = (28, 33, 52)
    RIM = (88, 98, 132)
    ROOF = (12, 17, 38)
    ROOF_RIM = (48, 62, 110)

    def stone_block(x0, y0, x1, y1, base=BODY):
        d.rectangle([x0, y0, x1, y1], fill=base)
        # 砖缝
        row_y = y0 + 9
        i = 0
        while row_y < y1:
            d.line([(x0 + 1, row_y), (x1 - 1, row_y)], fill=rgba(MORTAR))
            off = (i % 2) * 11
            for bx in range(x0 + 6 + off, x1 - 3, 22):
                d.line([(bx, row_y - 8), (bx, row_y - 1)], fill=rgba(MORTAR))
            row_y += 9
            i += 1
        # 左缘受光、右缘压暗
        d.rectangle([x0, y0, x0 + 2, y1], fill=(70, 80, 112, 255))
        d.rectangle([x1 - 3, y0, x1, y1], fill=(28, 33, 52, 255))
        # 斑驳
        for _ in range(max(4, (x1 - x0) * (y1 - y0) // 420)):
            px = rs.randint(x0 + 3, max(x0 + 3, x1 - 4))
            py = rs.randint(y0 + 2, max(y0 + 2, y1 - 2))
            d.point((px, py), fill=rs.choice([(52, 60, 88), (38, 44, 68), (64, 72, 102)]))

    # ---- 中央门墙 ----
    stone_block(56, 62, 152, 168, BODY_DARK)
    # 中央垛口
    for mx in range(56, 152, 19):
        d.rectangle([mx, 50, min(mx + 11, 152), 62], fill=BODY)
        d.line([(mx, 50), (min(mx + 11, 152), 50)], fill=rgba(RIM))
        d.line([(mx, 51), (min(mx + 11, 152), 51)], fill=(64, 74, 104, 255))
    d.line([(56, 62), (152, 62)], fill=(62, 72, 102, 255))

    # ---- 左右塔身 ----
    stone_block(0, 46, 58, 168, BODY)
    stone_block(150, 46, 208, 168, BODY)

    # ---- 拱门：先画石框，再镂空 ----
    d.rectangle([72, 96, 136, 168], fill=(74, 84, 118, 255))
    d.ellipse([72, 76, 136, 140], fill=(74, 84, 118, 255))
    d.rectangle([80, 100, 128, 168], fill=(0, 0, 0, 0))
    d.ellipse([80, 86, 128, 134], fill=(0, 0, 0, 0))
    d.rectangle([80, 100, 128, 168], fill=(0, 0, 0, 0))
    # 拱券楔石
    for i, a in enumerate(range(195, 350, 22)):
        rad = math.radians(a)
        px = int(104 + math.cos(rad) * 28)
        py = int(110 + math.sin(rad) * 28)
        d.rectangle([px - 2, py - 2, px + 2, py + 2], fill=(90, 100, 134, 255))
        d.point((px, py - 2), fill=(120, 130, 162, 255))
    # 拱门内沿暗边
    d.arc([79, 85, 129, 135], 180, 360, fill=(20, 24, 40, 255), width=2)
    d.line([(79, 108), (79, 167)], fill=(20, 24, 40, 255), width=2)
    d.line([(129, 108), (129, 167)], fill=(20, 24, 40, 255), width=2)
    # 半升起的铁闸
    for gx in range(86, 126, 6):
        d.line([(gx, 92), (gx, 136)], fill=(24, 28, 48, 255))
        d.point((gx, 136), fill=(64, 72, 100, 255))
    d.line([(82, 104), (126, 104)], fill=(24, 28, 48, 255))
    d.line([(82, 120), (126, 120)], fill=(24, 28, 48, 255))

    # ---- 塔顶锥形石板屋顶 ----
    for cx, apex in [(28, 2), (180, 0)]:
        d.polygon([(cx - 32, 48), (cx, apex), (cx + 32, 48)], fill=rgba(ROOF))
        d.line([(cx - 32, 48), (cx, apex)], fill=rgba(ROOF_RIM))
        d.line([(cx - 31, 49), (cx, apex + 1)], fill=(32, 42, 80, 255))
        d.line([(cx, apex), (cx + 32, 48)], fill=(26, 34, 68, 255))
        # 屋檐
        d.rectangle([cx - 34, 45, cx + 33, 49], fill=(40, 50, 86, 255))
        d.line([(cx - 34, 45), (cx + 33, 45)], fill=rgba(RIM))
        # 屋顶瓦纹
        for ry in range(apex + 10, 44, 8):
            half = int((ry - apex) / 46 * 30)
            for rx in range(cx - half, cx + half, 9):
                d.line([(rx, ry), (rx + 4, ry)], fill=(20, 28, 58, 255))
        # 顶饰
        d.rectangle([cx - 1, apex - 6, cx, apex], fill=rgba(RIM))
        d.point((cx, apex - 7), fill=(196, 136, 68, 255))
        # 屋檐下饰带
        d.rectangle([cx - 30, 50, cx + 30, 52], fill=(30, 38, 68, 255))

    # ---- 窗户 ----
    def arch_window(x, y, w, h, lit=True):
        d.rectangle([x - 2, y - 2, x + w + 1, y + h + 1], fill=(22, 27, 46, 255))
        if lit:
            d.rectangle([x, y, x + w - 1, y + h - 1], fill=(250, 200, 112, 255))
            d.rectangle([x + 1, y + 1, x + w - 2, y + h - 3], fill=WARM_BRIGHT)
            d.line([(x + w // 2, y), (x + w // 2, y + h - 1)], fill=(130, 92, 52, 255))
            d.line([(x, y + h // 2), (x + w - 1, y + h // 2)], fill=(130, 92, 52, 255))
        else:
            d.rectangle([x, y, x + w - 1, y + h - 1], fill=(36, 46, 82, 255))
            d.point((x + 1, y + 1), fill=(64, 78, 118, 255))
        # 窗台
        d.rectangle([x - 3, y + h + 2, x + w + 2, y + h + 3], fill=(82, 92, 126, 255))

    arch_window(22, 70, 12, 20, True)
    arch_window(22, 112, 10, 16, False)
    arch_window(24, 142, 10, 14, True)
    arch_window(166, 66, 12, 20, True)
    arch_window(170, 104, 12, 20, True)
    arch_window(168, 140, 10, 14, False)
    # 中央墙小窗
    arch_window(66, 76, 6, 10, False)
    arch_window(136, 76, 6, 10, False)

    # ---- 纹章与旗帜 ----
    # 门楼纹章
    d.polygon([(104, 64), (116, 64), (116, 78), (110, 86), (104, 78)], fill=(26, 34, 58, 255))
    d.polygon([(106, 66), (114, 66), (114, 77), (110, 83), (106, 77)], fill=(196, 138, 72, 255))
    d.polygon([(110, 68), (112, 74), (110, 80), (108, 74)], fill=(255, 220, 140, 255))
    # 垂旗
    for bx in (60, 140):
        d.rectangle([bx, 74, bx + 9, 116], fill=(138, 88, 46, 255))
        d.rectangle([bx + 1, 76, bx + 2, 114], fill=(202, 146, 80, 255))
        d.rectangle([bx + 6, 76, bx + 7, 114], fill=(96, 60, 36, 255))
        d.polygon([(bx, 116), (bx + 4, 124), (bx + 4, 116)], fill=(138, 88, 46, 255))
        d.polygon([(bx + 9, 116), (bx + 4, 124), (bx + 4, 116)], fill=(112, 70, 40, 255))
        d.line([(bx - 2, 73), (bx + 11, 73)], fill=(92, 100, 128, 255))

    # ---- 基座 ----
    d.rectangle([0, 158, 207, 167], fill=(50, 56, 82, 255))
    d.line([(0, 158), (207, 158)], fill=(84, 92, 124, 255))
    for bx in range(0, 208, 26):
        d.line([(bx, 159), (bx, 167)], fill=(30, 35, 54, 255))
    d.line([(0, 167), (207, 167)], fill=(24, 28, 44, 255))
    # 基座与门洞交接（门洞底部保持通透）
    d.rectangle([80, 160, 128, 167], fill=(0, 0, 0, 0))

    # ---- 藤蔓与苔藓 ----
    for _ in range(70):
        px = rs.choice([rs.randint(1, 14), rs.randint(46, 60), rs.randint(150, 166), rs.randint(194, 206)])
        py = rs.randint(58, 156)
        if img.getpixel((px, py))[3] > 0:
            d.point((px, py), fill=rs.choice([(34, 64, 50), (28, 54, 44), (46, 82, 60)]))
    for px in range(2, 206):
        if rs.random() < 0.25 and img.getpixel((px, 157))[3] > 0:
            d.point((px, 157), fill=(36, 66, 52, 255))
    return save(img, "l03_props/prop_gatehouse_208x168.png")


def build_bridge_railing(rel, W, H, dark=False, flip=False):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(173 + H)
    c_base = (54, 60, 84) if not dark else (44, 50, 72)
    c_light = (96, 104, 136) if not dark else (78, 86, 116)
    c_rim = (132, 140, 172) if not dark else (104, 112, 142)
    c_shadow = (32, 36, 54)
    # 底座横梁
    d.rectangle([0, H - 8, W - 1, H - 1], fill=rgba(c_base))
    d.line([(0, H - 8), (W - 1, H - 8)], fill=rgba(c_light))
    d.line([(0, H - 1), (W - 1, H - 1)], fill=rgba(c_shadow))
    # 望柱与栏杆柱
    post_positions = [0, 42, 88, 100, 146, 188, W - 10]
    post_positions = sorted(set(p for p in post_positions if 0 <= p <= W - 10))
    for px in post_positions:
        d.rectangle([px, 2, px + 9, H - 1], fill=rgba(c_base))
        d.rectangle([px, 2, px + 1, H - 1], fill=rgba(c_light))
        d.rectangle([px + 7, 4, px + 9, H - 1], fill=rgba(c_shadow))
        # 望柱帽
        d.rectangle([px - 2, 0, px + 11, 3], fill=rgba(c_light))
        d.line([(px - 2, 0), (px + 11, 0)], fill=rgba(c_rim))
        d.line([(px - 2, 3), (px + 11, 3)], fill=rgba(c_shadow))
        # 柱身砖缝
        for yy in range(10, H - 12, 9):
            d.line([(px + 2, yy), (px + 7, yy)], fill=rgba(c_shadow))
    # 中段小栏杆柱（拱形镂空）
    span_x = []
    for i in range(len(post_positions) - 1):
        a = post_positions[i] + 10
        b = post_positions[i + 1]
        if b - a >= 10:
            span_x.append((a, b))
    for a, b in span_x:
        for bx in range(a + 2, b - 3, 8):
            w = 4 if b - a > 16 else 3
            top = 8
            bot = H - 8
            d.rectangle([bx, top, bx + w - 1, bot], fill=rgba(c_base))
            d.line([(bx, top), (bx, bot)], fill=rgba(c_light))
            d.line([(bx + w - 1, top), (bx + w - 1, bot)], fill=rgba(c_shadow))
            # 柱间镂空（保持透明）—— 由初始化透明保证，只画柱与上下梁
    # 上扶手
    d.rectangle([0, 4, W - 1, 8], fill=rgba(c_base))
    d.line([(0, 4), (W - 1, 4)], fill=rgba(c_rim))
    d.line([(0, 5), (W - 1, 5)], fill=rgba(c_light))
    d.line([(0, 8), (W - 1, 8)], fill=rgba(c_shadow))
    # 扶手石块接缝
    for bx in range(14, W - 8, 22):
        d.line([(bx, 5), (bx, 8)], fill=rgba(c_shadow))
    # 苔藓
    for _ in range(max(6, W // 14)):
        px = rs.randint(2, W - 3)
        py = rs.choice([rs.randint(4, 9), rs.randint(H - 8, H - 3)])
        d.point((px, py), fill=rs.choice([(40, 70, 54), (32, 60, 48)]))
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return save(img, rel)


# ===========================================================================
# L04 占位角色 32×48 × 4 帧
# ===========================================================================
def _outline_frame(frame, color=(9, 11, 22, 255)):
    arr = np.asarray(frame, dtype=np.uint8).copy()
    a = arr[..., 3] > 0
    dil = np.zeros_like(a)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        dil |= np.roll(np.roll(a, dy, axis=0), dx, axis=1)
    edge = dil & ~a
    arr[edge] = color
    return Image.fromarray(arr, "RGBA")


def _draw_char_frame(idx):
    W, H = 32, 48
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 行走时躯干上下浮动 1px
    bob = 0 if idx in (0, 2) else -1
    by = bob

    # ---- 腿/靴（固定落地点 y=48）----
    trouser = (30, 36, 62, 255)
    trouser_dark = (22, 27, 48, 255)
    boot = (58, 42, 36, 255)
    boot_light = (92, 68, 52, 255)
    boot_dark = (34, 24, 22, 255)

    def leg(x, top, bottom, toe_right=1):
        d.rectangle([x, top, x + 3, bottom], fill=trouser)
        d.line([(x + 3, top), (x + 3, bottom)], fill=trouser_dark)
        d.rectangle([x, bottom - 4, x + 3 + toe_right, bottom], fill=boot)
        d.line([(x, bottom - 4), (x + 3 + toe_right, bottom - 4)], fill=boot_light)
        d.line([(x, bottom), (x + 3 + toe_right, bottom)], fill=boot_dark)
        d.point((x + 3 + toe_right, bottom - 1), fill=boot_dark)

    if idx == 0:  # 待机
        leg(12, 40, 47, 1)
        leg(17, 40, 47, 1)
    elif idx == 1:  # 迈步 A：前脚（右）向前，后脚抬起
        leg(19, 40, 47, 2)
        leg(9, 39, 45, 1)
        d.rectangle([9, 45, 13, 46], fill=boot_dark)  # 后脚影
    elif idx == 2:  # 过渡
        leg(13, 40, 47, 1)
        leg(17, 40, 47, 1)
        d.line([(13, 44), (13, 47)], fill=boot_dark)
    else:  # 迈步 B：前脚（左）向前，后脚在后抬起
        leg(17, 39, 45, 1)
        leg(8, 40, 47, 2)
        d.rectangle([18, 45, 22, 46], fill=boot_dark)

    # ---- 斗篷/躯干 ----
    cloak = (32, 46, 92, 255)
    cloak_dark = (22, 32, 68, 255)
    cloak_light = (58, 82, 144, 255)
    cloak_edge = (14, 18, 38, 255)
    # 下摆（梯形）
    d.polygon([(10, 30 + by), (23, 30 + by), (26, 41 + by), (7, 41 + by)], fill=cloak)
    d.polygon([(18, 31 + by), (23, 31 + by), (26, 41 + by), (20, 41 + by)], fill=cloak_dark)
    d.polygon([(10, 30 + by), (12, 30 + by), (9, 41 + by), (7, 41 + by)], fill=cloak_light)
    d.line([(7, 41 + by), (26, 41 + by)], fill=cloak_edge)
    d.line([(10, 30 + by), (7, 41 + by)], fill=cloak_edge)
    # 上身
    d.rectangle([10, 22 + by, 23, 31 + by], fill=cloak)
    d.rectangle([19, 22 + by, 23, 31 + by], fill=cloak_dark)
    d.line([(10, 22 + by), (10, 31 + by)], fill=cloak_light)
    d.line([(10, 22 + by), (23, 22 + by)], fill=cloak_edge)
    # 前襟开衩
    d.line([(16, 25 + by), (15, 40 + by)], fill=cloak_edge)
    d.point((17, 27 + by), fill=cloak_edge)
    d.point((17, 30 + by), fill=cloak_edge)
    d.point((16, 34 + by), fill=cloak_edge)
    # 下摆褶
    d.line([(11, 34 + by), (10, 40 + by)], fill=cloak_dark)
    d.line([(22, 34 + by), (23, 40 + by)], fill=cloak_edge)

    # ---- 围巾 ----
    scarf = (226, 152, 74, 255)
    scarf_light = (255, 202, 124, 255)
    scarf_dark = (166, 100, 48, 255)
    d.rectangle([11, 19 + by, 23, 23 + by], fill=scarf)
    d.line([(11, 19 + by), (23, 19 + by)], fill=scarf_light)
    d.line([(11, 23 + by), (23, 23 + by)], fill=scarf_dark)
    # 围巾尾（向身后飘）
    d.polygon([(11, 21 + by), (13, 21 + by), (10, 29 + by), (7, 28 + by)], fill=scarf)
    d.polygon([(9, 23 + by), (11, 23 + by), (9, 29 + by), (7, 28 + by)], fill=scarf_dark)
    d.point((7, 28 + by), fill=scarf_dark)

    # ---- 挎包与肩带 ----
    strap = (150, 108, 66, 255)
    satchel = (108, 76, 48, 255)
    satchel_light = (146, 106, 66, 255)
    satchel_dark = (72, 48, 30, 255)
    for i in range(11):
        sx = 13 + i
        sy = 23 + by + i
        if sy <= 34 + by:
            d.point((sx, sy), fill=strap)
    d.rectangle([20, 31 + by, 27, 38 + by], fill=satchel)
    d.line([(20, 31 + by), (27, 31 + by)], fill=satchel_light)
    d.line([(20, 31 + by), (20, 38 + by)], fill=satchel_light)
    d.line([(20, 38 + by), (27, 38 + by)], fill=satchel_dark)
    d.line([(27, 32 + by), (27, 38 + by)], fill=satchel_dark)
    d.point((23, 34 + by), fill=(236, 200, 112, 255))  # 铜扣
    d.point((23, 35 + by), fill=(170, 132, 68, 255))

    # ---- 手臂（随步伐轻摆）----
    arm_x = 20 if idx in (0, 2) else (22 if idx == 1 else 18)
    d.rectangle([arm_x, 24 + by, arm_x + 3, 32 + by], fill=cloak)
    d.line([(arm_x + 3, 24 + by), (arm_x + 3, 32 + by)], fill=cloak_edge)
    d.line([(arm_x, 24 + by), (arm_x, 32 + by)], fill=cloak_light)
    d.rectangle([arm_x, 32 + by, arm_x + 3, 34 + by], fill=(230, 186, 146, 255))
    d.point((arm_x + 3, 33 + by), fill=(176, 132, 100, 255))

    # ---- 兜帽与头部 ----
    hood = (34, 50, 98, 255)
    hood_dark = (22, 34, 72, 255)
    hood_light = (62, 88, 152, 255)
    hood_edge = (12, 16, 34, 255)
    skin = (232, 188, 148, 255)
    skin_shadow = (196, 148, 112, 255)
    hair = (62, 42, 36, 255)

    # 兜帽外轮廓（略尖的后摆）
    d.polygon([(13, 8 + by), (22, 8 + by), (25, 14 + by), (23, 21 + by), (11, 21 + by), (9, 16 + by), (9, 12 + by)], fill=hood)
    # 顶部受光
    d.line([(13, 8 + by), (22, 8 + by)], fill=hood_light)
    d.line([(13, 9 + by), (22, 9 + by)], fill=hood_light)
    d.line([(9, 13 + by), (9, 16 + by)], fill=hood_light)
    d.line([(10, 11 + by), (13, 8 + by)], fill=hood_light)
    # 暗部与边缘
    d.line([(23, 10 + by), (25, 14 + by)], fill=hood_edge)
    d.line([(25, 14 + by), (23, 21 + by)], fill=hood_edge)
    d.line([(23, 21 + by), (11, 21 + by)], fill=hood_edge)
    d.line([(11, 21 + by), (9, 16 + by)], fill=hood_edge)
    d.line([(9, 12 + by), (13, 8 + by)], fill=hood_edge)
    d.polygon([(20, 11 + by), (24, 15 + by), (23, 20 + by), (19, 20 + by)], fill=hood_dark)
    # 脸部
    d.rectangle([15, 12 + by, 22, 18 + by], fill=skin)
    d.line([(22, 12 + by), (22, 18 + by)], fill=skin_shadow)
    d.line([(16, 18 + by), (22, 18 + by)], fill=skin_shadow)
    # 刘海
    d.line([(15, 12 + by), (22, 12 + by)], fill=hair)
    d.point((16, 13 + by), fill=hair)
    d.point((19, 13 + by), fill=hair)
    d.point((22, 13 + by), fill=hair)
    # 眼睛（朝右）
    d.point((19, 15 + by), fill=(22, 24, 40, 255))
    d.point((21, 15 + by), fill=(22, 24, 40, 255))
    # 脸颊暖色 + 嘴
    d.point((20, 17 + by), fill=(210, 150, 122, 255))
    # 兜帽内沿压暗
    d.line([(14, 12 + by), (14, 18 + by)], fill=hood_dark)
    d.line([(15, 19 + by), (22, 19 + by)], fill=hood_dark)
    # 兜帽尖角
    d.polygon([(11, 10 + by), (8, 12 + by), (10, 15 + by), (12, 13 + by)], fill=hood_dark)

    return _outline_frame(img)


def build_character():
    sheet = Image.new("RGBA", (32 * 4, 48), (0, 0, 0, 0))
    for i in range(4):
        sheet.alpha_composite(_draw_char_frame(i), (i * 32, 0))
    return save(sheet, "l04_character/char_apprentice_walk_4f_32x48.png")


# ===========================================================================
# L05 前景剪影（2240×360，透明中部）
# ===========================================================================
def build_foreground():
    W, H = 2240, 360
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rs = random.Random(211)
    SIL = (6, 11, 20, 255)
    SIL_MID = (9, 17, 28, 255)
    RIM = (18, 34, 48, 255)

    # 底部灌木带
    x = -20
    while x < W + 20:
        cw = rs.randint(34, 74)
        ch = rs.randint(16, 34)
        cx = x + cw // 2
        base = H
        col = SIL if rs.random() < 0.7 else SIL_MID
        d.ellipse([cx - cw // 2, base - ch, cx + cw // 2, base + ch // 2], fill=col)
        # 顶部小团
        for _ in range(rs.randint(1, 3)):
            r = rs.randint(7, 14)
            ox = rs.randint(-cw // 3, cw // 3)
            oy = rs.randint(2, 10)
            d.ellipse([cx + ox - r, base - ch - oy + 2, cx + ox + r, base - ch - oy + 2 + r * 2], fill=col)
        # 草叶
        for _ in range(rs.randint(2, 5)):
            gx = cx + rs.randint(-cw // 2, cw // 2)
            gh = rs.randint(8, 22)
            gy = base - ch + 2
            d.polygon([(gx - 1, gy + 4), (gx + rs.randint(-3, 3), gy - gh), (gx + 2, gy + 4)], fill=col)
            if rs.random() < 0.35:
                d.point((gx, gy - gh), fill=RIM)
        # 顶部微光边
        for _ in range(rs.randint(3, 7)):
            px = cx + rs.randint(-cw // 2 + 4, cw // 2 - 4)
            py = base - ch + rs.randint(-2, 5)
            if 0 <= px < W and 0 <= py < H and img.getpixel((px, py))[3] == 0:
                d.point((px, py), fill=RIM)
        x += int(cw * rs.uniform(0.68, 0.95))

    # 顶部垂枝（四组，避开中间可视区）
    def branch_cluster(x0, x1, y_max, seed):
        r2 = random.Random(seed)
        # 主枝
        x = x0
        while x < x1:
            w = r2.randint(28, 64)
            h = r2.randint(14, y_max)
            cx = x + w // 2
            d.ellipse([cx - w // 2, -h // 2, cx + w // 2, h], fill=SIL)
            for _ in range(r2.randint(2, 4)):
                r = r2.randint(6, 12)
                ox = r2.randint(-w // 3, w // 3)
                oy = r2.randint(-4, h // 2)
                d.ellipse([cx + ox - r, oy - r, cx + ox + r, oy + r], fill=SIL)
            for _ in range(r2.randint(2, 6)):
                px = min(W - 1, max(0, cx + r2.randint(-w // 2 + 3, w // 2 - 3)))
                py = r2.randint(2, h)
                if img.getpixel((px, py))[3] == 0:
                    d.point((px, py), fill=RIM)
            # 垂藤
            if r2.random() < 0.6:
                vx = cx + r2.randint(-w // 3, w // 3)
                vh = r2.randint(8, 22)
                d.line([(vx, h - 2), (vx, h + vh)], fill=SIL)
                d.point((vx, h + vh), fill=SIL_MID)
            x += int(w * r2.uniform(0.45, 0.72))

    branch_cluster(-10, 240, 44, 301)
    branch_cluster(560, 820, 36, 302)
    branch_cluster(1300, 1580, 42, 303)
    branch_cluster(2000, 2260, 46, 304)

    return save(img, "l05_foreground/foreground_bushes_branches_2240x360.png")


# ===========================================================================
# L06 光效/雾（1664×360 可平铺 + 月光束 + 萤火）
# ===========================================================================
def build_light_fog():
    W, H = 1664, 360
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    tau = 2.0 * math.pi

    # 周期雾带（x 方向周期函数，保证平铺无缝）
    def band(cy, sigma):
        return np.exp(-((yy - cy) ** 2) / (2.0 * sigma * sigma))

    wave1 = 0.52 + 0.48 * np.sin(tau * 1 * xx / W + 0.6)
    wave2 = 0.50 + 0.50 * np.sin(tau * 2 * xx / W + 2.1)
    wave3 = 0.50 + 0.50 * np.sin(tau * 3 * xx / W + 4.0)
    wave4 = 0.50 + 0.50 * np.sin(tau * 5 * xx / W + 1.2)
    a_low = band(258, 26) * (0.35 + 0.65 * wave2 * (0.6 + 0.4 * wave4))
    a_mid = band(292, 18) * (0.25 + 0.75 * wave3)
    a_high = band(218, 16) * (0.15 + 0.85 * wave1)
    a_under = band(336, 22) * (0.3 + 0.7 * wave2)
    alpha = np.clip(a_low * 40 + a_mid * 46 + a_high * 22 + a_under * 52, 0, 70)

    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[..., 0] = 150
    arr[..., 1] = 176
    arr[..., 2] = 222
    arr[..., 3] = alpha.astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")

    # 月光束（避开平铺接缝：集中在 x 380..820）
    beams = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(beams, "RGBA")
    bd.polygon([(548, 48), (430, 340), (520, 340), (588, 58)], fill=(186, 208, 255, 16))
    bd.polygon([(578, 52), (610, 340), (700, 340), (606, 60)], fill=(186, 208, 255, 13))
    bd.polygon([(596, 60), (720, 340), (780, 340), (606, 72)], fill=(186, 208, 255, 10))
    bd.polygon([(560, 50), (360, 340), (400, 340), (574, 56)], fill=(186, 208, 255, 8))
    img = Image.alpha_composite(img, beams)

    # 萤火与冷色微尘
    rs = random.Random(229)
    warm = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wd = ImageDraw.Draw(warm, "RGBA")
    for _ in range(64):
        fx = rs.randint(40, W - 40)
        fy = rs.randint(168, 332)
        wd.rectangle([fx - 1, fy - 1, fx + 1, fy + 1], fill=(255, 224, 132, 190))
        wd.point((fx, fy), fill=(255, 246, 200, 255))
        if rs.random() < 0.6:
            wd.point((fx - 2, fy), fill=(255, 208, 110, 70))
            wd.point((fx + 2, fy), fill=(255, 208, 110, 70))
            wd.point((fx, fy - 2), fill=(255, 208, 110, 70))
            wd.point((fx, fy + 2), fill=(255, 208, 110, 70))
    for _ in range(26):
        fx = rs.randint(40, W - 40)
        fy = rs.randint(150, 330)
        wd.point((fx, fy), fill=(160, 206, 255, 150))
        if rs.random() < 0.5:
            wd.point((fx + 1, fy), fill=(160, 206, 255, 90))
    img = Image.alpha_composite(img, warm)
    return save(img, "l06_light_fog/fog_mist_beams_fireflies_1664x360.png")


# ===========================================================================
# Manifest
# ===========================================================================
def glow_slot(lamp_id):
    return {
        "node": "Glow",
        "file": "l03_props/prop_lamp_glow_64x64.png",
        "size": [64, 64],
        "position": [0, -57],
        "origin": "center",
        "blend": "add",
    }


def prop_slot(pid, node, file, size, pos, flip_h=False, glow=None):
    s = {
        "id": pid,
        "node": node,
        "file": file,
        "size": size,
        "position": pos,
        "origin": "bottom_center",
        "flip_h": flip_h,
        "y_sort": True,
    }
    if glow is not None:
        s["glow"] = glow
    return s


def build_manifest():
    manifest = {
        "version": 1,
        "scene": "res://scenes/castle_grounds.tscn",
        "title": "城堡外场地（夜间）· 分层占位美术清单",
        "engine": "Godot 4.8-stable",
        "art_swap_rule": "正式美术只需替换 assets/castle_grounds/ 下同名同尺寸 PNG；若尺寸或摆位变化，同步更新本文件对应槽位的 size / position，运行时脚本按本清单加载。",
        "display": {
            "logical": [640, 360],
            "window": [1280, 720],
            "stretch_mode": "canvas_items",
            "stretch_aspect": "keep",
            "scale_mode": "integer",
            "texture_filter": "nearest",
            "snap_2d_transforms_to_pixel": True,
            "snap_2d_vertices_to_pixel": True,
        },
        "world": {
            "size": [WORLD_W, WORLD_H],
            "horizon_y": HORIZON_Y,
            "walk_line_y": WALK_LINE_Y,
            "camera_limits": {"left": 0, "top": 0, "right": WORLD_W, "bottom": WORLD_H},
        },
        "layers": [
            {
                "id": "l00_far_sky",
                "title": "① 远景：夜空星月 + 远景城堡塔楼（双层视差 0.05 / 0.15）",
                "node": "ParallaxLayers/L00_FarSky",
                "kind": "parallax_group",
                "planes": [
                    {
                        "id": "l00a_sky",
                        "node": "L00a_Sky",
                        "scroll_scale": [0.05, 0.05],
                        "z_index": -100,
                        "repeat_size": [0, 0],
                        "repeat_times": 1,
                        "autoscroll": [0, 0],
                        "slots": [
                            {
                                "id": "sky_night",
                                "node": "Slot_sky_night",
                                "file": "l00_far_sky/sky_night_stars_moon_720x360.png",
                                "size": [720, 360],
                                "position": [0, 0],
                                "origin": "top_left",
                            }
                        ],
                    },
                    {
                        "id": "l00b_far_castle",
                        "node": "L00b_FarCastle",
                        "scroll_scale": [0.15, 0.15],
                        "z_index": -95,
                        "repeat_size": [0, 0],
                        "repeat_times": 1,
                        "autoscroll": [0, 0],
                        "slots": [
                            {
                                "id": "far_castle_towers",
                                "node": "Slot_far_castle_towers",
                                "file": "l00_far_sky/far_castle_towers_896x360.png",
                                "size": [896, 360],
                                "position": [0, 0],
                                "origin": "top_left",
                            }
                        ],
                    },
                ],
            },
            {
                "id": "l01_mid_wall_bridge",
                "title": "② 中景：城墙、瞭望塔、拱桥剪影（视差 0.50）",
                "node": "ParallaxLayers/L01_MidWallBridge",
                "kind": "parallax2d",
                "scroll_scale": [0.5, 0.5],
                "z_index": -80,
                "repeat_size": [0, 0],
                "repeat_times": 1,
                "autoscroll": [0, 0],
                "slots": [
                    {
                        "id": "mid_wall_bridge",
                        "node": "Slot_mid_wall_bridge",
                        "file": "l01_mid_wall_bridge/mid_wall_watchtowers_bridge_1280x360.png",
                        "size": [1280, 360],
                        "position": [0, 0],
                        "origin": "top_left",
                    }
                ],
            },
            {
                "id": "l02_ground",
                "title": "③ 可玩地面：草坪、溪流、石板路、石桥桥面（世界层 1.0，按槽位顺序叠放）",
                "node": "Ground",
                "kind": "world_ground",
                "z_index": -10,
                "scroll_scale": [1.0, 1.0],
                "slots": [
                    {
                        "id": "ground_lawn",
                        "node": "Slot_ground_lawn",
                        "file": "l02_ground/ground_lawn_1920x116.png",
                        "size": [1920, 116],
                        "position": [0, HORIZON_Y],
                        "origin": "top_left",
                    },
                    {
                        "id": "ground_stream",
                        "node": "Slot_ground_stream",
                        "file": "l02_ground/ground_stream_160x116.png",
                        "size": [160, 116],
                        "position": [1016, HORIZON_Y],
                        "origin": "top_left",
                    },
                    {
                        "id": "ground_path",
                        "node": "Slot_ground_path",
                        "file": "l02_ground/ground_path_1920x64.png",
                        "size": [1920, 64],
                        "position": [0, 268],
                        "origin": "top_left",
                    },
                    {
                        "id": "ground_bridge_deck",
                        "node": "Slot_ground_bridge_deck",
                        "file": "l02_ground/ground_bridge_deck_200x60.png",
                        "size": [200, 60],
                        "position": [988, 266],
                        "origin": "top_left",
                    },
                ],
            },
            {
                "id": "l03_props",
                "title": "④ 道具层（与角色共用 World_YSort，按脚底 y 排序遮挡）",
                "node": "World_YSort",
                "kind": "ysort_world",
                "z_index": 0,
                "scroll_scale": [1.0, 1.0],
                "slots": [
                    prop_slot("tree_01", "Prop_tree_01", "l03_props/prop_tree_night_96x140.png", [96, 140], [72, 282]),
                    prop_slot("tree_02", "Prop_tree_02", "l03_props/prop_tree_night_96x140.png", [96, 140], [430, 276], flip_h=True),
                    prop_slot("tree_03", "Prop_tree_03", "l03_props/prop_tree_night_96x140.png", [96, 140], [1452, 278]),
                    prop_slot("tree_04", "Prop_tree_04", "l03_props/prop_tree_night_96x140.png", [96, 140], [1892, 286], flip_h=True),
                    prop_slot("gatehouse_01", "Prop_gatehouse_01", "l03_props/prop_gatehouse_208x168.png", [208, 168], [1730, 290]),
                    prop_slot("hedge_01", "Prop_hedge_01", "l03_props/prop_hedge_96x46.png", [96, 46], [300, 274]),
                    prop_slot("hedge_02", "Prop_hedge_02", "l03_props/prop_hedge_96x46.png", [96, 46], [620, 276], flip_h=True),
                    prop_slot("hedge_03", "Prop_hedge_03", "l03_props/prop_hedge_96x46.png", [96, 46], [716, 336], flip_h=True),
                    prop_slot("hedge_04", "Prop_hedge_04", "l03_props/prop_hedge_96x46.png", [96, 46], [1364, 274]),
                    prop_slot("hedge_05", "Prop_hedge_05", "l03_props/prop_hedge_96x46.png", [96, 46], [1470, 338], flip_h=True),
                    prop_slot("hedge_06", "Prop_hedge_06", "l03_props/prop_hedge_96x46.png", [96, 46], [62, 332]),
                    prop_slot("lowwall_01", "Prop_lowwall_01", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [150, 270]),
                    prop_slot("lowwall_02", "Prop_lowwall_02", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [520, 270], flip_h=True),
                    prop_slot("lowwall_03", "Prop_lowwall_03", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [850, 272]),
                    prop_slot("lowwall_04", "Prop_lowwall_04", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [376, 340], flip_h=True),
                    prop_slot("lowwall_05", "Prop_lowwall_05", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [1218, 340]),
                    prop_slot("lowwall_06", "Prop_lowwall_06", "l03_props/prop_low_stone_wall_128x34.png", [128, 34], [1580, 340], flip_h=True),
                    prop_slot("bridge_rail_back", "Prop_bridge_rail_back", "l03_props/prop_bridge_railing_back_200x28.png", [200, 28], [1088, 278]),
                    prop_slot("lamppost_01", "Prop_lamppost_01", "l03_props/prop_lamppost_20x72.png", [20, 72], [196, 322], glow=glow_slot("lamppost_01")),
                    prop_slot("lamppost_02", "Prop_lamppost_02", "l03_props/prop_lamppost_20x72.png", [20, 72], [478, 280], glow=glow_slot("lamppost_02")),
                    prop_slot("lamppost_03", "Prop_lamppost_03", "l03_props/prop_lamppost_20x72.png", [20, 72], [936, 282], glow=glow_slot("lamppost_03")),
                    prop_slot("lamppost_04", "Prop_lamppost_04", "l03_props/prop_lamppost_20x72.png", [20, 72], [1236, 322], glow=glow_slot("lamppost_04")),
                    prop_slot("lamppost_05", "Prop_lamppost_05", "l03_props/prop_lamppost_20x72.png", [20, 72], [1556, 282], glow=glow_slot("lamppost_05")),
                    prop_slot("lamppost_06", "Prop_lamppost_06", "l03_props/prop_lamppost_20x72.png", [20, 72], [1856, 324], glow=glow_slot("lamppost_06")),
                    prop_slot("bridge_rail_front", "Prop_bridge_rail_front", "l03_props/prop_bridge_railing_front_200x42.png", [200, 42], [1088, 328]),
                ],
            },
            {
                "id": "l04_character",
                "title": "⑤ 角色层：32×48 占位学徒（与道具同处 World_YSort；A/D 或 ←/→ 左右移动）",
                "container": "World_YSort",
                "node": "World_YSort/Player",
                "kind": "character_ysort",
                "z_index": 0,
                "scroll_scale": [1.0, 1.0],
                "file": "l04_character/char_apprentice_walk_4f_32x48.png",
                "size": [128, 48],
                "frame_size": [32, 48],
                "frames": 4,
                "start": [150, WALK_LINE_Y],
                "walk_line_y": WALK_LINE_Y,
                "speed": 88.0,
                "min_x": 20.0,
                "max_x": 1900.0,
                "walk_frame_time": 0.12,
            },
            {
                "id": "l05_foreground",
                "title": "⑥ 前景：灌木/垂枝剪影（视差 1.25，快于世界层）",
                "node": "ParallaxLayers/L05_Foreground",
                "kind": "parallax2d",
                "scroll_scale": [1.25, 1.25],
                "z_index": 50,
                "repeat_size": [0, 0],
                "repeat_times": 1,
                "autoscroll": [0, 0],
                "slots": [
                    {
                        "id": "foreground_bushes_branches",
                        "node": "Slot_foreground_bushes",
                        "file": "l05_foreground/foreground_bushes_branches_2240x360.png",
                        "size": [2240, 360],
                        "position": [0, 0],
                        "origin": "top_left",
                    }
                ],
            },
            {
                "id": "l06_light_fog",
                "title": "⑦ 光效/雾：薄雾、月光束、萤火（视差 0.80，水平可平铺并缓慢漂移）",
                "node": "ParallaxLayers/L06_LightFog",
                "kind": "parallax2d",
                "scroll_scale": [0.8, 0.8],
                "z_index": 60,
                "repeat_size": [1664, 0],
                "repeat_times": 2,
                "autoscroll": [6.0, 0.0],
                "slots": [
                    {
                        "id": "fog_mist_beams_fireflies",
                        "node": "Slot_fog_mist",
                        "file": "l06_light_fog/fog_mist_beams_fireflies_1664x360.png",
                        "size": [1664, 360],
                        "position": [0, 0],
                        "origin": "top_left",
                    }
                ],
            },
        ],
    }
    path = BASE / "asset_manifest.json"
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return path


def main():
    ensure_dirs()
    outputs = [
        build_sky(),
        build_far_castle(),
        build_mid_wall_bridge(),
        build_ground_lawn(),
        build_ground_stream(),
        build_ground_path(),
        build_ground_bridge_deck(),
        build_lamppost(),
        build_lamp_glow(),
        build_tree(),
        build_hedge(),
        build_low_wall(),
        build_gatehouse(),
        build_bridge_railing("l03_props/prop_bridge_railing_back_200x28.png", 200, 28, dark=True),
        build_bridge_railing("l03_props/prop_bridge_railing_front_200x42.png", 200, 42, dark=False),
        build_character(),
        build_foreground(),
        build_light_fog(),
    ]
    manifest = build_manifest()
    for rel in outputs:
        p = BASE / rel
        im = Image.open(p)
        print(f"  {rel}  {im.size[0]}x{im.size[1]}  {p.stat().st_size // 1024} KB")
    print(f"MANIFEST {manifest}")
    print(f"ASSETS_BUILT {len(outputs)} PNG")


if __name__ == "__main__":
    main()
