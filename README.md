<h1 align="center">花园防线 3D · PVZ3D</h1>

<p align="center"><b>第一人称《植物大战僵尸》同人塔防</b>　·　<a href="README_EN.md">English</a></p>

<p align="center">
  <a href="https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Windows-x64.zip"><img src="https://img.shields.io/badge/Windows_x64-Download_ZIP-21664a?style=for-the-badge&amp;labelColor=123b34" alt="Download for Windows x64"></a>
  <a href="https://suzhiboy.loc.cc/PVZ3D/"><img src="https://img.shields.io/badge/Web-Play_demo-ffce68?style=for-the-badge&amp;labelColor=123b34" alt="Play the browser demo"></a>
  <a href="https://github.com/suzhiboy/PVZ3D/releases/latest"><img src="https://img.shields.io/github/v/release/suzhiboy/PVZ3D?style=for-the-badge&amp;labelColor=123b34&amp;color=437c79" alt="Latest release"></a>
</p>

<p align="center"><a href="https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Windows-x64.zip"><b>下载 Windows 版</b></a>　·　<a href="https://suzhiboy.loc.cc/PVZ3D/">在线试玩三关</a>　·　<a href="https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Showcase.mp4">15 秒动作短片</a>　·　<a href="godot/README.md">玩法手册</a></p>

![第一人称站在向日葵和三线射手身后，守住前院的五行草坪](docs/media/endless.png)

当你站在向日葵身后，最远那一行发生了什么？看一眼右上角的小地图，跑过去补一颗坚果，再回头收阳光。你也可以穿过客厅，走到后院，在泳池里铺出一条睡莲防线。

**Windows 版**有 3 章 12 关和无尽模式。解压后双击 `PVZ3D.exe`，无需安装 Godot。**[浏览器试玩](https://suzhiboy.loc.cc/PVZ3D/)** 是最初的 Three.js 版本，包含清晨、午后和泳池三关，建议使用电脑和键鼠。两版进度独立。

## 从选卡到守住最后一波

| 确认来敌 | 选出你的卡组 |
| :--- | :--- |
| ![最终泳池关的敌人和各波出现时间](docs/media/preview.png) | ![54 张种子卡按用途筛选](docs/media/cards.png) |
| 逐波查看敌人和应对提示。战场上有 26 种僵尸，其中伴舞由舞王召唤。 | 从 54 种植物里最多带 9 张。预览看到气球，就切到「对空」挑一张。 |
| **后院 · 潮汐交替** | **前院 · 深夜** |
| ![水路架起三线射手，岸上用坚果挡路](docs/media/pool.png) | ![在星空下用蘑菇和坚果守住草坪](docs/media/night.png) |
| 先种睡莲，再把三线射手架在水上，照顾相邻两行。 | 夜里阳光稀少，带上阳光菇，把省下的阳光留给前排。 |

<details>
<summary><b>第一次玩？从「前院 · 清晨」开始</b></summary>

用推荐卡组开局，先在靠近房子的地方种向日葵。第一只僵尸出现后，在同一行补豌豆射手。小地图上的某一行变红时，说明敌人已经逼近家门。

| Windows 版操作 | 按键 |
| --- | --- |
| 移动、冲刺、跳跃 | `WASD`、`Shift`、空格 |
| 选卡、种植、铲除 | `1–9` 或滚轮、左键或 `R`、`Q` |
| 拾取、开门或爬烟囱 | `E`，靠近阳光与金币也会自动收取 |
| 推开靠近的僵尸 | 右键或 `F` |
| 查看网格、空场三倍速、暂停 | 按住 `Tab`、按住 `T`、`Esc` |

[全部操作与植物图鉴](godot/README.md) · [网页版操作](docs/browser.md#操作)

</details>

## 从源码运行

| 版本 | 启动方式 | 开发文档 |
| --- | --- | --- |
| Godot 4.7.2 | 导入 [project.godot](godot/project.godot)，资源导入后按 `F5` | [导出与回归测试](godot/README.md#验证与性能) · [编写关卡](godot/docs/level-authoring.md) |
| Three.js + TypeScript | 在仓库根目录运行 `npm ci`，再运行 `npm run dev` | [单文件打包与调试](docs/browser.md) · [下载离线试玩](https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Web.html) |

想收到新版本提醒，可以在仓库右上角选择 **Watch → Custom → Releases**。遇到问题，欢迎在 [Issues](https://github.com/suzhiboy/PVZ3D/issues) 留下版本号、关卡和复现步骤。

---

非官方同人项目。植物大战僵尸相关角色及原作权利归 PopCap Games / Electronic Arts 所有。**Model by Florenkin / PVZ_3d** · [模型署名及使用说明](godot/assets/zombies/normal_zombie_CREDITS.md) · [音乐说明](godot/README.md#音乐)
