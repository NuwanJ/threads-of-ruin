# Wheel of Time Terminology Rename Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the game's invented names with the original Wheel of Time (WoT) names in the text, code, scenes and asset paths.

**Architecture:** A one-time Python script renames identifiers, files and references together, so nothing points at an old path. A second, manual pass fixes sentences that a plain word swap gets wrong. A small headless Godot check runs before and after.

**Tech Stack:** Godot 4.5, GDScript, Python 3 standard library, Git.

**Spec:** The mapping table below.

## Name mapping

| Current | New (display) | New (code and files) |
| --- | --- | --- |
| Gnarlhorn | Trolloc | `trolloc` |
| Duskblade / Duskblades | Myrddraal (same in plural) | `myrddraal` |
| Scarlet Binder, Binder | Red Sister (a member of the Red Ajah) | `red_sister` |
| The Ancient Grove, Grove | The Stedding, stedding | `stedding` |
| Ashwarden | Asha'man | `ashaman`, `ASHAMAN` |
| Frostfall | Winternight | `winternight` |
| The Ford | Taren Ferry | `taren_ferry` |
| Corin Hale | Rand al'Thor | `rand` |
| Channelling | Channeling (WoT spelling) | unchanged: `channelling` |

**Already WoT names, no change:** Source, Taint, weave, thread, Fire, Air, Earth, Soldier, Dedicated, shielded.

**Kept on purpose:**

- The game title and the six weave names. They have no direct WoT equivalent.
- `ford_goal`, `FordGoal`, `ford_crossing.png` and similar. They describe the river crossing, not the mission name.
- `silence_source` and `source_silenced_timer`. Players never see them.

## Global Constraints

- This changes names and copy only. Gameplay values, artwork and audio content stay the same.
- Work on the branch `rename-wot-terms`. A push to `main` deploys the game publicly through GitHub Pages.
- Before a public release, get the owner's decision on using WoT names. They belong to the WoT rights holders.
- Prefer Godot 4.5.2. Godot 4.8 also works, but its import adds three settings to 253 `.import` files. Do not commit those changes.
- Keep every `.uid` file and every `uid=` value. `git mv` moves them with their files.

## Review Focus

- **Missing animation folder:** `AnimLoader` silently shows a still image. The check must fail instead (Tasks 1 and 2).
- **Missing sound or music:** `AudioManager` silently plays nothing. The check must fail instead (Tasks 1 and 2).
- **Renamed node with an old `$Path`:** this fails only when the scene runs, so Task 2 runs every scene.
- **Longer names in the interface:** text could be cut off. Task 4 checks this by eye.
- **Grammar after a word swap:** Winternight is a night, not a place. Task 3 fixes the affected sentences.

---

### Task 1: Add the asset check

**Files:**

- Create: `tools/check_assets.gd`, and the `.uid` file that Godot generates for it

**Interfaces:**

- Produces: `godot --headless --path . --script res://tools/check_assets.gd`, which prints `CHECK OK: 15 animations` and exits 0, or prints `CHECK FAILED: [...]` and exits 1

- [ ] **Step 1: Create the branch.** `git status --short` must show nothing, apart from `plan.md` if it is not committed yet.

```bash
git switch -c rename-wot-terms
```

- [ ] **Step 2: Create `tools/check_assets.gd`**

```gdscript
extends SceneTree
# Headless check: AnimLoader and AudioManager hide missing assets, so fail loudly here.

func _initialize() -> void:
 await process_frame
 var bad: Array[String] = []
 var scripts := ""
 for dir in ["res://scripts", "res://scripts/entities", "res://scripts/levels", "res://scripts/ui"]:
  for f in DirAccess.get_files_at(dir):
   if f.ends_with(".gd"):
    scripts += FileAccess.get_file_as_string(dir + "/" + f)
 for dir in ["res://scenes/entities", "res://scenes/levels", "res://scenes/ui"]:
  for f in DirAccess.get_files_at(dir):
   if f.ends_with(".tscn"):
    var scene := load(dir + "/" + f) as PackedScene
    if scene == null or not scene.can_instantiate():
     bad.append(f)
 var re := RegEx.create_from_string('"folder": "(\\w+)"')
 var folders := {}
 for m in re.search_all(scripts):
  folders[m.get_string(1)] = true
 for folder in folders:
  if not root.get_node("AnimLoader")._load_anim_folder(folder, 10.0, true).valid:
   bad.append("animation " + folder)
 re = RegEx.create_from_string('"(res://[^"%]+\\.\\w+)"')
 for m in re.search_all(scripts):
  if not ResourceLoader.exists(m.get_string(1)):
   bad.append(m.get_string(1))
 var audio := root.get_node("AudioManager")
 for sfx in audio.SFX_NAMES:
  if not audio._sfx_cache.has(sfx):
   bad.append("sfx " + sfx)
 re = RegEx.create_from_string('play_sfx\\("(\\w+)"')
 for m in re.search_all(scripts):
  if not m.get_string(1) in audio.SFX_NAMES:
   bad.append("play_sfx " + m.get_string(1))
 print("CHECK FAILED: %s" % [bad] if bad else "CHECK OK: %d animations" % folders.size())
 quit(1 if bad else 0)
```

