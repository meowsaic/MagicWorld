# MagicWorld · 垂直切片 P0《第三幅挂毯之后》

Godot 4.3 垂直切片：4 段连续场景、3 个咒语卡点、诺拉对话、长明灯点亮与结算卡。
无战斗、无跳跃、无背包、无存档；无常驻 HUD；内容为原创魔法世界观（内部原型沿用沿用代号，对外命名切换见 `resources/text/zh_cn.json` 中 `*_public` 字段）。

- 基线分支：`trae/agent-926cde330dc06acd`（commit `9cc6c73`）
- 实现分支：`trae/vertical-slice`
- 引擎：Godot 4.3-stable · GL Compatibility · 640×360 逻辑视口 / 1280×720 窗口 · 整数缩放 · Nearest
- 旧场景 `scenes/gryffindor_common_room.tscn` 与旧自测完整保留、未改动。

---

## 1. 运行步骤

### 环境
- Godot 4.3-stable（Linux 版可执行文件，例如 `Godot_v4.3-stable_linux.x86_64`）。
- Linux 无桌面环境需 X11 虚拟显示（Xvfb / Xvnc）才能运行有窗口模式与截图；逻辑自测可用 `--headless`。

### 启动切片
```bash
# 直接运行（主场景已切到 res://scenes/slice/slice_root.tscn）
godot --path .

# 若首次解压后资源尚未导入（zip 已附 .godot 缓存，一般无需此步）
godot --headless --path . --import
godot --path .
```

### 运行旧场景（基线保留）
```bash
godot --path . res://scenes/gryffindor_common_room.tscn
godot --path . res://scenes/gryffindor_common_room.tscn -- --selftest
```

---

## 2. 按键与流程

| 输入 | 行为 |
| --- | --- |
| `A / D` 或 `← / →` | 左右行走（沿 y=294 走线，无跳跃） |
| `E` | 交互 / 查看 / 读信 / 拾取 / 掀挂毯 / 推进对话 / 关闭浮层 |
| 鼠标移动 | 自由瞄准（自定义像素准星 3 态：普通 / 射程内目标 / 超距） |
| 鼠标左键 | 施放当前咒语；阅读/对话中为推进/关闭 |
| 按住鼠标右键（或 `Tab`）0.12s | 在鼠标处展开环形咒语页；移到槽位松开选择，槽外松开保持原咒语，`Esc` 取消 |
| `1 / 2 / 3` | 直选：照明 / 悬浮 / 开锁 |
| 鼠标滚轮 | 按 照明→悬浮→开锁 循环切换 |
| `Esc` | 打开/关闭暂停页；关闭读信/墙字/对话（对话中 Esc 视为未完成） |
| `F3`（开发版） | 开关调试面板：坐标、相机、状态标记、当前目标、统计、错误计数 |

流程：休息室读信/取杖 → 走廊用**悬浮**托回吊灯 → 掀开第三幅旧挂毯 → 暗道用**照明**驱散夜纱并显出墙字 → 用**开锁**打开旧门 → 旧灯室与诺拉对话、用**照明**点亮长明灯 → 结算卡（`[再走一次]` / `[退出]`）。

已按架构默认值实现：转场 0.20s + 0.20s；吊钩在 cp1 未解时允许查看（x≈614 优先吊钩，走到门前优先吊灯）；旧灯室回暗道出生点 `x=1040`；已解对象隐藏 `[E]` 但保留查看完成态文本；`[退出]` 直接 `get_tree().quit()`；中文字体使用 OFL 授权的 **Fusion Pixel 12px zh_hans**（`assets/fonts/`，附 `OFL.txt`）。

---

## 3. 目录与架构

