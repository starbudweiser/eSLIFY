// Réglages (feuille sHADEX) : sauvegarde .bak, grain mat, outil pex (installé au clic, sources et licence), langue.

import AppKit
import EslCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var contentHeight: CGFloat = 480

    var body: some View {
        // Feuille sHADEX : titre, réglages qui défilent, pied. La partie qui défile prend la hauteur de son contenu,
        // sans dépasser la fenêtre (textes à 150 %, taille d'interface agrandie).
        VStack(alignment: .leading, spacing: 0) {
            Text(branded: L("Réglages d'eSLIFY")).font(.app(size: 19, weight: .bold)).foregroundStyle(Socle.C.textStrong).padding(.bottom, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { groups }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: contentHeight)
            HStack(spacing: 8) {
                Spacer()
                Button(L("Terminé")) { model.showSettings = false }.buttonStyle(ShadexButtonStyle(.primary)).frame(minWidth: 112)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    @ViewBuilder private var groups: some View {
            ShadexGroup(heading: L("Sécurité")) {
                ShadexRow(title: L("Copie de sauvegarde (.bak)"),
                          detail: L("Avant chaque modification, une copie du fichier est posée à côté de lui. L'Historique garde aussi sa propre copie."),
                          last: true) {
                    Toggle("", isOn: Binding(get: { model.keepBackup }, set: { model.keepBackup = $0 })).toggleStyle(ShadexToggleStyle())
                }
            }
            ShadexGroup(heading: L("Apparence")) {
                ShadexRow(title: L("Grain mat"), detail: L("Un grain très fin sur les panneaux, en thème sombre seulement.")) {
                    Toggle("", isOn: Binding(get: { model.grain }, set: { model.grain = $0 })).toggleStyle(ShadexToggleStyle())
                }
                ShadexRow(title: L("Police très lisible"), detail: L("Atkinson Hyperlegible Next, dessinée pour se lire facilement, à la place de la police du système.")) {
                    Toggle("", isOn: Binding(get: { model.legibleFont }, set: { model.legibleFont = $0 })).toggleStyle(ShadexToggleStyle())
                }
                ShadexRow(title: L("Taille du texte"), detail: L("Agrandit les textes seuls.")) {
                    MiniSegment(options: Look.textSizes.map { ($0, InterfaceZoom.label($0), true) },
                                selection: Binding(get: { model.textSize }, set: { model.textSize = $0 }))
                }
                ShadexRow(title: L("Taille de l'interface (⌥ + / ⌥ − / ⌥ 0)"), detail: L("Agrandit toute la fenêtre d'un bloc."), last: true) {
                    let fits = InterfaceZoom.available(in: Look.screenArea, base: Look.base)
                    MiniSegment(options: InterfaceZoom.levels.map { ($0, InterfaceZoom.label($0), fits.contains($0)) },
                                selection: Binding(get: { model.shownZoom }, set: { model.setZoom($0) }),
                                disabledHelp: L("Trop grand pour cet écran"))
                }
            }
            ShadexGroup(heading: L("Scripts Papyrus")) {
                ShadexRow(title: L("Outil pex {v}", ["v": PexTool.version]), detail: pexDetail) {
                    if let p = model.pexProgress {
                        ProgressView(value: p).frame(minWidth: 112)
                    } else if model.pexInstalled {
                        Button(L("Supprimer")) { model.removePex() }.buttonStyle(ShadexButtonStyle()).frame(minWidth: 112)
                    } else {
                        Button(L("Installer…")) { model.installPex() }.buttonStyle(ShadexButtonStyle(.primary)).frame(minWidth: 112)
                    }
                }
                ShadexRow(title: L("Programme séparé, libre (GPL-3.0), écrit par cecell"),
                          detail: L("Téléchargé depuis GitHub seulement sur votre clic, empreinte vérifiée. eSLIFY marche aussi sans lui."), last: true) {
                    Button(L("Sources et licence")) { NSWorkspace.shared.open(URL(string: PexTool.repoURL)!) }
                        .buttonStyle(.plain).font(.app(size: 13)).foregroundStyle(Socle.C.accent)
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

/// Choix segmenté compact (tailles en %) : fond en creux, choix actif sur `surfaceSelected`, options grisées si elles ne tiennent pas.
struct MiniSegment: View {
    let options: [(Double, String, Bool)]
    @Binding var selection: Double
    var disabledHelp = ""

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let (value, label, enabled) = options[i]
                let on = abs(value - selection) < 0.001
                Button { selection = value } label: {
                    Text(label).font(.app(size: 12, weight: on ? .semibold : .regular)).monospacedDigit().lineLimit(1).fixedSize()
                        .foregroundStyle(on ? Socle.C.textStrong : Socle.C.textMuted)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(on ? Socle.C.surfaceSelected : .clear, in: RoundedRectangle(cornerRadius: Shadex.controlRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!enabled)
                .opacity(enabled ? 1 : 0.4)
                .help(enabled ? "" : disabledHelp)
            }
        }
        .padding(3)
        .background(Socle.C.bgSunken, in: RoundedRectangle(cornerRadius: Shadex.controlRadius, style: .continuous))
    }
}
