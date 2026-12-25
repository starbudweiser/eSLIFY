"""eSLIFY, document « Guide » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Vérifier, compacter et marquer vos plugins, puis revenir en arrière au besoin.",
         "Check, compact and flag your plugins, and go back if needed."))
d.toc()

P1 = ("Démarrer", "Getting started")
d.opener("1", P1, ("Installer eSLIFY et charger des plugins.", "Install eSLIFY and load plugins."), "start.jpg", P1)
d.add(title(P1, ("Installation et liste", "Installation and list")) +
      steps([("Téléchargez le zip (Nexus Mods ou releases GitHub), décompressez-le et placez <b>eSLIFY.app</b> dans Applications. Il faut macOS 15 et un Mac Apple Silicon.",
              "Download the zip (Nexus Mods or GitHub releases), unzip it and move <b>eSLIFY.app</b> to Applications. macOS 15 and an Apple Silicon Mac are required."),
             ("Cliquez sur <b>Ajouter des plugins</b> ou <b>Ajouter un dossier</b>, ou déposez les fichiers sur la fenêtre. Un dossier n'apporte que les plugins situés directement dedans.",
              "Click <b>Add plugins</b> or <b>Add a folder</b>, or drop files on the window. A folder only brings in the plugins directly inside it."),
             ("<b>Vider</b> retire tout de la liste sans toucher aux fichiers.",
              "<b>Clear</b> empties the list without touching any file.")]) +
      h3(("Les quatre statuts", "The four statuses")) +
      table((["Statut", "Sens"], ["Status", "Meaning"]),
            [(["éligible", "le drapeau ESL peut être posé tel quel"], ["eligible", "the ESL flag can be set as is"]),
             (["à compacter", "les FormID doivent d'abord être renumérotés"], ["to compact", "FormIDs need new numbers first"]),
             (["impossible", "la raison est dans le panneau Détails"], ["impossible", "the Details panel gives the reason"]),
             (["déjà ESL", "rien à faire"], ["already ESL", "nothing to do"])]),
      P1)

P2 = ("Vérifier", "Checking")
d.opener("2", P2, ("Ce qu'eSLIFY regarde avant d'écrire.", "What eSLIFY looks at before writing."), "why.jpg", P2, right=True)
d.add(title(P2, ("Les règles d'éligibilité", "Eligibility rules")) +
      bullets([("Les FormID propres ne dépassent pas 0xFFF.", "Own FormIDs do not go above 0xFFF."),
               ("Sous 0x800, il faut un en-tête 1.71.", "Below 0x800, a 1.71 header is required."),
               ("Aucune nouvelle cellule ni nouveau worldspace.", "No new cell or worldspace."),
               ("Si d'autres plugins du même dossier en dépendent, il reste éligible et eSLIFY vous prévient.", "If other plugins in the same folder depend on it, it stays eligible and eSLIFY warns you.")]) +
      shot("impossible", ("Un plugin qui ajoute des cellules : la raison est écrite au centre et dans Détails.",
                          "A plugin that adds cells: the reason is shown in the middle and in Details."), width="92%"),
      P2)

P3 = ("Compacter", "Compacting")
d.opener("3", P3, ("Renuméroter les FormID sans passer par xEdit.", "Renumber FormIDs without xEdit."), "compact.jpg", P3)
d.add(title(P3, ("Installer pex, puis lire le plan", "Install pex, then read the plan")) +
      text("Le compactage demande <b>pex</b>, un programme libre et séparé. Ouvrez <b>Réglages</b> et cliquez sur <b>Installer…</b> (environ 2,6 Mo, depuis GitHub, empreinte vérifiée). Choisissez ensuite le plugin : le panneau central montre ce qui va changer.",
           "Compacting requires <b>pex</b>, a free separate program. Open <b>Settings</b> and click <b>Install…</b> (about 2.6 MB, from GitHub, checksum verified). Then select the plugin: the middle panel shows what will change.", tags=True) +
      shot("plan", ("Numéros déplacés, plugins dépendants, scripts, visages et voix, puis le drapeau.",
                    "Moved numbers, dependent plugins, scripts, faces and voices, then the flag.")),
      P3)
d.add(title(P3, ("Refus et précautions", "Refusals and cautions")) +
      h3(("Le compactage est refusé si", "Compacting is refused when")) +
      bullets([("le plugin ajoute des cellules ou des worldspaces, ou contient des géométries (NAVM, LAND) ;", "the plugin adds cells or worldspaces, or contains geometry records (NAVM, LAND);"),
               ("il a plus de 2 048 enregistrements propres ;", "it has more than 2,048 own records;"),
               ("un script calcule le FormID pendant le jeu ;", "a script computes the FormID while the game runs;"),
               ("des visages ou des voix concernés sont rangés dans une archive .bsa, ou un fichier au nouveau nom existe déjà.", "affected faces or voices are stored in a .bsa archive, or a file with the new name already exists.")]) +
      note(("<b>Avant une nouvelle partie.</b> Une sauvegarde de jeu où le mod est déjà actif garde les anciens numéros : ses objets et ses quêtes seraient perdus.",
            "<b>Before a new game.</b> A saved game where the mod is already active keeps the old numbers: its items and quests would be lost.")) +
      note(("Les réglages SKSE en texte (fichiers ini, json, toml, yaml) qui citent le plugin sont listés sous « Réglages SKSE à vérifier ». eSLIFY ne les modifie pas.",
            "SKSE text settings (ini, json, toml, yaml files) that mention the plugin are listed under “SKSE settings to check”. eSLIFY does not edit them.")),
      P3)

P4 = ("Passer en ESL", "Make ESL")
d.chapter("4", P4)
d.add(title(P4, ("Le bouton principal", "The main button")) +
      text(["<b>Passer en ESL (n)</b> traite tous les plugins éligibles de la liste et, si pex est installé, ceux à compacter, pas seulement le plugin sélectionné. Une confirmation résume ce qui va se passer.",
            "Avec <b>Copie de sauvegarde (.bak)</b> activée, une copie de chaque fichier modifié est posée à côté de lui. Une copie existante n'est jamais écrasée."],
           ["<b>Make ESL (n)</b> processes every eligible plugin in the list and, when pex is installed, those to compact, not only the selected one. A confirmation sums up what will happen.",
            "With <b>Backup copy (.bak)</b> on, a copy of each changed file is placed next to it. An existing copy is never overwritten."], tags=True) +
      shot("done", ("La vue Fait liste chaque étape accomplie.", "The Done view lists each step that was carried out.")),
      P4)

P5 = ("Revenir en arrière", "Going back")
d.opener("5", P5, ("L'Historique et l'annulation.", "History and undo."), "undo.jpg", P5)
d.add(title(P5, ("L'Historique", "History")) +
      text(["La bascule <b>Historique</b> liste les opérations. <b>Annuler</b> remet les scripts, les noms de fichiers et les fichiers d'origine.",
            "Si une opération plus récente a modifié les mêmes fichiers ou scripts, annulez-la d'abord : eSLIFY refuse l'autre et vous dit laquelle. L'annulation remplace les fichiers par leur copie d'avant, y compris si vous les avez modifiés entre-temps avec un autre outil."],
           ["The <b>History</b> switch lists operations. <b>Undo</b> restores scripts, file names and original files.",
            "If a newer operation changed the same files or scripts, undo it first: eSLIFY refuses the older one and tells you which. Undo replaces files with their earlier copy, even if you edited them with another tool since."], tags=True) +
      shot("history", ("Les copies restent dans ~/Library/Application Support/eSLIFY/historique.",
                       "Copies stay in ~/Library/Application Support/eSLIFY/historique."), width="94%"),
      P5)

P6 = ("Réglages et aide", "Settings and help")
d.chapter("6", P6)
d.add(title(P6, ("Réglages", "Settings")) +
      bullets([("Sauvegarde .bak et grain mat (thème sombre).", ".bak backup and matte grain (dark theme)."),
               ("Police très lisible, taille du texte de 100 à 150 %.", "Highly legible font, text size from 100 to 150%."),
               ("Taille de l'interface de 90 à 150 % (⌥ + / ⌥ − / ⌥ 0).", "Interface size from 90 to 150% (⌥ + / ⌥ − / ⌥ 0)."),
               ("Installation ou suppression de pex. L'annulation d'un compactage avec scripts en a besoin.", "Install or remove pex. Undoing a compaction that changed scripts needs it."),
               ("Langue (aussi dans le menu Langue). Le bouton Sable / Sombre change le thème.", "Language (also in the Language menu). The Sand / Dark button switches the theme.")]) +
      shot("settings", ("La feuille Réglages (⌘ ,).", "The Settings sheet (⌘ ,)."), width="86%"),
      P6)
d.add(title(("Licence", "License"), ("Mises à jour et licence", "Updates and license")) +
      text(["eSLIFY cherche une nouvelle version sur GitHub une fois par jour. Il propose de l'installer et de relancer, de le rappeler plus tard ou d'ignorer la version. Rien n'est installé sans votre clic.",
            "Aide : Discord du Skyrim Mac Toolkit (discord.gg/jRS4rvynx6) et les Issues GitHub."],
           ["eSLIFY looks for a new version on GitHub once a day. It offers to install it and relaunch, remind you later or skip that version. Nothing is installed until you click.",
            "Help: the Skyrim Mac Toolkit Discord (discord.gg/jRS4rvynx6) and GitHub Issues."], tags=True) +
      identity("eSLIFY est libre, sous licence MIT. ♥ github.com/sponsors/starbudweiser", "eSLIFY is free and open source, under the MIT license. ♥ github.com/sponsors/starbudweiser"),
      ("Licence", "License"))