```
project.godot                       # 5 Autoload + InputMap + 主场景 slice_root.tscn
autoload/                           # 5 个 Autoload（技术设计 §1.2）
  game_state.gd                     # 纯数据：标记/UI 模式/统计/错误计数/纠偏
  spell_system.gd                   # 咒语目录、选咒、前摇/冷却、光球扫描、命中分发
  interaction_system.gd             # 可交互物注册、最近可选、E 分发、提示刷新
  ui_root.gd                        # 全部 UI、准星、咒语环、模态输入仲裁、转场遮罩、F3
  scene_router.gd                   # 房间生命周期、Player reparent、相机、转场、重开/退出
scripts/slice_root.gd               # 主场景胶水：WorldRoot/RoomSlot/Player/CameraRig/WorldFx
scripts/player/player.gd            # CharacterBody2D 水平移动 + 杖尖咒语色微光
scripts/camera/camera_rig.gd        # FIXED/FOLLOW，limits = 0..width（修正 0–320/0–480 语义）
scripts/rooms/room_base.gd + 四房间脚本
scripts/interaction/                # Interactable / SpellTarget / Gate / SpellSurface / TransitionZone
scripts/spells/orb_visual.gd        # 光球 3 帧 + 3 点拖尾
scripts/fx/                         # FrameAnim / CueView / darkness.gdshader / SliceFx
scripts/ui/                         # UITheme / WorldPromptLayer / HudLayer / OverlayLayer / DebugLayer
scripts/text/text_table.gd          # 文案表加载（internal/public 显示名切换）
resources/spells/                   # SpellDef + SpellCatalog + lumos/leviosa/alohomora.tres
resources/targets/                  # SpellTargetDef：cp1_chandelier / cp2_veil / cp3_gate / cp4_long_lamp
resources/rooms/                    # RoomDef：common_room / corridor / hidden_passage / old_lamp_room
resources/text/zh_cn.json           # 全部界面/剧情/查看/失败短句
scenes/slice/slice_root.tscn        # 主场景
scenes/rooms/room_*.tscn            # 切片四房间（旧场景保留不动）
assets/slice_v1/                    # 新增资产包 v1.0（manifest + props/characters/fx/ui）
assets/generated_slice/             # 信件/魔杖小精灵（程序生成）
assets/fonts/                       # Fusion Pixel 12px zh_hans + OFL.txt
tests/slice_acceptance.gd           # 切片自动化自测（--slice-selftest）
tests/slice_shots.gd                # 实机关键截图（--slice-shots=<dir>）
tools/build_slice_resources.gd      # 重建数据资源 .tres
tools/add_input_map.gd              # 重建 project.godot InputMap
shots/                              # 关键截图（.gdignore 防止被当资源导入）
```

数据驱动：3 个 `SpellDef`、4 个 `SpellTargetDef`、4 个 `RoomDef` 与文案表均可独立修改，不需要改逻辑代码；行走速度/射程/冷却/前摇/转场时长均来自资源。

---

## 4. 测试与验证结果

### 旧场景回归（基线 37 项）
```bash
godot --path . res://scenes/gryffindor_common_room.tscn -- --selftest
```
结果：`SELFTEST_RESULT pass=37 fail=0`（旧场景文件与旧自测脚本未修改）。

### 切片自动化自测（179 项）
```bash
godot --headless --path . -- --slice-selftest     # 逻辑自测
godot --path . -- --slice-selftest                # 实机窗口自测（X11）
```
结果：`SLICE_SELFTEST_RESULT pass=179 fail=0`（headless 与实机窗口均全绿）。覆盖要点：
- 5 个 Autoload、InputMap、3 SpellDef / 4 SpellTargetDef / 4 RoomDef、相机 limits、旧场景不受影响。
- 三咒语各解一个卡点：悬浮→吊灯（cp1）、照明→夜纱（cp2）、开锁→旧门（cp3），照明→长明灯（cp4 结算）。
- 错误咒语反馈矩阵：每个卡点用另外两个错误咒语各施放 10 次，标记/Gate/墙字均不变；错误短句、超距「太远了。」、连续 3 次纠偏（每卡点上限 2 次）、空壁灯纠偏、手套响应面。
- 跨房转场与状态保留：休息室↔走廊↔暗道↔旧灯室；旧门开后回走廊/暗道/旧灯室，门、灯、墙字、线索、统计全部保留；旧灯室回暗道出生 `x=1040` 不立即回弹。
- 重开清场：结算卡 `[再走一次]` < 0.3s 完成，标记/统计/内部表/咒语系统/UI/碰撞/光照全部清零；暂停页重新开始需二次确认；无孤儿目标。
- UI 输入锁与模态：读信/墙字/对话/暂停/结算期间的移动与施法锁；`Esc` 取消对话不置 `talked_nora`；未读信时对话显示第 4 句；暂停页重读线索；结算卡 `Esc` 无效；`再走一次` / 退出按钮；F3 调试开关。
- 不读信流程可通关（B6 路径）；已解对象隐藏 `[E]` 但 `E` 查看仍返回完成态文本；吊钩在 cp1 未解时可查看。

