// Réglages (feuille sHADEX) : sauvegarde .bak, grain mat, outil pex (installé au clic, sources et licence), langue.

import AppKit
import EslCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        ShadexSheetContent(title: L("Réglages d'eSLIFY")) {
            ShadexGroup(heading: L("Sécurité")) {
                ShadexRow(title: L("Copie de sauvegarde (.bak)"),
                          detail: L("Avant chaque modification, une copie du fichier est posée à côté de lui. L'Historique garde aussi sa propre copie."),
                          last: true) {
                    Toggle("", isOn: Binding(get: { model.keepBackup }, set: { model.keepBackup = $0 })).toggleStyle(ShadexToggleStyle())
                }
            }
            ShadexGroup(heading: L("Apparence")) {
                ShadexRow(title: L("Grain mat"), detail: L("Un grain très fin sur les panneaux, en thème sombre seulement."), last: true) {
                    Toggle("", isOn: Binding(get: { model.grain }, set: { model.grain = $0 })).toggleStyle(ShadexToggleStyle())
                }
            }
            ShadexGroup(heading: L("Scripts Papyrus")) {
                ShadexRow(title: L("Outil pex {v}", ["v": PexTool.version]), detail: pexDetail) {
                    if let p = model.pexProgress {
                        ProgressView(value: p).frame(width: 112)
                    } else if model.pexInstalled {
                        Button(L("Supprimer")) { model.removePex() }.buttonStyle(ShadexButtonStyle()).frame(width: 112)
                    } else {
                        Button(L("Installer…")) { model.installPex() }.buttonStyle(ShadexButtonStyle(.primary)).frame(width: 112)
                    }
                }
                ShadexRow(title: L("Programme séparé, libre (GPL-3.0), écrit par cecell"),
                          detail: L("Téléchargé depuis GitHub seulement sur votre clic, empreinte vérifiée. eSLIFY marche aussi sans lui."), last: true) {
                    Button(L("Sources et licence")) { NSWorkspace.shared.open(URL(string: PexTool.repoURL)!) }
                        .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(Socle.C.accent)
                }
            }
            ShadexGroup(heading: L("Langue")) {
                ShadexRow(title: L("Langue de l'interface"), last: true) {
                    Picker("", selection: Binding(get: { model.languageChoice }, set: { model.chooseLanguage?($0) })) {
                        Text(L("Automatique (système)")).tag(Config.auto)
                        ForEach(Config.menuLangs, id: \.code) { Text($0.label).tag($0.code) }
                    }
                    .labelsHidden().fixedSize()
                }
            }
        } footer: {
            Button(L("Terminé")) { model.showSettings = false }.buttonStyle(ShadexButtonStyle(.primary)).frame(minWidth: 112)
                .keyboardShortcut(.defaultAction)
        }
        .fixedSize(horizontal: false, vertical: true)   // la feuille prend la hauteur de son contenu
    }

    private var pexDetail: String {
        if let e = model.pexError { return e }
        if model.pexProgress != nil { return L("Téléchargement et vérification…") }
        let role = L("Il trouve et corrige les scripts qui demandent un FormID par son numéro.")
        return model.pexInstalled
            ? L("Installé · {size}.", ["size": fmtSize(PexTool.installedSize)]) + " " + role
            : L("Non installé · {size} à télécharger.", ["size": fmtSize(PexTool.downloadSize)]) + " " + role
    }
}
