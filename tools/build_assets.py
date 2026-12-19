#!/usr/bin/env python3
"""从 v2.1 P0 资产包生成测试场景所需的派生资源（确定性、可复现）。

产出（assets/generated/）：
- arc04_floor_atlas_640x128.png  由 ARC-04 地板整图向下补齐到 16 的整数倍（640×128），供 地面 TileMapLayer 图集使用
- arc05_rug_atlas_336x96.png     由 ARC-05 地毯向右/下补透明到 16 的整数倍（336×96），供 地毯 TileMapLayer 图集使用
- placeholder_student_32x48_4f.png  32×48 占位角色 4 帧（待机/迈步A/待机/迈步B）横向精灵表
- night_sky_bg_640x360.png       背景层夜空（仅在 2 号建筑层关闭时可见）
"""
from pathlib import Path
import random
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "assets" / "gryffindor_v2_1"
OUT = ROOT / "assets" / "generated"
OUT.mkdir(parents=True, exist_ok=True)

FILL = (23, 32, 56)  # #172038 透明区填充色


def build_arc04_atlas():
    src = Image.open(PACK / "tiles" / "arc04_gryf_wood_floor_640x116.png").convert("RGBA")
    assert src.size == (640, 116), src.size
    dst = Image.new("RGBA", (640, 128), FILL + (255,))
    dst.paste(src, (0, 0))
    # 底部 12px 用原图最后一行延续，保证 16px 网格整除；视口只露出最底 4px
    last_row = src.crop((0, 115, 640, 116))
    for y in range(116, 128):
        dst.paste(last_row, (0, y))
    dst.save(OUT / "arc04_floor_atlas_640x128.png")


def build_arc05_atlas():
    src = Image.open(PACK / "tiles" / "arc05_gryf_rug_329x84.png").convert("RGBA")
    assert src.size == (329, 84), src.size
    dst = Image.new("RGBA", (336, 96), FILL + (0,))
    dst.paste(src, (0, 0))
    dst.save(OUT / "arc05_rug_atlas_336x96.png")


