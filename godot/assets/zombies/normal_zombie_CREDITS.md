# 第三方资产授权与署名

## 普通僵尸模型

- **作品**：`normal_zombie` — 普通僵尸高精度静态参考模型
- **作者**：Florenkin
- **来源项目**：<https://github.com/Florenkin/PVZ_3d>
- **源路径**：`assets/3D/normal_zombie`
- **引入日期**：2026-11-02
- **授权**：用户在本项目中确认已取得作者允许使用该模型；本目录保留用户提供的授权说明作为依据。
- **使用方式**：原始网格、贴图、材质和造型均来自作者；本项目通过 Blender MCP 将零件合并为
  可蒙皮网格，建立 23 骨骼并制作五组动作。未重绘造型，未替换贴图。
- **限制**：源仓库未附带独立 LICENSE 文件。除本项目内的使用外，不再对外转售、单独再分发或
  声称模型为本人原创；任何额外分发需作者另行许可。
- **署名**：展示或交付时须保留 “Model by Florenkin / PVZ_3d”。

## 原始 IP

《植物大战僵尸》（Plants vs. Zombies）角色与相关 IP 归 PopCap Games / Electronic Arts 所有。
本资产是非官方同人创作，仅用于个人学习与非商业原型，不代表授权方或版权方立场。

## 文件

| 文件 | 说明 |
| --- | --- |
| `PVZ1_Normal_Zombie_Florenkin.blend` | 作者提供的 Blender 源文件，贴图已打包 |
| `PVZ1_Normal_Zombie_Florenkin.glb` | 作者提供的原始静态 PBR GLB，内嵌 27 张贴图 |
| `PVZ1_Normal_Zombie_Florenkin_rigged.blend` | 本项目基于授权模型制作的骨架/动作 Blender 文件 |
| `PVZ1_Normal_Zombie_Animated_Florenkin.glb` | 本项目导出的蒙皮动画 GLB |
| `SOURCE_README.md` | 原作者 README（保留原样） |
| `model_manifest.json` | 作者记录的网格/尺寸清单 |
| `preview_*.png` | 作者提供的四张预览 |

## 骨骼与动作

`PVZ1_Normal_Zombie_Florenkin_rigged.blend` 和 `PVZ1_Normal_Zombie_Animated_Florenkin.glb` 中的
骨架、蒙皮权重和五组动作由本项目通过 Blender MCP 在授权模型上追加制作。原始造型、网格和贴图
仍归原作者 Florenkin；二次修改遵循上述授权确认。

## 本项目此前自建模型

`D:/PVZ3D/.workbuddy/assets/pvz-zombie/PVZ1_Zombie.blend` 与本目录的授权模型相互独立。
前者是本轮从零程序化构建的版本，不使用第三方网格或贴图；后者为用户获授权引入的成品。
