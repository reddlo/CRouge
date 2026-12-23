"""Validate asset references and required coverage without importing or editing assets."""
import re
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
assert rows and required
assert not used-rows.keys(), f'清单之外 {used-rows.keys()}'
assert not required-used, f'未引用的 P0 {required-used}'
print(f'素材引用 {len(used)}/{len(rows)}，P0 {len(required)} 全覆盖')
