# eSLIFY: user guide

Version 2.1.2 · macOS 15 or later (Apple Silicon) · Skyrim Mac Toolkit

## 1. What it is for

Light plugins (ESL flag) do not count toward the 254-plugin limit. Flagging a plugin whose own FormIDs fall outside the light range breaks it, so eSLIFY checks each plugin before writing.

## 2. Installation

1. Download the zip (Nexus Mods or GitHub releases) and unzip it.
2. Move `eSLIFY.app` to Applications.

The app is signed and notarized by Apple.

## 3. Loading plugins

- **Add plugins** or **Add a folder**, or drag and drop onto the window. "Open With" also works for `.esp`, `.esm` and `.esl` files.
- A folder only brings in the plugins directly inside it.
- **Clear** empties the list without touching any file.

| Status | Meaning |
| --- | --- |
| eligible | the ESL flag can be set as is |
| to compact | FormIDs need new numbers first |
| impossible | the Details panel gives the reason |
| already ESL | nothing to do |

![What will change](img/plan-en.png)

## 4. Eligibility rules

- Own FormIDs do not go above 0xFFF.
- Below 0x800, a 1.71 header is required.
- No new cell or worldspace.
- If other plugins in the same folder depend on it, it stays eligible and eSLIFY warns you.

## 5. Compacting

Compacting requires **pex**, a free program (GPL-3.0) written by cecell. In **Settings**, click **Install…**: about 2.6 MB from GitHub, checksum verified. Without pex, eSLIFY flags eligible plugins but does not compact.

Select a plugin marked "to compact" to read the plan: moved numbers, dependent plugins, Papyrus scripts, face and voice files, then the flag.

eSLIFY looks for dependents and related files in the plugin's folder. Keep them together (the Data folder).

Compacting is refused in these cases:

- the plugin adds cells or worldspaces, or contains geometry records (NAVM, LAND);
- it has more than 2,048 own records;
- a script computes the FormID while the game runs;
- affected faces or voices are stored in a `.bsa` archive;
- a file with the new name already exists.

SKSE text settings that mention the plugin are listed. eSLIFY does not edit them.

**Before a new game:** a saved game where the mod is already active keeps the old numbers. Its items and quests would be lost.

## 6. Make ESL

**Make ESL (n)** processes every eligible plugin in the list and, when pex is installed, those to compact, not only the selected one. A confirmation sums up the operation.

With **Backup copy (.bak)** on, a copy of each changed file is placed next to it. An existing copy is never overwritten. The **Done** view then lists each step.

![Done view](img/done-en.png)

## 7. History and undo

The **History** switch lists operations. **Undo** restores scripts, file names and original files.

- If a newer operation changed the same files or scripts, undo it first. eSLIFY refuses the older one and tells you which.
- Undo replaces files with their earlier copy, even if you edited them with another tool since.
- Undoing a compaction that changed scripts needs pex.
- Copies are kept in `~/Library/Application Support/eSLIFY/historique`.

![History](img/history-en.png)

## 8. Settings

.bak backup, matte grain (dark theme), highly legible font, text size (100 to 150%), interface size (90 to 150%, ⌥ + / ⌥ − / ⌥ 0), the pex tool and language (French, English, Spanish, Italian). The **Sand** / **Dark** button switches the theme.

![Settings](img/settings-en.png)

## 9. Updates, help, license

eSLIFY looks for a new version on GitHub once a day. It offers to install it and relaunch, remind you later or skip that version. Nothing is installed until you click.

Help: [Skyrim Mac Toolkit Discord](https://discord.gg/jRS4rvynx6) and [GitHub Issues](https://github.com/starbudweiser/eSLIFY/issues). MIT license, no warranty. ♥ [Support the project](https://github.com/sponsors/starbudweiser).
