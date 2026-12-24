"""从 docs/art/prompts/ 的数据拼出 docs/art/prompts-v2.md。

用法（仓库根目录）：
    py -3 tools/art/build_prompts.py          生成
    py -3 tools/art/build_prompts.py --check  只检查生成结果是否和仓库里的一致（不写文件）

共用段和人物锚点只写在 parts.json 里一处；改了它，重跑本脚本，所有提示词一起更新。
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'docs/art/prompts'
OUT = ROOT / 'docs/art/prompts-v2.md'
WHO_ZH = {'you': '你', 'vani': '瓦妮', 'monk': '修士', 'kid': '小柯', 'scar': '疤脸',
          'innkeeper': '老板娘', 'laocheng': '老秤', 'aman': '阿满', 'maqi': '麻七'}
TITLE = {'STYLE2': '画法段 STYLE2（所有图共用）', 'AVOID2': '反面段 AVOID2（所有图共用）',
         'NOTEXT': '无字段 NOTEXT（所有图共用）', 'PORTRAIT2': '立绘构图段 PORTRAIT2',
         'SCENE2': '场景构图段 SCENE2', 'ICON2': '图标构图段 ICON2'}


def load(name):
    return json.loads((SRC / name).read_text(encoding='utf-8'))


def fill(text, anchors):
    def sub(m):
        key = m.group(1)
        if key not in anchors:
            raise SystemExit(f'未知锚点 {{{{{key}}}}}')
        return anchors[key]['en']
    return re.sub(r'\{\{([A-Z]+)\}\}', sub, text)


def prompt(img, blocks, anchors):
    parts = [f'[{p}]\n{blocks[p]}' for p in img['parts']]
    if img.get('anchor'):
        parts.append('[ANCHOR]\n' + anchors[img['anchor']]['en'])
    parts.append('[THIS IMAGE]\n' + fill(img['body'], anchors))
    return '\n\n'.join(parts)


def section(img, n, blocks, anchors):
    head = f"### {n} `{img['id']}`（{img['priority']}）"
    meta = (f"- 内容：{img['zh']}\n- 原图 {img['raw']}，{img['crop']}，交付 {img['deliver']}。\n"
            f"- {img['ref']}")
    return f"{head}\n\n{meta}\n\n```\n{prompt(img, blocks, anchors)}\n```\n"


def build():
    parts = load('parts.json')
    blocks, anchors = parts['blocks'], parts['anchors']
    images = load('images.json')['images']
    ids = [i['id'] for i in images]
    if len(ids) != len(set(ids)):
        raise SystemExit('images.json 里有重复 id')
    out = [(SRC / 'intro.md').read_text(encoding='utf-8').rstrip() + '\n']

    out.append('## 1. 共用段\n')
    for i, (k, v) in enumerate(blocks.items(), 1):
        out.append(f'### 1.{i} {TITLE.get(k, k)}\n\n```\n{v}\n```\n')

    out.append('## 2. 人物锚点\n\n> 9 张旧头像全部重画，旧脸不沿用。下列英文段是锚点，每条提示词原样带上；中文是给验收看的摘要。\n')
    for i, (k, a) in enumerate(anchors.items(), 1):
        out.append(f"### 2.{i} {a['title']}\n\n摘要：{a['zh']}\n\n```\n{a['en']}\n```\n")
    out.append('### 2.10 各状态的姿态（同一人各状态至少改两样：朝向、头、肩、手）\n\n| 谁 | 状态 | 姿态 | 优先级 |\n|---|---|---|---|')
    for img in images:
        if img['group'] == 'portrait':
            out.append(f"| {WHO_ZH[img['who']]} | `{img['state']}` | {img['zh']} | {img['priority']} |")
    out.append('')

    out.append('## 3. 定样（6 张，先画这 6 张）\n')
    n = 0
    for img in images:
        if img['sample']:
            n += 1
            out.append(section(img, f'3.{n}', blocks, anchors))
    out.append((SRC / 'sample-check.md').read_text(encoding='utf-8').rstrip() + '\n')

    out.append('## 5. 批量（定样通过后再画）\n')
    groups = [('portrait', '立绘'), ('scene', '场景和标题'), ('icon', '图标')]
    for gi, (g, name) in enumerate(groups, 1):
        out.append(f'### 5.{gi} {name}\n')
        n = 0
        for img in images:
            if img['group'] == g and not img['sample']:
                n += 1
                out.append(section(img, f'5.{gi}.{n}', blocks, anchors).replace('### ', '#### ', 1))
    return '\n'.join(out)


def main():
    text = build()
    if '--check' in sys.argv:
        same = OUT.exists() and OUT.read_text(encoding='utf-8') == text
        print('一致' if same else 'prompts-v2.md 不是最新，请重跑 build_prompts.py')
        sys.exit(0 if same else 1)
    OUT.write_text(text, encoding='utf-8', newline='\n')
    print(f'已写 {OUT.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