def build_character_sheet():
    W, H, FRAMES = 32, 48, 4
    sheet = Image.new("RGBA", (W * FRAMES, H), FILL + (0,))

    # Apollo-46 色板（取自 manifest palette.colors_used_hex）
    OUTLINE = (23, 32, 56)      # #172038
    ROBE = (30, 29, 57)         # #1e1d39
    ROBE_HI = (37, 58, 94)      # #253a5e
    HAIR = (77, 43, 50)         # #4d2b32
    HAIR_HI = (122, 72, 65)     # #7a4841
    SKIN = (231, 213, 179)      # #e7d5b3
    SKIN_SH = (192, 148, 115)   # #c09473
    RED = (165, 48, 48)         # #a53030
    RED_DK = (117, 36, 56)      # #752438
    GOLD = (222, 158, 65)       # #de9e41
    GOLD_DK = (190, 119, 43)    # #be772b
    PANTS = (52, 28, 39)        # #341c27
    BOOT = (77, 43, 50)         # #4d2b32
    BOOT_HI = (122, 72, 65)     # #7a4841

    def rect(d, x0, y0, x1, y1, c):
        d.rectangle([x0, y0, x1, y1], fill=c)

    def draw_figure(frame: int) -> Image.Image:
        im = Image.new("RGBA", (W, H), FILL + (0,))
        d = ImageDraw.Draw(im)
        bob = 0 if frame in (0, 2) else -1  # 迈步时上身微抬 1px

        # ---- 头部（含轮廓）----
        y0 = 4 + bob
        rect(d, 11, y0, 20, y0 + 11, OUTLINE)          # 头外轮廓 10x12
        rect(d, 12, y0 + 1, 19, y0 + 10, SKIN)         # 脸
        rect(d, 12, y0, 19, y0 + 3, HAIR)              # 头发顶
        rect(d, 13, y0 + 1, 17, y0 + 1, HAIR_HI)       # 发丝高光
        rect(d, 11, y0 + 2, 12, y0 + 7, HAIR)          # 左鬓
        rect(d, 19, y0 + 2, 20, y0 + 7, HAIR)          # 右鬓
        rect(d, 14, y0 + 6, 14, y0 + 6, OUTLINE)       # 左眼
        rect(d, 17, y0 + 6, 17, y0 + 6, OUTLINE)       # 右眼
        rect(d, 12, y0 + 10, 19, y0 + 10, SKIN_SH)     # 下颌阴影
        rect(d, 15, y0 + 9, 16, y0 + 9, SKIN_SH)       # 鼻影

        # ---- 格兰芬多围巾（红金条纹）----
        sy = 15 + bob
        rect(d, 10, sy, 21, sy + 2, OUTLINE)
        rect(d, 11, sy, 20, sy, RED)
        rect(d, 11, sy + 1, 20, sy + 1, GOLD)          # 金色条纹
        rect(d, 11, sy + 2, 20, sy + 2, RED_DK)
        # 围巾垂穗（右侧）
        rect(d, 20, sy + 3, 22, sy + 8, OUTLINE)
        rect(d, 20, sy + 3, 21, sy + 7, RED)
        rect(d, 20, sy + 7, 21, sy + 7, GOLD)

        # ---- 长袍躯干 ----
        ty = 18 + bob
        rect(d, 8, ty, 23, ty + 1, OUTLINE)            # 肩
        rect(d, 9, ty, 22, ty, ROBE_HI)
        rect(d, 9, ty + 1, 22, ty + 16, OUTLINE)       # 躯干外轮廓
        rect(d, 10, ty + 1, 21, ty + 15, ROBE)         # 袍身
        rect(d, 10, ty + 1, 11, ty + 14, ROBE_HI)      # 左侧受光
        rect(d, 16, ty + 1, 16, ty + 15, ROBE_HI)      # 前襟
        rect(d, 15, ty + 3, 16, ty + 4, GOLD)          # 学院徽扣
        rect(d, 10, ty + 12, 21, ty + 12, GOLD_DK)     # 腰带
        rect(d, 15, ty + 12, 16, ty + 13, GOLD)
        # 袖/手（左）
        rect(d, 7, ty + 2, 9, ty + 13, OUTLINE)
        rect(d, 8, ty + 2, 9, ty + 12, ROBE)
        rect(d, 8, ty + 13, 9, ty + 14, SKIN)
        # 袖/手（右，持魔杖）
        rect(d, 22, ty + 2, 24, ty + 13, OUTLINE)
        rect(d, 22, ty + 2, 23, ty + 12, ROBE)
        rect(d, 22, ty + 13, 23, ty + 14, SKIN)
        rect(d, 24, ty + 8, 27, ty + 8, GOLD_DK)       # 魔杖
        rect(d, 27, ty + 7, 27, ty + 8, GOLD)
        # 袍摆（略外扩）
        rect(d, 9, ty + 16, 22, ty + 18, OUTLINE)
        rect(d, 10, ty + 16, 21, ty + 17, ROBE)
        rect(d, 10, ty + 17, 13, ty + 17, ROBE_HI)

        # ---- 腿与靴（脚底固定在 y=47）----
        # frame 1: 左腿迈出、右腿抬起；frame 3: 右腿迈出、左腿抬起
        l_lift = 0 if frame in (0, 2, 1) else 1
        r_lift = 0 if frame in (0, 2, 3) else 1
        l_dx = -1 if frame == 1 else 0
        r_dx = 1 if frame == 3 else 0
        # 左腿
        lx0, lx1 = 12 + l_dx, 15 + l_dx
        rect(d, lx0, 37, lx1, 44 - l_lift, PANTS)
        rect(d, lx0 - 1, 44 - l_lift, lx1, 47 - l_lift, BOOT)
        rect(d, lx0, 44 - l_lift, lx1, 44 - l_lift, BOOT_HI)
        # 右腿
        rx0, rx1 = 17 + r_dx, 20 + r_dx
        rect(d, rx0, 37, rx1, 44 - r_lift, PANTS)
        rect(d, rx0, 44 - r_lift, rx1 + 1, 47 - r_lift, BOOT)
        rect(d, rx0, 44 - r_lift, rx1, 44 - r_lift, BOOT_HI)
        return im

    for i in range(FRAMES):
        sheet.paste(draw_figure(i), (i * W, 0))
    sheet.save(OUT / "placeholder_student_32x48_4f.png")


def build_night_sky():
    W, H = 640, 360
    im = Image.new("RGB", (W, H), (23, 32, 56))
    d = ImageDraw.Draw(im)
    # 4 档夜色带（Apollo 冷色）
    bands = [(0, 120, (30, 29, 57)), (120, 210, (23, 32, 56)), (210, 280, (37, 58, 94)), (280, 360, (30, 29, 57))]
    for y0, y1, c in bands:
        d.rectangle([0, y0, W - 1, y1 - 1], fill=c)
    rng = random.Random(1997)
    stars = [(129, 151, 150), (168, 181, 178), (231, 213, 179), (164, 221, 219)]
    for _ in range(90):
        x = rng.randrange(8, W - 8)
        y = rng.randrange(8, 250)
        c = rng.choice(stars)
        d.point((x, y), fill=c)
        if rng.random() < 0.12:
            d.point((x + 1, y), fill=c)
            d.point((x, y + 1), fill=c)
    # 远处城堡山脊剪影
    ridge = [(0, 300), (60, 286), (120, 296), (170, 270), (178, 270), (178, 252), (190, 252), (190, 270),
             (230, 270), (250, 292), (330, 282), (400, 296), (470, 274), (520, 296), (580, 284), (640, 300)]
    d.polygon(ridge + [(640, 360), (0, 360)], fill=(30, 29, 57))
    im.save(OUT / "night_sky_bg_640x360.png")


if __name__ == "__main__":
    build_arc04_atlas()
    build_arc05_atlas()
    build_character_sheet()
    build_night_sky()
    print("generated:", sorted(p.name for p in OUT.iterdir()))