### 关键截图
```bash
# 生成到 shots/（Xvfb 下可先将指针移出窗口避免截入系统鼠标块）
xdotool mousemove 1350 1000
godot --path . -- --slice-shots=shots
```
已生成（1280×720，最近邻）：
- `shots/01_common_room.png` 休息室（对象旁 `[E] 读信` 提示）
- `shots/02_note_letter.png` 休息室读信浮层（320×160 羊皮纸）
- `shots/03_corridor_before.png` 走廊解谜前（坠落吊灯、吊钩 cue、查看提示）
- `shots/04_corridor_after.png` 走廊解谜后（吊灯悬挂、三烛重燃、暖光池、第三幅挂毯）
- `shots/05_passage_veil.png` 暗道夜纱（冷蓝压暗、3 点微光、空壁灯、刻字）
- `shots/06_passage_gate.png` 暗道墙字显现 + 旧门/紫红三环
- `shots/07_wall_clue_note.png` 墙字浮层（紫红三环 + 开锁线索）
- `shots/08_passage_gate_open.png` 旧门打开 + 暖光漫入
- `shots/09_old_lamp_room_lit.png` 旧灯室长明灯点亮 + 灯架 8 盏
- `shots/10_old_lamp_room_result.png` 结算卡（标题、三咒语、统计 线索 2/2、按钮）

### 其他工具
```bash
godot --headless --path . --script res://tools/build_slice_resources.gd  # 重建 .tres 数据资源
godot --headless --path . --script res://tools/add_input_map.gd          # 重建 InputMap
```

---

## 5. 已知问题与说明

1. **无音效**：音频为 P1 可选范围，本次未接入；`SpellDef` / `SpellTargetDef` 已预留 `*_sfx_key` 字段。
2. **首次进入暗道的转场耗时**：转场遮罩固定 0.20s + 0.20s；资源预热后实测总耗时约 0.38–0.44s。在全新环境首次使用暗道 Shader 时，驱动首次编译/资源加载可能带来一次性卡顿（后续往返正常）。
3. **截图中的系统鼠标块**：在 Xvfb/Xvnc 虚拟显示下，若真实指针停在窗口内，`get_viewport().get_texture().get_image()` 可能把系统指针截成白色方块；运行截图脚本前用 `xdotool mousemove 1350 1000`（或真实桌面操作）即可避免。游戏内自定义准星（13×13 三态）正常绘制。
4. **字体与字号**：使用 Fusion Pixel 12px OFL 完整字库（约 7.3MB）；中文正文与标签统一按 12px 像素网格绘制（未使用 8px 中文字以免缩放发糊），英文/数字同样清晰可读。
5. **长文案浮字条**：设计稿写 160×32 / 两行；较长查看句（如吊灯、旧门查看文本）按内容自动换行并动态增高（最宽 192px），避免截断。
6. **UI 素材的烘焙样字**：共享资产包中 `ui_prompt_*`、`ui_pause_overlay`、`ui_result_card`、`ui_letter_overlay` 等带有样例烘焙文字，切片未直接使用这些样字，而是按同一色板/网格不透明面板 + 文案表动态绘制；仅复用无文字的图标、键位、蜡封、名牌、对话空框等素材。
7. **旧场景入口**：`project.godot` 的主场景已切到切片；旧场景请用显式场景路径运行（见 §1），旧自测 37 项仍全绿。
8. **按设计不做**：敌人/战斗、跳跃、背包、存档、多 NPC、第四咒语、手柄与改键、设置页、多语言；`[退出]` 直接退出进程；`public` 对外命名切换字段已准备但默认 `internal`。
9. **暖光/冷光带观感**：使用资产包预混合硬边 3 档光带（普通 Alpha、非叠加），在部分解谜后（吊灯/壁灯/旧门/长明灯）以池状硬边光斑呈现，块面感较强，符合资产规范但非柔和光照。