- [ ] **Step 3: Import, then run the check on the old names**

```bash
godot --headless --path . --import
godot --headless --path . --script res://tools/check_assets.gd
```

Expected: `CHECK OK: 15 animations`. On a first import, font errors can appear before the fonts are ready. Ignore them if the check passes.

- [ ] **Step 4: Prove that the check can fail**

```bash
mv assets/gnarlhorn_walk assets/tmp_walk
godot --headless --path . --script res://tools/check_assets.gd
mv assets/tmp_walk assets/gnarlhorn_walk
```

Expected: `CHECK FAILED: ["animation gnarlhorn_walk"]`

- [ ] **Step 5: Discard import changes and commit**

```bash
git restore -- '*.import'
git add tools plan.md
git commit -m "Add headless asset check and rename plan"
```

### Task 2: Rename identifiers, files and references

**Files:**

- Rename: 14 animation folders, plus the matching sprites, audio, scenes, scripts and their `.import` and `.uid` files
- Modify: the scripts, scenes, asset JSON files and `README.md` that use the old names

**Interfaces:**

- Consumes: the check from Task 1
- Produces: the "code and files" names from the mapping table, for example `res://scenes/entities/red_sister.tscn`, `GameState.red_sister_hits` and `GameState.in_stedding`

- [ ] **Step 1: Save this script outside the repository as `/tmp/rename_wot.py`.** It is used once, so do not commit it.

```python
import hashlib, re, subprocess
from pathlib import Path

# Order matters: longest and plural forms first.
TERMS = [
    ("Level 2 — The Ford", "Level 2 — Taren Ferry"),
    ("Continue to The Ford", "Continue to Taren Ferry"),
    ('"The Ford"', '"Taren Ferry"'),
    ("**The Ford**", "**Taren Ferry**"),
    ("level_2_the_ford", "level_2_taren_ferry"),
    ("bgm_the_ford", "bgm_taren_ferry"),
    ("Level2TheFord", "Level2TarenFerry"),
    ("Gnarlhorn", "Trolloc"), ("gnarlhorn", "trolloc"),
    ("Duskblades", "Myrddraal"), ("duskblades", "myrddraal"),
    ("Duskblade", "Myrddraal"), ("duskblade", "myrddraal"), ("DUSKBLADE", "MYRDDRAAL"),
    ("ScarletBinder", "RedSister"), ("Scarlet Binder", "Red Sister"),
    ("scarlet_binder", "red_sister"), ("Binder", "Red Sister"), ("binder", "red_sister"),
    ("AncientGrove", "Stedding"), ("Ancient Grove", "Stedding"),
    ("ANCIENT GROVE", "STEDDING"), ("ancient_grove", "stedding"),
    ("Grove", "Stedding"), ("grove", "stedding"),
    ("AshwardenButton", "AshamanButton"), ("Ashwarden", "Asha'man"),
    ("ashwarden", "ashaman"), ("ASHWARDEN", "ASHAMAN"),
    ("Frostfall", "Winternight"), ("frostfall", "winternight"),
    ("Corin Hale", "Rand al'Thor"), ("Corin", "Rand"), ("corin", "rand"),
]
TEXT = {".gd", ".tscn", ".tres", ".json", ".import", ".md", ".gdshader", ".godot"}


def rename(s):
    for old, new in TERMS:
        s = s.replace(old, new)
    return s


def fix_import_hash(s):
    # Godot names cached files <file>-<md5 of res:// source path>.
    src = re.search(r'source_file="(.+?)"', s).group(1)
    return re.sub(r"-[0-9a-f]{32}\.", f"-{hashlib.md5(src.encode()).hexdigest()}.", s)


files = subprocess.check_output(["git", "ls-files", "-z"], text=True).split("\0")[:-1]
for name in files:
    path = Path(name)
    if name in ("plan.md", "LICENSES.txt"):
        continue
    if path.suffix in TEXT:
        old = path.read_bytes().decode()
        new = rename(old)
        if new != old:
            if path.suffix == ".import":
                new = fix_import_hash(new)
            path.write_bytes(new.encode())
    target = Path(rename(name))
    if target != path:
        assert not target.exists(), target
        target.parent.mkdir(parents=True, exist_ok=True)
        subprocess.check_call(["git", "mv", name, str(target)])
```

- [ ] **Step 2: Run it once from the repository root**

```bash
python3 /tmp/rename_wot.py
```

- [ ] **Step 3: Confirm that no old names remain.** Both commands must print nothing.

```bash
git grep -niIE 'gnarlhorn|duskblade|binder|grove|ashwarden|frostfall|corin|the_?ford' -- ':!LICENSES.txt' ':!plan.md'
git ls-files | grep -iE 'gnarlhorn|duskblade|binder|grove|ashwarden|frostfall|corin|the_ford'
```

