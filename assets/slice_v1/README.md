# Vertical Slice Art Pack — 第三幅挂毯之后 · 烛影石堡

版本 1.0.0 ｜ 640×360 ｜ 16×16 环境网格 / 8px UI 网格 ｜ Apollo 46 ｜ 二值 Alpha ｜ 无抗锯齿

## 目录

```
vertical_slice_assets/
├─ manifest.json                 # 全部资产组：尺寸、锚点/脚底基线、建议图层、帧数、fps、槽位名、文件清单
├─ preview_assets_sheet.png      # 资产排布预览（道具 2× / 诺拉 3× / 特效 1× / UI 1×–2×）
├─ props/                        # E1–E14 + E17 手套（含挂毯 2 帧、吊灯 2 态、壁灯 2 态、粉笔 2 态、旧门关/开 + 锁牌 + 三环 6 帧）
├─ characters/                   # E12 诺拉 32×48：idle 4 帧 + talk 2 帧
├─ fx/                           # V1–V9 特效与硬边光带、烛焰、夜纱 3 帧、浮尘
└─ ui/                           # U1–U8 UI：准星、提示条、咒语环、信件、对话、暂停、结算、浮字条与标记
```

## 关键规格

- **风格**：延续 v2.1「烛影石堡」——大形体、低饱和、冷暖双色光叙事；魔法色仅用于三咒语：暖金 `#be772b/#de9e41/#e8c170`（照明）、青蓝 `#3c5e8b/#4f8fba/#73bed3/#a4dddb`（悬浮）、紫红 `#7a367b/#a23e8c/#c65197/#df84a5`（开锁）。环境/贴花无描边，道具与诺拉使用 1px 深色轮廓 `#10141f`；阴影用冷灰蓝，不使用纯黑。
- **动画帧**：命名后缀 `_01..NN_<WxH>.png`。诺拉 idle 4 帧（6–8fps）+ talk 2 帧（8–10fps）；挂毯 2 帧轻摆（2fps）；旧门三环 6 帧（3fps，2s/圈）；烛焰 3 帧（8–10fps）；夜纱 3 帧退散（约 3.75fps，0.8s）；光球/爆闪/散开 3–12fps；浮尘 2 帧。
- **透明与校验**：所有资产 PNG 为 RGBA 二值 Alpha（0/255），无色板外颜色，不透明像素中纯黑 `#090a14` = 0；PNG 总数 125（含 1 张预览）。
- **UI 字体**：面板文字以 Noto Sans CJK Bold 12px / 10px 做 1-bit 阈值渲染（无抗锯齿），8px 标签使用 5×7 像素拉丁字模；正式入库按设计文档 5.2-E 建议替换为开源授权像素中文字体并保持相同字号/基线。
- **锚点**：PNG 均为紧裁切或固定画布；`manifest.json → asset_groups[].anchor_px_in_image` 给出图内锚点，`foot_baseline_y_scene` 给出 640×360 场景脚底基线（默认为 294，门/旧门/吊灯/灯架/长明灯/夜纱按场景摆放）。诺拉图内脚底基线为 local y=47。
- **V8 硬边光带**：每色 3 档预混合色带（外暗→中→内亮），提供 96×96 光晕、128×64 地面光池、640×360 整幅光束+光池（预览联系表未展开 640×360）；使用普通 Alpha 叠放，配合 CanvasModulate 暗场，不使用半透明 PNG。

## 主要槽位

- **E10 旧门**：`closed` / `open` / `lockplate_separate`（28×36，位于门体局部 (18,64)）/ `rings_01..06`（28×36，6 帧紫红三环，可叠在锁牌上）。
- **E14 灯架柜**：`lamp_01..08` 位于 (x, base_y) = (16,40),(32,40),(48,40),(16,73),(32,73),(48,73),(23,106),(41,106)；`small_lamp_lit_overlay` 10×12 可按 0.15s 间隔依次叠加。
- **U3 环形咒语页**：`top = 照明 lumos` 槽心 (80,24)；`bottom_left = 悬浮 leviosa` 槽心 (48,80)；`bottom_right = 开锁 alohomora` 槽心 (112,80)；半径 36px，槽位 24×24，图标 12×12。
- **U5 对话条**：`dialogue_sample` / `dialogue_empty_frame` / `nameplate_nora`（48×14，条内 (12,5)）。
- **V1/V5 三色映射**：`gold → lumos 照明`，`cyan → leviosa 悬浮`，`magenta → alohomora 开锁`。

> 本资产包不包含 Godot 代码，不修改 `gryffindor_assets_v1` v2.1 资产包。
