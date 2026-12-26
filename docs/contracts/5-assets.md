# 契约五：美术和声音文件

画法规则在 `docs/design/08-art.md` 和 `art/style/rules.md`，母版和检查脚本在 `art/style/`，直接 import 用，不复制改名。

## 1. 物品图

- 源：`art/src/items/<id>-<档 0..3>.svg`，六层 `pad water ink cuts patch dent`，根节点带 `data-hook`（吊点）、`data-mouth`（接雨口）、`data-open`（开口，落块从这儿出）。
- 成品放 `assets/art/items/<id>/`，由脚本从源生成，不手改：
  - `<档>.png` 成品底图（垫色、墨、补件，肚子是纸白，不带水）
  - `<档>-cuts.png` 刀痕层
  - `<档>-belly.png` 肚子遮罩，白色是能装水的地方
  - `meta.json`：`cells`、画布大小、吊点、接雨口、开口、每档肚子的上下沿
- 按 4K 实际大小出：一格宽 240 像素，每件宽 = 240 × 格数 − 26，高不超过 436，带 mipmap。1080p 和 720p 由引擎缩。
- 水位、糊、盖、敞、换件补丁、凹痕全部由画面代码叠上去，不出成图。

## 2. 其他

| 东西 | 路径 | 说明 |
|---|---|---|
| 居民 | `assets/art/characters/<拼音>/<状态>.png` | 高 1440 像素，透明底；每位至少平常、起劲、受挫，主角五态 |
| 场景 | `assets/art/scenes/<地点>.png` | 3840×2160；会动的部分（天、水）单独成层，`<地点>-sky.png` 等，附 `meta.json` |
| 四种块 | `assets/art/blocks/` | 每种至少三套刻法，小中大 |
| 板材、零件、凹痕图标 | `assets/art/planks/`、`assets/art/marks/` | 96 像素能认 |
| 界面件 | `assets/art/ui/` | 九宫格写进 `meta.json` |
| 字体 | `assets/font/` | 标题 `CRougeCut.ttf`，正文思源黑体子集，附 OFL |
| 音效 | `assets/audio/sfx/<名>.ogg`，多变体 `<名>-1.ogg` | 48 kHz |
| 音乐 | `assets/audio/music/<名>.ogg`，分层 `<名>-<层>.ogg`，附循环点 | |

每批图交上来先过 `art/style/check.py`，再由没画它的人看总览图验收。