- [ ] **Step 4: Commit before importing.** This keeps changes made by Godot out of the commit.

```bash
git add -A
git commit -m "Rename game terms to Wheel of Time names"
```

- [ ] **Step 5: Import and check**

```bash
godot --headless --path . --import
godot --headless --path . --script res://tools/check_assets.gd
```

Expected: `CHECK OK: 15 animations`

- [ ] **Step 6: Run the title screen and all levels at the same time**

```bash
logs=$(mktemp -d)
for scene in ui/title_screen levels/level_1_winternight levels/level_2_taren_ferry levels/level_3_stedding; do
  godot --headless --path . --quit-after 200 "res://scenes/$scene.tscn" > "$logs/$(basename "$scene").log" 2>&1 &
done
wait
grep -E 'ERROR|Invalid' "$logs"/*.log
```

Expected: at most `resources still in use at exit`, which is harmless here. Fix any other error before you continue.

- [ ] **Step 7: Discard import changes**

```bash
git restore -- '*.import'
git status --short
```

Expected: no output.

### Task 3: Fix the wording

**Files:**

- Modify: `scenes/ui/title_screen.tscn`, `scenes/ui/hud.tscn`, `scripts/ui/title_screen.gd`, `scripts/levels/base_level.gd`, `scripts/levels/level_2_taren_ferry.gd`, `scripts/levels/level_3_stedding.gd`, `scripts/entities/player.gd`, `scripts/entities/red_sister.gd`, `README.md`

**Interfaces:**

- Consumes: the renamed files from Task 2
- Produces: final player-facing text, with no change to identifiers

- [ ] **Step 1: Make these replacements**

| File | Find | Replace with |
| --- | --- | --- |
| `title_screen.tscn` | `forest and river to reach the ford while evading or slaying the Myrddraal and its linked` | `forest and the River Taren while evading or slaying the Myrddraal and their linked` |
| `level_2_taren_ferry.gd` | `reach the ford on the far bank of the river.` | `reach the far bank of the River Taren.` |
| `level_2_taren_ferry.gd` | `crosses the shallow ford into the far bank` | `crosses the shallows of the Taren to the far bank` |
| `level_2_taren_ferry.gd` | `The Ford Crossed` | `The Taren Crossed` |
| `level_2_taren_ferry.gd` | `Ford East:` | `Far Bank East:` |
| `base_level.gd` (2 places) | `Dawn breaks over Winternight.` | `Dawn breaks over Emond's Field.` |
| `red_sister.gd`, `level_3_stedding.gd` | `Red Sister Strikes:` | `Times Shielded:` |
| `title_screen.tscn`, `player.gd`, `red_sister.gd`, `level_3_stedding.gd` | `the Stedding` | `the stedding` |
| `hud.tscn` | `Step inside the Stedding` | `Step inside the stedding` |
| `title_screen.gd` | `Toggle Channelling` | `Toggle Channeling` |
| `README.md` | `channelling` | `channeling` |

Keep the capital S in titles and buttons: `The Stedding`, `Edge of the Stedding` and `Enter the Stedding (Refuge)`.

- [ ] **Step 2: Confirm that the old wording is gone.** This must print nothing.

```bash
git grep -nE 'the ford|shallow ford|The Ford|Ford East|over Winternight|Red Sister Strikes|inside the Stedding|Toggle Channelling' -- scenes scripts README.md
```

- [ ] **Step 3: Repeat Task 2, steps 5 to 7.** Expect the same results, but `git status --short` now lists only the files from this task.

- [ ] **Step 4: Commit**

```bash
git add scenes scripts README.md
git commit -m "Adjust wording for Wheel of Time names"
```

### Task 4: Play test and web export

**Files:** none, unless a problem is found

- [ ] **Step 1: Play the game with `godot --path .`** and check that:
  - The `Asha'man (Hard)` button and all three mission cards show their full text.
  - Rand, Trollocs, Myrddraal and the Red Sister are animated, not still images.
  - Each mission has music, and being shielded by the Red Sister plays a sound.
  - Killing a Myrddraal in mission 2 also kills its linked Trollocs.
  - In mission 3, both choices at the edge of the stedding work.

- [ ] **Step 2: Export the web version**

```bash
make export
git restore -- '*.import'
```

Expected: `Done.` This needs the web export templates from `make install`.

- [ ] **Step 3: Ask the owner before merging or pushing to `main`.** That push publishes the new names.

## Open decision

The Refuge ending says the Source is "gone from him forever". In WoT, a stedding blocks the Source only while the channeler is inside. This plan keeps the line because changing it alters the story, not a name. Suggested replacement: `yet the Source stays beyond his reach for as long as he remains`.

## Undo

Before merging, switch back to `main` and leave the branch unmerged. Do not reverse the script: `rand` also appears in Godot function names such as `randf`.
