import json
from pathlib import Path

d = json.loads(Path(r"C:\Users\mahnyu\AppData\Roaming\Godot\app_userdata\volleyball\jv_inspector_dump.json").read_text(encoding="utf-8"))

targets = ["res://game/main/main.gd", "res://game/player/player.gd", "res://game/net/net.gd"]
seen = set()
for e in d["interesting"]:
    scr = e.get("script", "")
    path = e.get("path", "")
    if scr in targets and scr not in seen:
        seen.add(scr)
        print(f"\n=== {scr} @ {path} ===")
        for p in e.get("props", []):
            print("  ", p)
        print("  SIGNALS:", e.get("signals", []))
    elif "ball" in scr.lower() or path.endswith("/Ball") or "ball.gd" in scr:
        if scr not in seen:
            seen.add(scr)
            print(f"\n=== BALL: {scr} @ {path} ===")
            for p in e.get("props", []):
                print("  ", p)
            print("  SIGNALS:", e.get("signals", []))

print("\n=== ALL UNIQUE res:// SCRIPTS IN DUMP ===")
scripts = sorted({e.get("script", "") for e in d["interesting"] if e.get("script", "")})
for s in scripts:
    print(" ", s)
