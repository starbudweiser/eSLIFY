"""eSLIFY, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Passer des plugins Skyrim en ESL sur Mac, après avoir vérifié que c'est sans risque.",
         "Turn Skyrim plugins into ESL light plugins on Mac, after checking that it is safe."))
d.toc()

P1 = ("Présentation", "Overview")
d.opener("1", ("Pourquoi eSLIFY", "Why eSLIFY"),
         ("Un plugin léger (drapeau ESL) ne compte pas dans la limite de 254 plugins. Marquer un plugin dont les FormID sortent de la plage légère le casse, d'où la vérification préalable.",
          "A light plugin (ESL flag) does not count toward the 254-plugin limit. Flagging a plugin whose FormIDs fall outside the light range breaks it, which is why eSLIFY checks first."),
         "why.jpg", P1)

d.add(title(P1, ("Ce que fait eSLIFY", "What eSLIFY does")) +
      cards([("Il lit chaque plugin", "Statut, nombre d'enregistrements propres, plage de FormID, maîtres et version d'en-tête, avec la raison quand le passage en ESL n'est pas possible.",
              "It reads each plugin", "Status, number of own records, FormID range, masters and header version, with the reason when a plugin cannot become ESL."),
             ("Il marque les plugins éligibles", "Seuls les 4 octets des drapeaux de l'en-tête changent.",
              "It flags eligible plugins", "Only the 4 flag bytes of the header change."),
             ("Il compacte quand il le faut", "Les FormID trop élevés sont renumérotés. Plugins dépendants, fichiers de visage et de voix et scripts Papyrus suivent. Le compactage demande l'outil facultatif pex.",
              "It compacts when needed", "FormIDs that are too high get new numbers. Dependent plugins, face and voice files and Papyrus scripts follow. Compacting requires the optional pex tool."),
             ("Il sait revenir en arrière", "Chaque fichier modifié est copié avant l'écriture. L'Historique remet l'opération à l'état d'avant.",
              "It can go back", "Every changed file is copied before writing. History puts an operation back the way it was.")]),
      P1)

d.add(title(("Aperçu", "Preview"), ("Voir avant d'écrire", "See before writing")) +
      shot("plan", ("Pour un plugin à compacter, eSLIFY calcule tout à blanc et liste ce qui va changer. Plugins d'exemple.",
                    "For a plugin that needs compacting, eSLIFY computes everything without writing and lists what will change. Sample plugins.")),
      ("Aperçu", "Preview"))

d.opener("2", ("Comment ça marche", "How it works"),
         ("On ajoute un dossier, on lit les statuts, on lance.", "Add a folder, read the statuses, run."),
         "start.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Ajouter.</b> Des fichiers .esp, .esm, .esl ou un dossier, par les boutons ou par glisser-déposer.",
              "<b>Add.</b> .esp, .esm or .esl files, or a folder, with the buttons or by drag and drop."),
             ("<b>Lire.</b> Chaque plugin est éligible, à compacter, impossible ou déjà ESL.",
              "<b>Read.</b> Each plugin is eligible, to compact, impossible or already ESL."),
             ("<b>Passer en ESL.</b> Un bouton traite les plugins prêts de la liste, après confirmation.",
              "<b>Make ESL.</b> One button processes the ready plugins in the list, after a confirmation."),
             ("<b>Annuler au besoin.</b> Depuis la vue Fait ou depuis l'Historique.",
              "<b>Undo if needed.</b> From the Done view or from History.")]) +
      note(("eSLIFY cherche les plugins dépendants et les fichiers liés dans le dossier du plugin. Rangez-les ensemble (dossier Data) avant de compacter.",
            "eSLIFY looks for dependent plugins and related files in the plugin's folder. Keep them together (the Data folder) before compacting.")),
      ("Fonctionnement", "How it works"))

d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites.", "Technical facts and limits."),
         "undo.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "2.1.2 · licence MIT"], ["Version", "2.1.2 · MIT license"]),
             (["Système", "macOS 15 ou plus · Apple Silicon"], ["System", "macOS 15 or later · Apple Silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Distribution", "signée et notarisée par Apple"], ["Distribution", "signed and notarized by Apple"]),
             (["Outil facultatif", "pex de cecell (GPL-3.0), programme séparé, environ 2,6 Mo"], ["Optional tool", "pex by cecell (GPL-3.0), separate program, about 2.6 MB"])]) +
      h3(("Ce qu'eSLIFY ne fait pas", "What eSLIFY does not do")) +
      bullets([("Il ne marque pas un plugin qui ajoute des cellules ou des worldspaces.", "It does not flag a plugin that adds cells or worldspaces."),
               ("Il ne compacte pas les géométries (NAVM, LAND) ni plus de 2 048 enregistrements propres.", "It does not compact geometry records (NAVM, LAND) or more than 2,048 own records."),
               ("Il ne réécrit pas les archives .bsa qui rangent des visages ou des voix : le compactage est alors refusé.", "It does not rewrite .bsa archives that hold faces or voices: compacting is refused in that case."),
               ("Il ne modifie pas les réglages SKSE en texte, il les signale.", "It does not edit SKSE text settings, it points them out.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("eSLIFY fait partie du Skyrim Mac Toolkit.", "eSLIFY is part of the Skyrim Mac Toolkit.") +
      text(["eSLIFY est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code source est sur <b>github.com/starbudweiser/eSLIFY</b>."],
           ["eSLIFY is released under the <b>MIT license</b>, as is and without warranty. Source code is at <b>github.com/starbudweiser/eSLIFY</b>."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif. github.com/sponsors/starbudweiser.",
            "<b>♥ Support the project</b>: optional. github.com/sponsors/starbudweiser.")),
      ("Licence", "License"))
