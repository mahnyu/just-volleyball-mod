# Just Volleyball Mods

Personal mod scripts and tooling for *Just Volleyball* (Godot).

## Local paths

- Game install: `E:\Games\steamapps\common\just volleyball`
- Decompiled project (gitignored): `decompiled/`
- GDRE Tools (gitignored): `tools/gdre_tools/`
- Mod scripts (tracked): `mods/`

## Re-run decompile

```powershell
.\tools\gdre_tools\gdre_tools.exe --headless --recover="E:\Games\steamapps\common\just volleyball\volleyball.pck" --output=".\decompiled"
```

Note: Game assets and decompiled source are gitignored so only mod scripts and notes are pushed to GitHub.
