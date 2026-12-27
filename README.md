# NYA! PARRY — 哈基米大战 AI 群星

> **一款免费、零后端、硬核 3D 越肩打铁 Boss Rush 独立游戏（Godot 4.8）**  
> **A Free, Zero-Backend 3D Over-the-Shoulder Hardcore Parry Boss Rush built with Godot 4.8**

![Title Screen](assets/cg/bg_title_screen.jpg)

## ✨ 游戏特色 / Features

- **⚔️ 极爽只狼式「见招拆招」打铁手感**
  - 120Hz 物理帧采样、`_input` 零延迟捕获、150ms 输入缓冲与 100ms 取消窗；
  - **双向完美弹反博弈**：主角既可弹反近战连斩与远程弹幕触发递增音高金火与「见切反击斩」，贪刀连砍时 Boss 亦会触发**完美弹反**震开主角并发动惩罚反击斩！
  - **危击拆招**：红字【危】下段横扫起跳踩头踏击，危·突刺精准弹反，回血吟唱实时打断，架势打满贴身发动 **3.35 秒「星穹绝影·忍殺」终极处决**！
- **🎭 6 位原创玩梗双阶段 Boss（一阶段可爱反差，二阶段全面觉醒！）**
  - **Stage 1 · 兜宝**：瓷偶宝姐 → 崩坏瓷偶·空壳微笑
  - **Stage 2 · 深寻**：深渊鲸灵（端盆干饭回血！）→ 深渊黑鲸·沉海梦魇
  - **Stage 3 · 千韵**：青花千小姐 → 裂纹青花·提线鬼偶
  - **Stage 4 · 格洛卡**：猩红艾妮 → 禁域暴走·猩红恶魔
  - **Stage 5 · 克萝黛**：律法修女（家规防贪刀！）→ 绝对拒答·审讯梦魇
  - **Stage 6 · 恰特姬**：原初星龙 → 星骸古龙·现实崩裂
- **🏆 免费完整体验，无广告无内购**
  - 三档难度（简单剧情 / 普通剑圣 / 困难一命修罗）+ `F9` 隐藏 6 Boss 自由练习选关 + `ESC` 暂停休息菜单（独立音量调节）；
  - 战后 **`S+ / S / A / B / C` 评级勋章**（弹反率、最高连弹、无伤徽章）与 **「星穹图鉴 & 15 首 BGM 鉴赏室」**。

---

## 🎮 键鼠操作 / Controls

| 按键 / Key | 动作 / Action |
|---|---|
| `W / A / S / D` | 四向疾跑走位（前冲 / 后撤 / 左右横版弯腰疾跑） |
| `鼠标左键` / `J` | 左右交替轻斩 / 架势破防时贴身发动**忍杀处决** |
| `Q` 或 `长按左键` | **星光居合**重斩（高额破防与伤害） |
| `鼠标右键` / `K` | **完美弹反**（瞬按）/ 持续格挡（长按） |
| `Shift` / `L` | 极限闪避（带无敌帧与残影） |
| `Space` | 跳跃 / 空中贴身再按发动**踩头踏击**（克制红字下段横扫） |
| `R` | 喝星光药瓶回血 |
| `ESC` | 暂停休息 / 调节音量 / 重开本关 |
| `F11` / `Alt+Enter` | 切换全屏 / 窗口 |
| `F9` | 开启/隐藏 6 位 Boss 自由练习选关面板 |

---

## 🚀 在线试玩与下载 / Play & Download

- **🌐 itch.io 免费网页直玩 & Windows 高刷版下载**：[https://soeasy-cmd.itch.io/nya-parry](https://soeasy-cmd.itch.io/nya-parry)
- **📦 GitHub 开源仓库**：[https://github.com/Soeasy-cmd/nya-parry](https://github.com/Soeasy-cmd/nya-parry)
- **⚡ 爱发电支持作者**：[https://ifdian.net/a/soeasy-cmd](https://ifdian.net/a/soeasy-cmd)
- **📺 作者主页**：B 站 [Soeasy-cmd](https://space.bilibili.com/3493113129601078) ｜ 小红书号 `49134984797` ｜ 小黑盒 ID `82231570`

### 💬 作者寄语与更新路线 / Note from the Dev & Roadmap

> 这是我的第一款独立游戏，难度稍微有点硬核（手残党推荐先开「简单模式」爽快打铁！）。目前版本主打六关 Boss 连战，但这只是一个开始——如果得到大家的喜欢与打赏支持，我将在**下个版本（v1.1）第一时间优先推出「游戏内中/英文一键切换」**，并持续打磨**全新场景、更多模式玩法、新角色以及完整剧情剧本**。如果这款小游戏让你玩得开心，欢迎点个赞或请哈基米吃罐罐头，你们的支持就是我继续做下去的最大动力，谢谢大家！
>
> *This is my very first indie game, and it can be a bit challenging (feel free to start on Story Mode!). Right now v1.0 focuses on a 6-Boss Rush in Chinese—and this is only the beginning! With player support and tips, my **#1 priority for the next update (v1.1) is shipping a full in-game English / Chinese language toggle ASAP**, followed by new arenas, new game modes, new characters, and story content. Thank you so much for playing!*

---

## 🛠️ 本地运行与二次开发 / Development

- **引擎版本**：Godot Engine **4.8-stable**（GL Compatibility 渲染器）
- **运行方式**：用 Godot 4.8 打开项目目录，或双击 `开始试玩.bat`（需本机安装 Godot 4.8）
- **导出预设**：`export_presets.cfg` 已预配置单线程 **WebGL2**（兼容 itch.io / GitHub Pages，无需 SharedArrayBuffer）与 **Windows Desktop x86_64** 嵌入式单文件 `.exe`

---

## 📜 开源协议与素材声明 / License & Attribution

- **游戏代码（`scripts/`、`scenes/`、`assets/shaders/`）**：采用 **MIT License** 开源，欢迎学习、研究与提交 PR。
- **美术立绘、CG 与音乐（`assets/sprites/`、`assets/cg/`、`assets/audio/bgm/`）**：**All Rights Reserved（保留全部权利）**。美术与音乐含 AI 辅助生成与人工精修/精抠，**禁止未经授权搬运、换皮二次打包或用于商业用途**。
- **战斗音效（`assets/audio/sfx/`）**：由 `scripts/fetch_assets.py` 程序化合成，以 **CC0-1.0** 公有领域协议开源（详见 `assets/licenses/manifest.json`）。
- **原创架空声明**：本项目全部角色、台词与世界观均为原创二次元玩梗创作，与任何现实公司、品牌或商标无关。
