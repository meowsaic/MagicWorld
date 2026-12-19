# Gryffindor Common Room — P0 Environment Asset Pack (v2.1 · 烛影石堡 + 材质纹理 pass)

640×360 side-view style test scene · 25 P0 assets · Apollo 46 palette · binary alpha · no anti-aliasing.
**v2.0 风格 pass** + **v2.1 材质纹理 pass**：在不改变结构、尺寸、命名、锚点、分层映射与共享交付路径的前提下，对全部 P0 资产原地更新。基线备份：`tower_lounge_art/gryffindor_assets_v1_baseline.zip`（v1.0）、`tower_lounge_art/gryffindor_assets_v1_v2_baseline.zip`（v2.0）。

## 目录

```
gryffindor_assets_v1/
├─ manifest.json                      # v2.1：25 P0 资产 + tileset + 风格/纹理规范 + 覆盖率与校验
├─ preview_640x360.png                # 夜间版 P0 排布预览（已含纹理 pass）
├─ day_night_comparison_640x360.png   # 同房间白天/夜晚对照图（640×360，x=280 分屏，已含纹理 pass）
├─ texture_zoom_wall_floor_3x.png     # 3× 局部放大图（石墙 ARC-01 + 木墙裙 ARC-03 + 地板 ARC-04）
├─ tiles/                             # 16×16 tileset + 16 个独立 tile + ARC-01/03/04/05/06
├─ windows/                           # WIN-01/02 圆窗、WIN-03 三联拱窗、WIN-04 唯一月亮
├─ props/                             # 壁炉部件、书架、沙发、黑猫、扶手椅、茶几、三面狮旗
├─ light/                             # FX-01/02 冷青蓝硬边光柱（含少量浮尘）、FX-03 暖光分区参考
└─ foreground/                        # PLANT-01（=FG-01）右前景大叶盆栽
```

## v2.1 材质纹理 pass

- **只补结构化颗粒，不改结构**：25 项 P0 的尺寸、命名、锚点、`placement_canvas`、图层映射与轮廓 Alpha 全部保持不变；未使用逐像素随机噪点、Bayer 抖动或满屏杂色。
- **石质（ARC-01 墙面/天花板/石柱）**：1px 大块错缝石接缝（28px 粗石）+ 1px 折线裂纹（5–10px，含短分支）+ 2×1 浅/深崩边 + 3–4px 浅/深石斑（4×1/3×1/2×2 平涂），保持 4 级明度带；石柱为 3 道断续哥特竖槽 + 水平石缝 + 崩边/石斑。
- **木面（ARC-03 / ARC-04 / FUR-02 / FUR-04/05 / FUR-13 / 木梁）**：1px 长木纹（6–20px 顺纹）+ 少量 2×2 节疤；木板接缝保持冷蓝灰 1px。
- **织物（ARC-05 / FUR-07 / FUR-10 / PROP-01~03）**：2px 织纹——2×1 水平错位短针脚（每 3 行一组，行间错 3px），仅落在酒红/金绒布面像素，不碰金边/纹章。
- **金属**：只用稀疏 1px 高光（金饰/铜边上缘 + 极稀疏内部亮点，be772b→de9e41→e8c170→e7d5b3），共 689 px。
- **覆盖控制（10–15%）**：墙面 10.9%、天花板 11.2%、木梁 10.3%、石柱 10.1%、墙裙木面 12.7%、地板（新增 3.9% + 既有冷缝 = 总 14.3%）、壁炉台 10.8%、茶几 11.0%、书架框 14.9% / 14.6%、地毯织物 11.1%、沙发 10.4%、扶手椅 12.2%、三面狮旗 11.9% / 11.7% / 12.6%。焦点区（壁炉/窗下/桌面）略密，背景留白。
- **3× 放大核对图**：`texture_zoom_wall_floor_3x.png`（800×738，3× 最近邻）：上部为 ARC-01 石墙（x330–589, y130–211），中段为 ARC-03 木墙裙（y212–243），下部为 ARC-04 木地板（y244–359），可直接核对石缝/裂纹/崩边/石斑与木纹/节疤。

## 烛影石堡 · 风格规则（v2.0 保留）

