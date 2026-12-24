"""检查立绘状态对照表 data/visual/portrait_moods.json。

用法（仓库根目录）：py -3 tools/art/check_portrait_moods.py
有错误时退出码为 1。检查：
  1. lines.json 里每句有说话人的对白都在表里（键「键#下标」），说话人和原文没变；
  2. 表里没有已经不存在的键；
  3. 每个状态都在该说话人的 states 里（{who} 要求四名主要人物都有这个状态），没有立绘的说话人 mood 为 null；
  4. 每个人的每个状态都在 docs/art/prompts/images.json 里有对应的图（portrait_<id>_<state>）；
  5. 同一人的同一句原文给了不同状态时提示（按原文兜底时会取第一条）。
另外列出还没交付的立绘文件（只提示，不算错）。
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TABLE = ROOT / 'data/visual/portrait_moods.json'
LINES = ROOT / 'data/tp/lines.json'
RENDER = ROOT / 'scripts/tp/tp_render.gd'
IMAGES = ROOT / 'docs/art/prompts/images.json'
PORTRAITS = ROOT / 'visual/assets/art/portraits'
MAIN = ['你', '瓦妮', '修士', '小柯']


def speakers():
    m = re.search(r'const SPEAKERS\s*:=\s*\[(.*?)\]', RENDER.read_text(encoding='utf-8'), re.S)
    return re.findall(r'"([^"]+)"', m.group(1)) + ['{who}']


def speech_lines(lines, names):
    out = {}
    for key, rows in lines.items():
        if not isinstance(rows, list):
            continue
        for i, raw in enumerate(rows):
            m = re.match(r'^(.+?)：', str(raw))
            if m and m.group(1) in names:
                out[f'{key}#{i}'] = (m.group(1), str(raw))
    return out


def main():
    table = json.loads(TABLE.read_text(encoding='utf-8'))
    people, entries = table['people'], table['lines']
    lines = json.loads(LINES.read_text(encoding='utf-8'))
    current = speech_lines(lines, speakers())
    errors, notes = [], []

    for key, (who, text) in current.items():
        e = entries.get(key)
        if e is None:
            errors.append(f'缺：{key}  {text}')
            continue
        if e['who'] != who:
            errors.append(f'说话人变了：{key}  表里是 {e["who"]}，现在是 {who}')
        if e['text'] != text:
            errors.append(f'原文变了：{key}\n    表里：{e["text"]}\n    现在：{text}')
    for key in entries:
        if key not in current:
            errors.append(f'多余（对白里已没有）：{key}  {entries[key]["text"]}')

    for key, e in entries.items():
        who, mood = e['who'], e['mood']
        if who == '{who}':
            bad = [w for w in MAIN if mood not in people[w]['states']]
            if bad:
                errors.append(f'状态不通用：{key} 的 {mood}，{"、".join(bad)} 没有')
        elif who in people:
            if mood not in people[who]['states']:
                errors.append(f'状态不在清单里：{key}  {who} 没有 {mood}')
        elif mood is not None:
            errors.append(f'{who} 没有立绘，mood 应为 null：{key}')

    images = {i['id'] for i in json.loads(IMAGES.read_text(encoding='utf-8'))['images']}
    for who, p in people.items():
        if p['default'] not in p['states']:
            errors.append(f'{who} 的 default 不在 states 里')
        for st in p['states']:
            iid = f'portrait_{p["id"]}_{st}'
            if iid not in images:
                errors.append(f'清单里没有这张图的提示词：{iid}')
            if not (PORTRAITS / f'{iid}.png').exists():
                notes.append(iid)

    seen = {}
    for key, e in entries.items():
        if e['mood'] is None:
            continue
        who, body = e['text'].split('：', 1)
        for w in (MAIN if who == '{who}' else [who]):
            seen.setdefault((w, body), []).append((key, e['mood']))
    for (who, body), items in seen.items():
        if len({m for _, m in items}) > 1:
            keys = ', '.join(f'{k}={m}' for k, m in items)
            notes.append(f'（{who}的同一句给了不同状态，按原文兜底时会取第一条，只能靠键区分）{keys}')

    for e in errors:
        print('错误：' + e)
    if notes:
        missing = [n for n in notes if n.startswith('portrait_')]
        others = [n for n in notes if not n.startswith('portrait_')]
        if missing:
            print(f'提示：还没交付的立绘 {len(missing)} 张：' + '、'.join(missing))
        for n in others:
            print('提示：' + n)
    print(f'共 {len(current)} 句有说话人的对白，表里 {len(entries)} 条，错误 {len(errors)} 个。')
    sys.exit(1 if errors else 0)


if __name__ == '__main__':
    main()
