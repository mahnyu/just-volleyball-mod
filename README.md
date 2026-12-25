# Just Volleyball Mods

Personal mod scripts and tooling for *Just Volleyball* (Godot).

## Local paths

- Game install: `E:\Games\steamapps\common\just volleyball`
- Decompiled project (gitignored): `decompiled/`
- GDRE Tools (gitignored): `tools/gdre_tools/`
- Mod scripts (tracked): `mods/`

## Game build & findings

- **Install path:** `E:\Games\steamapps\common\just volleyball`
- **Engine:** Godot 4.7.1, PCK format version 4 (`volleyball.pck`, ~207 MB)
- **PCK SHA256:** `A41D15091196FE3CA73CDD326AFE62B3CAFFB3FB693F04C6058B82C92442B62E`
- **Encryption:** `volleyball.pck` is encrypted, so GDRE Tools (`v2.7.4`) cannot unpack/decompile it without the key.
- **Modding path:** Godot's built-in `override.cfg` lets you load external `.gd` mod scripts as autoloads next to `volleyball.exe` without decrypting or touching `volleyball.pck` (the same mechanism used by `mxjjk/JustVolleyball-Tactics`).

## Re-run decompile (if you ever have an unencrypted PCK or key)

```powershell
.\tools\gdre_tools\gdre_tools.exe --headless --recover="E:\Games\steamapps\common\just volleyball\volleyball.pck" --output=".\decompiled"
```

Note: Game assets and decompiled source are gitignored so only mod scripts and notes are pushed to GitHub.
