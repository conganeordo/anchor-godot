# Anchor · Godot 播放器

## 安装播放器

1. 从 [GitHub Releases](https://github.com/conganeordo/anchor-godot/releases/latest/download/Anchor-Godot.zip) 下载 **Anchor-Godot.zip**。选择带有动态库的附件，GitHub 自动生成的 Source code 只有源码。
2. 关闭 Godot，将 ZIP 解压到游戏根目录，确认 `addons/anchor/anchor.gdextension` 和 `project.godot` 的路径关系。首次安装后重新打开工程。
3. 在 Node2D 上挂载 `addons/anchor/playback/anchor_player.gd`，将 Source 指向 .anchor.json。需要导入 .anchor 资源时，在项目设置的插件页启用 Anchor Import。

播放器无需安装 Rust。单独分发 PCK 时还要携带对应平台的动态库。请用 Godot 4.8 的标准单精度版本，安装与编辑器版本一致的导出模板。

| 平台 | 包内目标 | 导出设置 |
| --- | --- | --- |
| 桌面 | Windows x64、Linux x64、macOS 通用动态库 | macOS 临时签名，未公证 |
| Android | arm64-v8a、x86_64 | 只勾选支持的 ABI，最低 API 24。原生库按 16 KB 页对齐 |
| iOS | ARM64 真机、ARM64 和 x86_64 模拟器 | 保留整个 AnchorCore.xcframework。用 macOS 和 Xcode 26 导出并设置自己的 Team 和 Bundle ID。部署目标不低于 iOS 14。[Godot 4.8 官方模拟器模板](https://github.com/godotengine/godot/issues/126450) 的引擎与 AccessKit 架构不匹配。使用 Apple Silicon 模拟器时需要自行构建匹配的 ARM64 引擎。真机导出可用官方模板 |
| Web | wasm32 单线程和多线程 | 使用 Compatibility 渲染器，开启 **Extensions Support**。Godot 根据 **Thread Support** 选择对应模块 |

Web 支持处于实验阶段。将导出的全部文件部署到同一站点，保留模块的原始文件名，游戏导出名不要使用 anchor_godot。服务器应为 .wasm 返回 `application/wasm`。建议先关闭线程，在 localhost 或 HTTPS 上测试。多线程要启用跨源隔离，例如通过下面的响应头。

```http
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

移动端导出前，在项目设置里启用 Import ETC2 ASTC（rendering/textures/vram_compression/import_etc2_astc）。如果游戏读取 .anchor.json，记得把 *.json 加入非资源文件导出过滤器。示例见 [测试预设](tests/export/export_presets.cfg)。

CI 发布前会从插件 ZIP 导出测试项目，验证 Android 模拟器、iOS 未签名真机应用链接和 Chromium 的两种线程模式。手动运行 Godot plugin 工作流并勾选 ios_simulator 时，CI 还会为测试工程编译专用的 ARM64 模拟器引擎。此引擎仅用于测试，不随插件分发。

## 从源码构建

移动端与 Web 的构建入口见 [cross.sh](scripts/cross.sh) 和 [CI 工具链](.github/workflows/plugin.yml)。Web 通过 native/web/Cargo.toml 复用 native/src/lib.rs，临时固定 godot-rust 0.5.5 以规避 [0.5.6 的 wasm32 布局问题](https://github.com/godot-rust/gdext/issues/1731)。

维护者更新 `native/runtime-rev` 时填入已推送的 anchor-rust 完整提交号。main 和 PR 会编译并测试插件。推送 v 开头的版本标签会在测试通过后自动发布 ZIP 和 SHA-256。

MIT。源码开发需要同级的 anchor-rust、Rust 1.94+ 和平台链接器。先在本仓库运行以下命令。

```powershell
pwsh -File scripts/build-native.ps1
```

脚本用 Cargo.lock 构建本机的 AnchorCore。CI 使用 Godot 4.8。动态库不入库。构建后将本仓库的 `addons/anchor/` 整个复制到游戏的 `addons/` 下，并附上 LICENSE。开发 Anchor 编辑器时请与 anchor-editor 平级放置，由编辑器同步脚本。

## 目录

游戏项目只需保留 `addons/anchor/` 下的目录结构。

| 目录 | 职责 |
|---|---|
| playback | 可编辑工程播放器、烘焙动作播放器 |
| core | 文档读写、原生接口、贴图数据 |
| rigging | 锚点编辑、调用 Rust 求解器、网格工具 |
| rendering | 舞台绘制、渲染设置、效果与变换手柄 |

旧版项目升级时，将播放器入口从 `addons/anchor/anchor_player.gd` 改为 `addons/anchor/playback/anchor_player.gd`。烘焙播放器同样移到 playback 目录。

## Godot 4.8

可选示例由 anchor-editor 构建。解压 Anchor-Godot.zip，导入 GodotPlayer/project.godot。左边播放工程，右边播放动作包。空格切换播放，R 反向，方向键逐帧，Home 归零。这个工程不依赖编辑器。可将 `addons/anchor` 整个复制到自己的项目，保留 anchor.gdextension 和 bin 下对应平台的动态库。工程和动作包都依赖 AnchorCore。JSON 在导出游戏时要作为非资源文件一并打包。

```gdscript
extends Node2D

var actor=preload("res://addons/anchor/playback/anchor_player.gd").new()

func _ready():
    actor.playing=false
    add_child(actor)
    actor.position=Vector2(360,260)
    actor.animation_event.connect(func(event): print(event))
    if actor.load_file("res://samples/lamp.anchor.json"):
        actor.play()
```

- 两种节点都支持 play(from_start)、pause、stop、seek(frame)、advance(seconds)、set_skin(title) 和 animation_finished 信号。传空字符串清除套装覆盖。loop 控制循环，speed 可为负。需要手动驱动时先 pause，再调用 advance，避免重复推进。
- 工程播放器另有 play_clip(title, fade_seconds)，切换时冻结当前显示姿势，混合锚点、旋转、缩放与透明度，过半切换贴图。可随时打断。未知名称返回 false，不改变当前动作。运行时调用 actor.view.rig 修改数据后请注意，下一次采样可能由轨道重写这些值。工程可由 Godot 兼容读取旧版 anchor=1，重新另存后再交给 Rust。
- 两种节点默认跟随宿主纹理过滤。需要与 Rust CPU 参考结果比较时，把节点的 texture_filter 设为 CanvasItem.TEXTURE_FILTER_NEAREST。

## 通用样例

在空 Godot 4.8 项目中放入 addons/anchor，将 anchor-editor/examples/gallery 下的三个工程文件复制到 samples 目录。复制 examples/player 中的 gallery.gd 和 gallery.tscn 到项目根目录，运行 gallery.tscn。示例使用 1024 × 580 的视口。也可直接从编辑器仓库运行 examples/Gallery.cmd。

```gdscript
# 工程已加载。箱子设置 actor.loop = false，角色和旗帜保持循环。
func switch_to(title: String):
    if not actor.play_clip(title, 0.25):
        push_warning("Unknown clip: " + title)
```

切换时只派发目标片段事件。过渡从当前画面冻结的姿势开始，动态效果继续取目标片段时钟。已烘焙的单个动作包没有片段切换功能。

## 事件语义

正向重播或切换片段立即交付一次第 0 帧事件。继续播放和直接 seek 不触发事件。正向推进在 (旧帧, 新帧] 触发，倒放在 [新帧, 旧帧) 触发。跨多圈时按照经过顺序投递，循环边界正向先终点后起点，反向先起点后终点。Rust 的 tick 在暂停时不推进。单次跨过 65,536 个以上循环标记会拒绝该次推进，可以改为 seek 或将步长拆小。

非循环时动作包在末尾保留最后一个可见帧，工程可以采到作者在终点写入的额外姿势。相同整数帧的顶点对照与透明度验证方法见编辑器仓库 docs/QA.md。

## 挂点、目标与换装

给锚点和需要换装的图层设置唯一名称。以下示例中 player 是可编辑工程播放器，prop 是它的子节点。每次动画采样后更新挂件。

```gdscript
var hand = player.marker("右腕", "右肘", Vector2(4, 0))
if hand != null:
    prop.transform = hand
var label_pose = player.marker("箱盖轴", "箱盖端", Vector2(12, -6))
if label_pose != null:
    sign_node.transform = label_pose

if not player.set_target("右腕", Vector2(48, 12), 0.75):
    push_warning(player.last_error)
player.release_target("右腕")
player.set_texture("右鞋", replacement_texture)
player.set_texture("右鞋", null)
```

目标位置使用工程坐标。先混合动画，再按权重求解。锁定优先，阻断允许直接控制，子点继承上游移动。权重 0 或释放会还原动画。换图只覆盖绘制，清空后恢复当前皮肤或片段贴图。找不到或重名时读取 last_error。动作包播放器的 `marker("右腕")` 读取当前整数帧烘焙变换，未导出时为 null。

## 将图集导入 AnimatedSprite2D

单独使用图集时仅需 `playback/sheet_loader.gd` 和导出的 sheet.json、同目录 PNG。使用 res:// 时将 JSON 加入项目导出过滤器。以下脚本挂在 AnimatedSprite2D 上。

```gdscript
extends AnimatedSprite2D
const Sheet = preload("res://addons/anchor/playback/sheet_loader.gd")
var sheet

func _ready():
    sheet = Sheet.load_sheet("res://art/walk/sheet.json")
    if not sheet:
        push_error("无法读取 walk 图集或分页图片")
        return
    sprite_frames = sheet.frames
    centered = false
    offset = -sheet.origin
    frame_changed.connect(update_attachment)
    play(sheet.info.name)
    update_attachment()

func update_attachment():
    var pose = Sheet.marker(sheet, frame, "右腕")
    if pose != null and has_node("Prop"):
        $Prop.transform = pose
```

每页复用同一纹理。帧率、循环和帧矩形写入 SpriteFrames。事件保留在 `sheet.info.events`，由宿主按经过的帧区间派发。挂点已换算成相对角色原点的像素坐标。图集和烘焙动作都无法重新编辑或求解原有约束。

## 周期相位

`normalized_phase()` 返回当前帧除以片段长度。`seek_phase(phase)` 按归一化位置静默跳转，循环时取模，单次播放时限制在 0 到 1。`play_synced(name, seconds)` 在目标片段的对应相位开始混合，不重新触发第 0 帧事件。普通起播沿用 `play_clip`。支撑期不同的步态可由游戏再调用 `seek_phase` 对齐脚步。

## 可选的原生导入

保留直接加载 .anchor.json 的用法。需要 Godot 导入缓存时，复制 addons/anchor 与 addons/anchor_import，启用 Anchor Import 插件。将同一 JSON 内容保存为 .anchor 文件，避免接管项目中的其他 JSON。将导入的资源拖到播放器的 Resource 属性，在 Initial Clip 中填片段名。留空时用工程当前片段。

导入器在保存 .res 前验证工程。Godot 检测源文件变化时重导入。运行中的独立游戏进程不会监视编辑器磁盘目录。工具可用 resource.update_source(text) 提交新内容，验证失败会保留旧资源。共享资源的播放实例保留归一化时间，按名称恢复已有片段、皮肤、目标与贴图覆盖。重载后重新设置依赖索引的遮罩。共享片段数据只读。

```gdscript
var mask = {"clip":"combat", "pins":[12,13], "layers":[5], "weight":0.7, "frame":8}
$Actor.smooth_fade = true
$Actor.play_synced("run", 0.15)
$Actor.set_overlays([mask])
```

上例索引来自 Orbit Cat。移除 frame 即按主片段相位同步。传空数组清除叠加。AnimationTree 可将值轨道绑定到 Actor:tree_phase 和 Actor:tree_weight。前者暂停内部时钟并静默定位，后者更新首个遮罩的权重。事件由外部时间轴负责，避免双重触发。验证见 anchor-orbit/tests/tree.gd。暂不增加独立混合树界面。

用 PowerShell 7 执行 `./tests/import.ps1 -Godot $env:GODOT -Project ../anchor-editor/examples/gallery/chest.anchor.json` 验证全新项目的导入与重导入。
