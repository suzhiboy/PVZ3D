# PVZ1 普通僵尸 · 授权高精度模型

## 内容

| 文件 | 说明 |
| --- | --- |
| `PVZ1_Normal_Zombie_Florenkin.blend` | 作者原始静态 Blender 源文件；所有 PBR 贴图已打包 |
| `PVZ1_Normal_Zombie_Florenkin.glb` | 作者原始静态 PBR GLB 2.0，27 张纹理内嵌 |
| `PVZ1_Normal_Zombie_Florenkin_rigged.blend` | 带 `ZombieRig` 骨架和五组动作的可编辑 Blender 文件 |
| `PVZ1_Normal_Zombie_Animated_Florenkin.glb` | 带蒙皮和五组动画的 PBR GLB 2.0，可直接导入引擎 |
| `preview_three_quarter.png` / `preview_front.png` / `preview_side.png` / `preview_head.png` | 作者提供的预览 |
| `CREDITS.md` | 作者署名、授权记录与使用边界 |
| `rig_manifest.json` | 骨骼、权重方式、动作时长、导出哈希 |
| `SOURCE_README.md` | 原作者 README 原样副本 |
| `model_manifest.json` | 作者提供并校验过的网格规格清单 |

## 规格

- 模型：普通僵尸（PvZ1）；原始文件为静态参考姿态，另有本项目制作的骨架/动作版本
- 高度：约 2.64 m
- 边界：1.361 × 1.098 × 2.640 m
- 网格：287,614 顶点 / 573,975 三角面 / 265 meshes
- 材质：23 个；其中 9 个带 PBR 颜色、法线和 ORM 贴图，共 27 张内嵌贴图
- 骨骼/动画：23 根骨骼 / 5 个动作（`Idle`、`Walk`、`Eat`、`Hit`、`Fall`）
- 贴图依赖：无，GLB 与 `.blend` 均已内嵌/打包

## 使用

- Blender 4.5 或更高版本直接打开 `.blend`。
- 动画文件：打开 `PVZ1_Normal_Zombie_Florenkin_rigged.blend`，选择 `ZombieRig`，在 Action Editor 中切换 `Idle`、`Walk`、`Eat`、`Hit`、`Fall`。
- 游戏导入：`PVZ1_Normal_Zombie_Animated_Florenkin.glb` 已含蒙皮和五个动画剪辑，GLB 坐标系为 Y 轴向上、正面朝 +Z。
- 当前权重是按身体区域与骨骼线段距离生成的程序化蒙皮，并对手掌、鞋子和面部小件做刚性约束；幅度极大时衣摆、裤腿仍可能出现折痕或轻微穿插。尚未制作 LOD、碰撞体或引擎内的动画状态机。
- Blender MCP 的 `1234`/`9876` 端口只承担操作通道；本交付不包含任何独立建模脚本。

## 署名与授权

模型作者：**Florenkin**  
来源：<https://github.com/Florenkin/PVZ_3d>，路径 `assets/3D/normal_zombie`  
授权说明：用户确认已获得作者许可用于本项目。源仓库没有 LICENSE 文件，因此本项目不外推为开源；
对外展示、再分发或商业使用前需再次获得作者书面许可。保留 “Model by Florenkin / PVZ_3d” 署名。

《植物大战僵尸》角色 IP 归 PopCap Games / Electronic Arts；这是非官方同人资产。

## SHA-256

原始静态资产：

- `PVZ1_Normal_Zombie_Florenkin.blend`：`62637ee6baa7e497c7a043af0f894747b07c904f44b05a0e4a49942769bf559c`
- `PVZ1_Normal_Zombie_Florenkin.glb`：`6d5e00dae247600671fa91e91bea9e9c31581096d59a2eb6c936af4b1cfbf24a`

本项目骨骼/动作版本：

- `PVZ1_Normal_Zombie_Florenkin_rigged.blend`：`18afa8e668ee5f7530e0a03e5c3ae70ac06b94c5a2476e41822da8282bd430fc`
- `PVZ1_Normal_Zombie_Animated_Florenkin.glb`：`5d69f57c5369e7bd1a767e977ec089bf76e2d2846f40c8d88b1c880cb4352ab4`
