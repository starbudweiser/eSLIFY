<p align="center"><img src="assets/icon.png" width="128" alt="eSLIFY"></p>

# eSLIFY

[![Listed on OpenMacApps](https://openmacapps.com/badge.svg)](https://openmacapps.com/apps/eslify/) [![Latest release](https://img.shields.io/github/v/release/starbudweiser/eSLIFY)](https://github.com/starbudweiser/eSLIFY/releases/latest) [![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**Flags Skyrim plugins as ESL (light master) — only after checking that it is safe.**

🇬🇧 English · 🇫🇷 [Français](#français)

## About

eSLIFY flags Skyrim plugins as ESL (light master) after checking that their FormIDs fit the light range. By Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser. Provided as is, without warranty of any kind. See **About eSLIFY** in the app menu.

🍏 **Native Mac app written in Swift, signed and notarized by Apple.**

Light plugins (ESL-flagged) don't count toward the 254-plugin limit. But flagging a plugin whose own FormIDs don't fit the light range breaks it. eSLIFY checks each plugin first (own FormIDs within 0x800–0xFFF, header version) and only flags the eligible ones, with a backup.

## Features

- Add plugins or whole folders (drag and drop supported).
- For each plugin: status (eligible, not eligible, already ESL), number of new records, range of own FormIDs.
- Clear reason when a plugin is not eligible as is.
- Compacts the FormIDs of a plugin that is not eligible, then flags it: dependent plugins, face and voice files and Papyrus scripts are updated too (scripts with the optional pex tool).
- Shows what will change before writing, and undoes any operation from History.
- One button flags every eligible plugin in the list, and compacts the others when pex is installed.
- Optional **.bak backup** of each file before modification.
- Highly legible font option (Atkinson Hyperlegible Next), text size and interface size settings.
- Interface in **English, French, Italian and Spanish** (follows your Mac's language; can be changed in the app).

### What's new in 2.1.0

- eSLIFY now compacts FormIDs itself. A plugin whose own FormIDs are too high becomes a light plugin without a trip through xEdit.
- Plugins that depend on it are updated too, along with face and voice files named after a FormID.
- Papyrus scripts that ask for a FormID by number (GetFormFromFile) are fixed by [pex](https://github.com/cecell/skqe-papyrus-tools), an optional free tool (GPL-3.0) that is downloaded only when you click. Without pex, eSLIFY still flags eligible plugins but does not compact.
- Before writing anything, the app shows what will change. The History view undoes any operation afterwards, byte for byte.

### What's new in 1.3.0

- Signed with a Developer ID and notarized by Apple: macOS now opens the app without a security warning.
- Rewritten as a native Swift app (no more Python/PyInstaller bundle, which antivirus scanners tend to flag). Same checks, same messages, same look.
- The first letter of the app's name now uses the colour of its logo everywhere it appears.
- Version number aligned across the Skyrim Mac Toolkit.

### Screenshots

![What will change before compacting a plugin](docs/screenshots/02_check.png)
*What will change before compacting a plugin (sample plugins)*

## Install

**[Download the latest notarized release](https://github.com/starbudweiser/eSLIFY/releases/latest)** · requires **macOS 15 Sequoia** or later on Apple Silicon.

### Requirements

A Mac with **Apple Silicon** (M1 or later), **macOS 15 Sequoia** or later. Native Mac app written in Swift and notarized by Apple: no Python, no Wine, no virtual machine needed.

### Installation

1. Download the zip from Nexus Mods (or from the GitHub releases) and unzip it.
2. Move **eSLIFY.app** to your **Applications** folder.

### How to use

1. Click **Add plugins** or **Add a folder** (or drop files on the window).
2. Read the status of each plugin; select one to see the detailed reason.
3. Keep **Backup copy (.bak)** on and click **Make ESL (n)**.

### Updates

The app checks once a day whether a newer release exists on GitHub and offers to install it and relaunch, remind you later or skip that version. Nothing is downloaded or installed until you click. The full history is in [CHANGELOG.md](CHANGELOG.md).

## Build

Requires Xcode (Swift 6). From the repository folder:

```bash
./build_app.sh
```

## Languages

English, French, Spanish and Italian. The app follows your Mac's preferred language automatically (English if it is none of these four).

## Support

💬 Help and community: [Skyrim Mac Toolkit Discord](https://discord.gg/jRS4rvynx6) · bug reports: [GitHub Issues](https://github.com/starbudweiser/eSLIFY/issues).

♥ eSLIFY is free. If it helps you, you can [support the project](https://github.com/sponsors/starbudweiser).

### FAQ

**A plugin is "to compact".**  
Its own FormIDs are too high. eSLIFY can compact them: install pex in Settings, select the plugin, read what will change, then click **Make ESL**. Do it before starting a new game, because a save where the mod is already active keeps the old numbers.

**A plugin is "impossible".**  
It adds new cells or worldspaces, has more than 2048 records of its own, or holds geometry records (NAVM, LAND). The reason is shown in the Details panel.

## License

Released under the **MIT License**: free to use, modify and share. Part of the **Skyrim Mac Toolkit**, a set of modding tools built for Skyrim players on Mac. See [LICENSE](LICENSE). The optional pex tool is a separate program by cecell under GPL-3.0 ([source and license](https://github.com/cecell/skqe-papyrus-tools)); eSLIFY only runs it and contains none of its code.

---

## Français

**Marque les plugins Skyrim comme ESL (light master) — seulement après avoir vérifié que c'est sans risque.**

🍏 *Appli Mac native écrite en Swift, signée et notarisée par Apple.*

💬 Aide et communauté : [Discord du Skyrim Mac Toolkit](https://discord.gg/jRS4rvynx6)

♥ eSLIFY est gratuit. S'il vous rend service, vous pouvez [soutenir le projet](https://github.com/sponsors/starbudweiser).

### À quoi ça sert

Les plugins légers (drapeau ESL) ne comptent pas dans la limite de 254 plugins. Mais marquer un plugin dont les FormID propres sortent de la plage légère le casse. eSLIFY vérifie d'abord chaque plugin (FormID propres entre 0x800 et 0xFFF, version d'en-tête) et ne marque que les plugins éligibles, avec une sauvegarde.

### Fonctions

- Ajoutez des plugins ou des dossiers entiers (glisser-déposer accepté).
- Pour chaque plugin : statut (éligible, non éligible, déjà ESL), nombre de nouveaux enregistrements, plage des FormID propres.
- Raison claire quand un plugin n'est pas éligible tel quel.
- Compacte les FormID d'un plugin non éligible, puis le marque : plugins dépendants, fichiers de visage et de voix et scripts Papyrus sont mis à jour aussi (les scripts avec l'outil facultatif pex).
- Montre ce qui va changer avant d'écrire, et défait n'importe quelle opération depuis l'Historique.
- Un seul bouton marque tous les plugins éligibles de la liste, et compacte les autres quand pex est installé.
- **Sauvegarde .bak** facultative de chaque fichier avant modification.
- Option de police très lisible (Atkinson Hyperlegible Next), réglages de la taille du texte et de l'interface.
- Interface en **français, anglais, italien et espagnol** (suit la langue du Mac ; modifiable dans l'appli).

### Nouveautés de la 2.1.0

- eSLIFY compacte maintenant les FormID lui-même. Un plugin dont les FormID propres sont trop élevés devient un plugin léger sans passer par xEdit.
- Les plugins qui en dépendent sont mis à jour aussi, comme les fichiers de visage et de voix nommés d'après un FormID.
- Les scripts Papyrus qui demandent un FormID par son numéro (GetFormFromFile) sont corrigés par [pex](https://github.com/cecell/skqe-papyrus-tools), un outil libre et facultatif (GPL-3.0), téléchargé seulement quand vous cliquez. Sans pex, eSLIFY marque toujours les plugins éligibles, mais ne compacte pas.
- Avant d'écrire quoi que ce soit, l'appli montre ce qui va changer. L'Historique défait ensuite n'importe quelle opération, à l'octet près.

### Nouveautés de la 1.3.0

- Signée avec un certificat Developer ID et notarisée par Apple : macOS ouvre désormais l'appli sans avertissement de sécurité.
- Réécrite en Swift natif (plus de paquet Python/PyInstaller, souvent signalé par les antivirus). Mêmes vérifications, mêmes messages, même aspect.
- La première lettre du nom de l'appli prend la couleur de son logo partout où il est écrit.
- Numéro de version commun à tout le Skyrim Mac Toolkit.

### Mises à jour

L'appli vérifie une fois par jour si une version plus récente existe sur GitHub et propose de l'installer puis de relancer, de rappeler plus tard ou d'ignorer cette version. Rien n'est téléchargé ni installé sans votre clic. L'historique complet est dans [CHANGELOG.md](CHANGELOG.md).

### Captures d'écran

![Ce qui va changer avant de compacter un plugin](docs/screenshots/02_check_fr.png)
*Ce qui va changer avant de compacter un plugin (plugins d'exemple)*

### Configuration requise

Un Mac **Apple Silicon** (M1 ou plus récent), **macOS 15 Sequoia** ou plus récent. Appli Mac native écrite en Swift et notarisée par Apple : ni Python, ni Wine, ni machine virtuelle.

### Installation

1. Téléchargez le zip sur Nexus Mods (ou dans les releases GitHub) et décompressez-le.
2. Placez **eSLIFY.app** dans votre dossier **Applications**.

### Utilisation

1. Cliquez sur **Ajouter des plugins** ou **Ajouter un dossier** (ou déposez les fichiers sur la fenêtre).
2. Lisez le statut de chaque plugin ; sélectionnez-en un pour voir la raison détaillée.
3. Laissez **Copie de sauvegarde (.bak)** activée et cliquez sur **Passer en ESL (n)**.

### Questions fréquentes

**Un plugin est « à compacter ».**  
Ses FormID propres sont trop élevés. eSLIFY peut les compacter : installez pex dans les Réglages, choisissez le plugin, lisez ce qui va changer, puis cliquez sur **Passer en ESL**. Faites-le avant une nouvelle partie, car une sauvegarde où le mod est déjà actif garde les anciens numéros.

**Un plugin est « impossible ».**  
Il ajoute des cellules ou des worldspaces, a plus de 2048 enregistrements propres, ou contient des enregistrements de géométrie (NAVM, LAND). La raison s'affiche dans le panneau Détails.

### Compiler depuis les sources

Nécessite Xcode (Swift 6). Depuis le dossier du dépôt :

```bash
./build_app.sh
```

### Licence

Publié sous **licence MIT** : libre d'utilisation, de modification et de partage. Fait partie du **Skyrim Mac Toolkit**, un ensemble d'outils de modding pensés pour les joueurs de Skyrim sur Mac. L'outil facultatif pex est un programme séparé, écrit par cecell sous GPL-3.0 ([sources et licence](https://github.com/cecell/skqe-papyrus-tools)) : eSLIFY se contente de le lancer et n'en contient aucune ligne.
