# Anchor · Godot 播放器

MIT。独立克隆本仓库，将本仓库的 `addons/anchor/` 整个复制到游戏的 `addons/` 下，并附上 LICENSE。开发 Anchor 编辑器时请与 anchor-editor 平级放置，由编辑器同步脚本。

## 目录

游戏项目只需保留 `addons/anchor/` 下的目录结构。

| 目录 | 职责 |
|---|---|
| playback | 可编辑工程播放器、烘焙动作播放器 |
| core | 文档读写、动画采样、贴图数据 |
| rigging | 锚点求解、肢体约束、网格工具 |
| rendering | 舞台绘制、渲染设置、效果与变换手柄 |

旧版项目升级时，将播放器入口从 `addons/anchor/anchor_player.gd` 改为 `addons/anchor/playback/anchor_player.gd`。烘焙播放器同样移到 playback 目录。

## Godot 4.8

可选示例由 anchor-editor 构建。解压 Anchor-Godot.zip，导入 GodotPlayer/project.godot。左边播放工程，右边播放动作包。空格切换播放，R 反向，方向键逐帧，Home 归零。这个工程不依赖编辑器。可将 `addons/anchor` 整个复制到自己的项目，也可单独复制其中的 `playback/motion_player.gd` 只播动作包。JSON 在导出游戏时要作为非资源文件一并打包。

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
