import json
import sys
from pathlib import Path

dump_path = Path(r"C:\Users\mahnyu\AppData\Roaming\Godot\app_userdata\volleyball\jv_inspector_dump.json")
if len(sys.argv) > 1:
    dump_path = Path(sys.argv[1])

d = json.loads(dump_path.read_text(encoding="utf-8"))
print(f"SCENE: {d['scene']}  INTERESTING: {len(d['interesting'])}")
print("=" * 72)

seen_scripts = set()
for e in d["interesting"]:
    scr = e.get("script", "")
    path = e.get("path", "")
    cls = e.get("class", "")
    props = e.get("props", [])
    sigs = e.get("signals", [])
    if not scr and not props and not sigs:
        continue
    low = (path + " " + scr).lower()
    if any(skip in low for skip in ["/mesh", "/anim", "/sound", "/audio", "/material", "/sprite", "/collision", "label", "button", "icon", "shadow", "particles"]):
        continue
    key = (cls, scr)
    if key in seen_scripts and len(props) > 0:
        continue
    seen_scripts.add(key)
    print(f"[{cls}] {path}")
    if scr:
        print(f"  script: {scr}")
    if e.get("groups"):
        print(f"  groups: {e['groups']}")
    if props:
        print(f"  props ({len(props)}): " + ", ".join(props[:30]))
        if len(props) > 30:
            print(f"    ... +{len(props) - 30} more")
    if sigs:
        print(f"  signals ({len(sigs)}): " + ", ".join(sigs[:20]))
