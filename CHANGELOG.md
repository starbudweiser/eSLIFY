# Changelog — eSLIFY

Notes de version / release notes (EN + FR). Translations in IT and ES: see the Nexus Mods page.

## Non publié

**English**

- History: an operation can no longer be undone while a newer one has changed the same files or scripts (for example two compacted masters sharing a dependent plugin). Undo the newer one first; otherwise its changes were lost.

**Français**

- Historique : une opération ne peut plus être annulée tant qu'une plus récente a modifié les mêmes fichiers ou scripts (par exemple deux maîtres compactés qui partagent un plugin dépendant). Annulez d'abord la plus récente ; sinon son travail était perdu.

## 2.1.2

**English**

- After an operation, the Done view lists each step that was carried out: FormIDs renumbered, dependent plugins, scripts fixed by pex, faces and voice files, ESL flag, check, and where the original copies are.
- About eSLIFY now has a "Support the project" link, and credits the legible font and the pex tool.

**Français**

- Après une opération, la vue Fait liste chaque étape accomplie : FormID renumérotés, plugins dépendants, scripts corrigés par pex, visages et voix, drapeau ESL, vérification, et l'endroit où sont les copies d'origine.
- « À propos d'eSLIFY » a maintenant un lien « Soutenir le projet », et cite la police très lisible et l'outil pex.

## 2.1.1

**English**

- New "Highly legible font" setting (Atkinson Hyperlegible Next), with a text size choice right below it: 100, 115, 130 or 150 %.
- New interface size setting (90 to 150 %): the whole window grows or shrinks at once. Shortcuts ⌥ + / ⌥ − / ⌥ 0, also in the View menu.

**Français**

- Nouveau réglage « Police très lisible » (Atkinson Hyperlegible Next), avec juste dessous le choix de la taille du texte : 100, 115, 130 ou 150 %.
- Nouveau réglage de la taille de l'interface (90 à 150 %) : toute la fenêtre grandit ou rétrécit d'un bloc. Raccourcis ⌥ + / ⌥ − / ⌥ 0, aussi dans le menu Présentation.

## 2.1.0

**English**

- eSLIFY now compacts FormIDs itself. A plugin whose own FormIDs are too high becomes a light plugin without a trip through xEdit.
- Plugins that depend on it are updated too, along with face and voice files named after a FormID.
- Papyrus scripts that ask for a FormID by number (GetFormFromFile) are fixed by pex, an optional free tool (GPL-3.0) that is downloaded only when you click. Without pex, eSLIFY still flags eligible plugins but does not compact.
- Before writing anything, the app shows what will change. The History view undoes any operation afterwards, byte for byte.
- New three-panel layout.

**Français**

- eSLIFY compacte maintenant les FormID lui-même. Un plugin dont les FormID propres sont trop élevés devient un plugin léger sans passer par xEdit.
- Les plugins qui en dépendent sont mis à jour aussi, comme les fichiers de visage et de voix nommés d'après un FormID.
- Les scripts Papyrus qui demandent un FormID par son numéro (GetFormFromFile) sont corrigés par pex, un outil libre et facultatif (GPL-3.0), téléchargé seulement quand vous cliquez. Sans pex, eSLIFY marque toujours les plugins éligibles, mais ne compacte pas.
- Avant d'écrire quoi que ce soit, l'appli montre ce qui va changer. L'Historique défait ensuite n'importe quelle opération, à l'octet près.
- Nouvelle présentation en trois panneaux.

## 2.0.0

**English**

- Version number aligned across the Skyrim Mac Toolkit: every app of the kit is now a native Swift app, at version 2.0.0.

**Français**

- Numéro de version commun à tout le Skyrim Mac Toolkit : toutes les applis du kit sont désormais des applis Swift natives, en version 2.0.0.

## 1.3.1

**English**

- The standard buttons of dialogs (Yes/No, Cancel) now follow the app's language instead of staying in English.

**Français**

- Les boutons standard des dialogues (Oui/Non, Annuler) suivent maintenant la langue de l'appli au lieu de rester en anglais.

## 1.3.0

**English**

- Signed with a Developer ID and notarized by Apple: macOS now opens the app without a security warning.
- Rewritten as a native Swift app (no more Python/PyInstaller bundle, which antivirus scanners tend to flag). Same checks, same messages, same look.
- The first letter of the app's name now uses the colour of its logo everywhere it appears.
- Version number aligned across the Skyrim Mac Toolkit.

**Français**

- Signée avec un certificat Developer ID et notarisée par Apple : macOS ouvre désormais l'appli sans avertissement de sécurité.
- Réécrite en Swift natif (plus de paquet Python/PyInstaller, souvent signalé par les antivirus). Mêmes vérifications, mêmes messages, même aspect.
- La première lettre du nom de l'appli prend la couleur de son logo partout où il est écrit.
- Numéro de version commun à tout le Skyrim Mac Toolkit.

<!-- gen_changelogs : entrées ci-dessous conservées -->

## 1.0.0

First public release. / Première version publique.
