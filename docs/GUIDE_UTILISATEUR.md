# eSLIFY : guide utilisateur

Version 2.1.2 · macOS 15 ou plus (Apple Silicon) · Skyrim Mac Toolkit

## 1. À quoi ça sert

Les plugins légers (drapeau ESL) ne comptent pas dans la limite de 254 plugins. Marquer un plugin dont les FormID propres sortent de la plage légère le casse. eSLIFY vérifie donc chaque plugin avant d'écrire.

## 2. Installation

1. Téléchargez le zip (Nexus Mods ou releases GitHub) et décompressez-le.
2. Placez `eSLIFY.app` dans Applications.

L'appli est signée et notarisée par Apple.

## 3. Charger des plugins

- **Ajouter des plugins** ou **Ajouter un dossier**, ou glisser-déposer sur la fenêtre. « Ouvrir avec » fonctionne aussi pour les fichiers `.esp`, `.esm` et `.esl`.
- Un dossier n'apporte que les plugins situés directement dedans.
- **Vider** retire tout de la liste sans toucher aux fichiers.

| Statut | Sens |
| --- | --- |
| éligible | le drapeau ESL peut être posé tel quel |
| à compacter | les FormID doivent d'abord être renumérotés |
| impossible | la raison est dans le panneau Détails |
| déjà ESL | rien à faire |

![Ce qui va changer](img/plan-fr.png)

## 4. Règles d'éligibilité

- Les FormID propres ne dépassent pas 0xFFF.
- Sous 0x800, il faut un en-tête 1.71.
- Aucune nouvelle cellule ni nouveau worldspace.
- Si d'autres plugins du même dossier en dépendent, il reste éligible et eSLIFY vous prévient.

## 5. Compacter

Le compactage demande **pex**, un programme libre (GPL-3.0) écrit par cecell. Dans **Réglages**, cliquez sur **Installer…** : environ 2,6 Mo depuis GitHub, empreinte vérifiée. Sans pex, eSLIFY marque les plugins éligibles mais ne compacte pas.

Choisissez un plugin « à compacter » pour lire le plan : numéros déplacés, plugins dépendants, scripts Papyrus, fichiers de visage et de voix, puis le drapeau.

eSLIFY cherche les dépendants et les fichiers liés dans le dossier du plugin. Gardez-les ensemble (dossier Data).

Le compactage est refusé dans ces cas :

- le plugin ajoute des cellules ou des worldspaces, ou contient des géométries (NAVM, LAND) ;
- il a plus de 2 048 enregistrements propres ;
- un script calcule le FormID pendant le jeu ;
- des visages ou des voix concernés sont rangés dans une archive `.bsa` ;
- un fichier portant le nouveau nom existe déjà.

Les réglages SKSE en texte qui citent le plugin sont listés. eSLIFY ne les modifie pas.

**Avant une nouvelle partie :** une sauvegarde de jeu où le mod est déjà actif garde les anciens numéros. Ses objets et ses quêtes seraient perdus.

## 6. Passer en ESL

**Passer en ESL (n)** traite tous les plugins éligibles de la liste et, si pex est installé, ceux à compacter, pas seulement le plugin sélectionné. Une confirmation résume l'opération.

Avec **Copie de sauvegarde (.bak)** activée, une copie de chaque fichier modifié est posée à côté de lui. Une copie existante n'est jamais écrasée. La vue **Fait** liste ensuite chaque étape.

![Vue Fait](img/done-fr.png)

## 7. Historique et annulation

La bascule **Historique** liste les opérations. **Annuler** remet les scripts, les noms de fichiers et les fichiers d'origine.

- Si une opération plus récente a modifié les mêmes fichiers ou scripts, annulez-la d'abord. eSLIFY refuse l'autre et vous dit laquelle.
- L'annulation remplace les fichiers par leur copie d'avant, même si vous les avez modifiés depuis avec un autre outil.
- Annuler un compactage qui a touché des scripts demande pex.
- Les copies sont dans `~/Library/Application Support/eSLIFY/historique`.

![Historique](img/history-fr.png)

## 8. Réglages

Sauvegarde .bak, grain mat (thème sombre), police très lisible, taille du texte (100 à 150 %), taille de l'interface (90 à 150 %, ⌥ + / ⌥ − / ⌥ 0), outil pex et langue (français, anglais, espagnol, italien). Le bouton **Sable** / **Sombre** change le thème.

![Réglages](img/settings-fr.png)

## 9. Mises à jour, aide, licence

eSLIFY cherche une nouvelle version sur GitHub une fois par jour. Il propose de l'installer et de relancer, de le rappeler plus tard ou d'ignorer la version. Rien n'est installé sans votre clic.

Aide : [Discord du Skyrim Mac Toolkit](https://discord.gg/jRS4rvynx6) et [GitHub Issues](https://github.com/starbudweiser/eSLIFY/issues). Licence MIT, sans garantie. ♥ [Soutenir le projet](https://github.com/sponsors/starbudweiser).
