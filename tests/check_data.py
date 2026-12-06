"""Check imported world data. This does not execute Godot scripts."""
import json
from pathlib import Path
w=json.loads((Path(__file__).parent.parent/'assets/world.json').read_text())
assert len(w['nations']) == 176
assert len(w['sectors']) == 1276
assert len(w['places']) == 1263
for i,s in enumerate(w['sectors']):
    assert s['id']==i and 0<=s['nation']<len(w['nations'])
    assert s['polys'] and all(len(p)>=3 for p in s['polys'])
    assert all(0<=a<len(w['sectors']) for a in s['adj'])
assert sum(s['iso']=='CAN' for s in w['sectors'])>1
print('PASS: counts, sector IDs, ownership references, polygon lengths, adjacency references, tutorial territory availability')
