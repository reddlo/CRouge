"""Validate asset references and required coverage without importing or editing assets."""
import re
import json
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
manifest = (root/'docs/art/asset-list.md').read_text(encoding='utf8')
rows = {m[1]: m[0] for m in re.finditer(r'^\| `(\w+)` \|.*$', manifest, re.M)}
required = {key for key,row in rows.items() if '| P0 |' in row}
used = set()
for path in (root/'visual').glob('*.gd'):
    source = path.read_text(encoding='utf8')
    used.update(re.findall(r'"((?:(?:portrait|scene|ui|icon|sfx|amb|mus)_\w+|title_bg))"',source))
    used.update(re.findall(r'(?:\.cue(?:\.bind)?\(|\.delayed_cue\(layer,|\.image\("\w+",|ornament\(\w+,)"(\w+)"',source))
table = json.loads((root/'data/visual/portrait_moods.json').read_text(encoding='utf8'))
for person in table['people'].values():
    for state in person['states']:
        used.add(table['file_pattern'].format(id=person['id'],state=state))
assert rows and required
scenes = {p.stem for p in (root/'visual/assets/art/scenes').glob('*.png')}
assert scenes == {p.stem for p in (root/'visual/flow').glob('*.png')}
print('流向图',len(scenes))
for key in ['scene_end_held','scene_end_sail','scene_campfire_rock_empty']:
    assert key in used and '| P1 | — |' in rows[key]
    assert (root/'visual/assets/art/scenes'/f'{key}.png').is_file(), key
assert 'scene_ditch' in used and '| P1 | `scene_road` |' in rows['scene_ditch']
assert not used-rows.keys(), f'清单之外 {used-rows.keys()}'
assert not required-used, f'未引用的 P0 {required-used}'
print(f'素材引用 {len(used)}/{len(rows)}，P0 {len(required)} 全覆盖')


def fallback_ids(copy):
    # Read the staged copy, since art can arrive in the workspace during a build.
    missing = {"P0": [], "P1": []}
    checked = set()
    for section in manifest.split("### ")[1:]:
        folder = re.search(r"`(visual/assets/(?:art|audio)/\w+)`", section.splitlines()[0])
        if not folder:
            continue
        directory = copy / folder[1]
        extensions = ('.webp','.png','.jpg') if '/art/' in folder[1] else ('.ogg','.wav','.mp3')
        for asset in re.findall(r'^\| `(\w+)` \|', section, re.M):
            checked.add(asset)
            priority = 'P0' if asset in required else 'P1'
            # amb_inn falls back to amb_wind unless its WAV exists.
            candidates = ('.wav',) if asset == 'amb_inn' else extensions
            if not any((directory/(asset+ext)).is_file() for ext in candidates):
                missing[priority].append(asset)
    if checked != set(rows):
        raise ValueError(f'未核对素材路径 {set(rows)-checked}')
    return missing


if len(sys.argv) == 3:
    report = fallback_ids(Path(sys.argv[1]))
    Path(sys.argv[2]).write_text(json.dumps(report, indent=2)+'\n', encoding='utf8')
    for priority, ids in report.items():
        print(f'{priority} fallback ({len(ids)}): {", ".join(ids) or "none"}')