1. **大形体优先**：ARC-01 石墙为 4 级冷/暖大块面；ARC-04 地板为长板大面；ARC-05 地毯为宽金边 + 单一大奖章；家具保留清晰剪影，细节集中在壁炉、窗、桌面。
2. **光就是叙事**：夜版主光为月光（`FX-01/02` 冷青蓝 3 级硬边光带 + 每束 4 颗 1px 浮尘）；暖光源为壁炉（暖金炉火 + 暖色石面）。阴影统一冷灰蓝 `#172038/#1e1d39/#202e37/#253a5e`，无纯黑描边，无满屏抖动/随机像素噪点。
3. **材质语法统一**：石 `#202e37→#394a50→#577277→#819796`，木 `#341c27→#4d2b32→#7a4841→#ad7757`，织物 `#341c27/#602c2c/#752438/#a53030`，金属黄铜 `#be772b/#de9e41/#e8c170` 与冷铁 `#1e1d39/#202e37/#394a50`，植物 `#19332d→#468232→#75a743`。环境资产无描边；角色/可交互物预留 1px 深色轮廓。
4. **克制的动**：环境循环 3–4 帧、角色 8–12fps、前景拱门/帷幔画框均为规范预留（本 P0 包保持 25 项不变）。
5. **魔法色语言**：照明暖金 `#be772b/#de9e41/#e8c170`；悬浮青蓝 `#3c5e8b/#4f8fba/#73bed3/#a4dddb`；开锁紫红 `#7a367b/#a23e8c/#c65197` 仅作预留色位。

## 对照与校验

- **画布/坐标**：所有 `placement_canvas`、`anchor_canvas`、`foot_baseline_y` 均为 640×360 场景坐标；独立 PNG 为透明背景裁切；25 项资产名/尺寸/锚点与 v1.0/v2.0 完全一致。
- **重排预览**：按 `manifest.json → layout_order` 叠放 25 项资产可逐像素还原 `preview_640x360.png`（`WIN-04` 已烘焙于 `WIN-03`）。
- **白天/夜晚对照图**：由 v2.1 纹理版重建；`x=280` 分屏，左半 DAY（日间调色、太阳主光、暖白日光柱、熄火壁炉），右半 NIGHT（月光、冷青蓝光柱、暖金炉火）。
- **16×16 tileset**：`tiles/gryf_tileset_16x16.png`（64×64，4×4 格）+ `gryf_tileset_16x16.json` + 16 个独立 tile；保持 v2.0 低饱和调色与冷缝。
- **Light 层**：`FX-01/02` 为冷青蓝硬边 3 级预混合光带 + 4 颗 1px 浮尘/束；普通 Alpha 叠放，勿 additive/screen；`FX-03` 为壁炉暖光分区参考/遮罩。
- **透明背景**：所有 sprite/整图/Light PNG 为 RGBA 二值 alpha（0/255；透明区域 RGB 填 `#172038`）；tiles 为不透明 RGBA；预览/对照/放大图为不透明 RGB。
- **色板校验**：33/46 Apollo colors used, non-Apollo = 0；不透明像素中纯黑 `#090a14` = 0；所有 PNG 原始 RGB 中 `#090a14` = 0。
- **纹理覆盖明细**：
- `ARC-01.wall` = 10.9%
- `ARC-01.ceiling` = 11.2%
- `ARC-01.beam` = 10.3%
- `ARC-01.piers` = 10.1%
- `ARC-03.wood` = 12.7%
- `ARC-04.wood_added` = 3.9%
- `ARC-04.wood_total_with_seams` = 14.3%
- `FUR-02.wood` = 10.8%
- `FUR-04.wood_frame` = 14.9%
- `FUR-05.wood_frame` = 14.6%
- `FUR-13.wood` = 11.0%
- `ARC-05.fabric_weave` = 11.1%
- `FUR-07.fabric_weave` = 10.4%
- `PROP-01.fabric_weave` = 11.9%
- `PROP-02.fabric_weave` = 11.7%
- `PROP-03.fabric_weave` = 12.6%
- `FUR-10.fabric_weave` = 12.2%
- `metal.highlight_px_total` = 689 px（稀疏 1px 高光，按规则不占总面积比例）
- **校验结果**：PNG 总数 45（25 项 P0 资产 + 16 个独立 tile + 1 tileset sheet = 42 张资产/瓦片 PNG；另 3 张文档图：preview / day_night / texture_zoom），问题 0 项。
