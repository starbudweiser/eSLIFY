// Interface au design sHADEX (maquette dev/work/maquettes/compactage.html, validée le 23/12/2026) : bandeau de 52 px
// avec la bascule Plugins / Historique, titre de page et ses actions, trois panneaux mats (liste, ce qui va changer,
// détails), réglages en feuille, grain mat en thème sombre seulement.

import AppKit
import EslCore
import SwiftUI
import UniformTypeIdentifiers

let WINDOW_SIZE = CGSize(width: 1180, height: 740)

// MARK: Grain mat (effet sHADEX « grain-mat » : force 9, motif de 180 px, immobile ; jamais en thème clair)

enum Grain {
    static let tile: CGImage = {
        let size = 180, force = 9.0
        var px = [UInt8](repeating: 0, count: size * size * 4)
        var seed: UInt64 = 0x5EED_6A41
        for i in stride(from: 0, to: px.count, by: 4) {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let v = Double(seed >> 11) / Double(1 << 53)
            let a = UInt8(min(255, (abs(v - 0.5) * 2 * force).rounded()))
            let shade: UInt8 = v > 0.5 ? a : 0  // prémultiplié : blanc = a, noir = 0
            px[i] = shade; px[i + 1] = shade; px[i + 2] = shade; px[i + 3] = a
        }
        let ctx = CGContext(data: &px, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }()
}

struct GrainLayer: View {
    @Environment(\.colorScheme) private var scheme
    var on: Bool
    var body: some View {
        if on && scheme == .dark {
            Image(decorative: Grain.tile, scale: 1).resizable(resizingMode: .tile).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension View {
    /// Panneau mat du modèle sHADEX, avec le grain (sombre seulement).
    func esPanel(grain: Bool, padding: CGFloat = 12) -> some View {
        shadexPanel(padding: padding)
            .overlay { GrainLayer(on: grain).clipShape(RoundedRectangle(cornerRadius: Shadex.panelRadius, style: .continuous)) }
    }
}

// MARK: Fenêtre

struct ContentView: View {
    @Bindable var model: AppModel
    @State private var dropTargeted = false

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    var body: some View {
        let _ = model.tick
        VStack(spacing: 0) {
            ShadexBand(name: "eSLIFY", version: version.isEmpty ? nil : version) {
                ShadexSwitch(options: [(AppModel.MainView.plugins, L("Plugins")), (.history, L("Historique"))], selection: $model.view)
            } trailing: {
                Button(model.isLight ? "☾ " + L("Sombre") : "☀︎ " + L("Sable")) { model.toggleTheme() }.buttonStyle(ShadexButtonStyle()).fixedSize()
                Button(L("Réglages")) { model.showSettings = true }.buttonStyle(ShadexButtonStyle()).fixedSize()
            }
            switch model.view {
            case .plugins: PluginsPage(model: model)
            case .history: HistoryPage(model: model)
            }
        }
        .background(Socle.C.bg)
        .ignoresSafeArea(.container, edges: .top)
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: Shadex.panelRadius).stroke(Socle.C.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .padding(6).allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            for p in providers {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let url { DispatchQueue.main.async { model.view = .plugins; model.addPaths([url]) } }
                }
            }
            return true
        }
        .shadexSheet(isPresented: $model.showSettings) { SettingsView(model: model) }
        .alert("eSLIFY", isPresented: $model.confirming) {
            Button(L("Passer en ESL")) { model.apply() }
            Button(L("Pas maintenant"), role: .cancel) {}
        } message: { Text(model.confirmText) }
        .alert("eSLIFY", isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })) {
            Button(L("OK")) { model.failure = nil }
        } message: { Text(model.failure ?? "") }
        .alert("eSLIFY", isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
            Button(L("OK")) { model.notice = nil }
        } message: { Text(model.notice ?? "") }
    }
}

// MARK: Page Plugins

struct PluginsPage: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ShadexPageTitle(title: L("Plugins"), subtitle: model.subtitle) {
                Button(L("Ajouter des plugins")) { pickFiles() }.buttonStyle(ShadexButtonStyle())
                Button(L("Ajouter un dossier")) { pickFolder() }.buttonStyle(ShadexButtonStyle())
                Button(L("Vider")) { model.clear() }.buttonStyle(ShadexButtonStyle()).disabledLook(model.rows.isEmpty || model.running != nil)
                Button(model.applyTitle) { model.askConfirmation() }.buttonStyle(ShadexButtonStyle(.primary))
                    .disabledLook(model.targets.isEmpty || model.running != nil)
            }
            HStack(spacing: Shadex.gap) {
                list.esPanel(grain: model.grain).frame(width: Look.listWidth)
                CenterPanel(model: model).esPanel(grain: model.grain)
                DetailsPanel(model: model).esPanel(grain: model.grain).frame(width: Look.detailsWidth)
            }
            .padding([.horizontal, .bottom], Shadex.margin)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShadexPanelHeading(text: model.folderLabel)
            if model.rows.isEmpty {
                Text(model.hint).font(.app(size: 13)).foregroundStyle(Socle.C.textMuted).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(model.rows) { r in
                        ShadexListRow(color: statusColor(r.status), name: r.id.lastPathComponent, tag: statusTag(r.status),
                                      selected: model.selected == r.id) { model.selected = r.id }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.title = L("Ajouter des plugins")
        panel.message = L("Plugins Skyrim") + " (*.esp *.esm *.esl)"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = PLUGIN_EXTS.compactMap { UTType(filenameExtension: $0) }
        if panel.runModal() == .OK { model.addPaths(panel.urls) }
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.title = L("Ajouter un dossier")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        if panel.runModal() == .OK { model.addPaths(panel.urls) }
    }
}

/// Pastilles pastel (palette Flat Round) : vert éligible, ambre à compacter, rouge impossible, gris déjà ESL.
func statusColor(_ s: PluginRow.Status) -> Color {
    switch s {
    case .eligible: Color(red: 0.596, green: 0.910, blue: 0.675)
    case .compact: Color(red: 1, green: 0.812, blue: 0.518)
    case .impossible: Color(red: 1, green: 0.635, blue: 0.612)
    case .esl: Color(red: 0.541, green: 0.541, blue: 0.573)
    }
}

func statusTag(_ s: PluginRow.Status) -> String {
    switch s {
    case .eligible: L("éligible")
    case .compact: L("à compacter")
    case .impossible: L("impossible")
    case .esl: L("déjà ESL")
    }
}

// MARK: Étapes

struct StepCard<Trailing: View>: View {
    enum Style { case normal, ok, empty, missing }
    let number: String
    let title: String
    var detail: String = ""
    var style: Style = .normal
    var lines: [String] = []
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(.app(size: 11, weight: .bold))
                .foregroundStyle(style == .ok ? Socle.C.textStrong : Socle.C.textMuted)
                .textFrame(width: 22, height: 22)
                .background(style == .ok ? Shadex.mix(Socle.C.success, 0.35, over: Socle.C.surface) : Socle.C.bgSunken,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.app(size: 13, weight: .semibold)).foregroundStyle(Socle.C.textStrong)
                if !detail.isEmpty {
                    Text(detail).font(.app(size: 13)).foregroundStyle(Socle.C.textMuted).fixedSize(horizontal: false, vertical: true)
                }
                if !lines.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(lines.indices, id: \.self) { i in
                            Text(lines[i]).font(.app(size: 12, design: .monospaced)).foregroundStyle(Socle.C.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            if style == .empty {
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Socle.C.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
    }

    private var fill: Color {
        switch style {
        case .normal, .ok: Socle.C.control
        case .empty: .clear
        case .missing: Shadex.mix(Socle.C.warning, 0.18, over: Socle.C.surface)
        }
    }
}

struct Count: View {
    let n: Int
    var body: some View { Text(fmtInt(n)).font(.app(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(Socle.C.textStrong) }
}

/// Encadré coloré (avertissement, erreur, réussite) : titre en gras puis texte.
struct NoteBlock: View {
    enum Kind { case warning, danger, success, info }
    let kind: Kind
    var title: String
    var text: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.app(size: 13, weight: .bold)).foregroundStyle(Socle.C.textStrong)
            if !text.isEmpty { Text(text).font(.app(size: 13)).foregroundStyle(Socle.C.text).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private var fill: Color {
        switch kind {
        case .warning: Shadex.mix(Socle.C.warning, 0.16, over: Socle.C.surface)
        case .danger: Socle.C.dangerBg
        case .success: Shadex.mix(Socle.C.success, 0.22, over: Socle.C.surface)
        case .info: Socle.C.control
        }
    }
}

func hex(_ v: UInt32) -> String { "0x" + String(v, radix: 16, uppercase: true) }

// MARK: Panneau central : ce qui va changer

struct CenterPanel: View {
    @Bindable var model: AppModel
    @State private var showAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShadexPanelHeading(text: heading)
            if let run = model.running {
                ShadexWaitBlock(title: run.title, detail: run.detail, progress: run.progress)
                Spacer(minLength: 0)
            } else if let row = model.selectedRow {
                content(row)
            } else {
                Text(model.rows.isEmpty ? model.hint : L("Choisissez un plugin dans la liste."))
                    .font(.app(size: 13)).foregroundStyle(Socle.C.textMuted)
                Spacer(minLength: 0)
            }
        }
        .onChange(of: model.selected) { showAll = false }
    }

    private var heading: String {
        if let row = model.selectedRow, model.done[row.id] != nil, row.status == .esl { return L("Fait") }
        return L("Ce qui va changer")
    }

    @ViewBuilder private func content(_ row: PluginRow) -> some View {
        if let op = model.done[row.id], row.status == .esl {
            doneView(row, op)
        } else {
            switch row.status {
            case .esl:
                NoteBlock(kind: .info, title: L("Déjà un plugin léger (ESL)"), text: L("Rien à faire pour ce plugin."))
                Spacer(minLength: 0)
            case .impossible:
                NoteBlock(kind: .danger, title: L("Passage en ESL impossible"), text: row.res.reason)
                Spacer(minLength: 0)
            case .eligible:
                eligibleView(row)
            case .compact:
                planView(row)
            }
        }
    }

    private func eligibleView(_ row: PluginRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            StepCard(number: "1", title: L("Marquer ESL"),
                     detail: L("Ses FormID tiennent déjà dans la plage des plugins légers : seul le drapeau ESL de l'en-tête change (4 octets).")) { EmptyView() }
            if !row.res.dependents.isEmpty {
                NoteBlock(kind: .warning, title: P(row.res.dependents.count, "{n} plugin en dépend", "{n} plugins en dépendent"),
                          text: row.res.dependents.joined(separator: ", "))
            }
            Spacer(minLength: 0)
            backupToggle
        }
    }

    @ViewBuilder private func planView(_ row: PluginRow) -> some View {
        if let st = model.planState, st.url == row.id {
            if let err = st.error {
                NoteBlock(kind: .danger, title: L("Plugin illisible"), text: err)
                Spacer(minLength: 0)
            } else if let plan = st.plan {
                if !plan.problems.isEmpty {
                    NoteBlock(kind: .danger, title: L("Compactage impossible"), text: plan.problems.joined(separator: "\n"))
                    Spacer(minLength: 0)
                } else {
                    ScrollView { steps(plan, st).padding(.bottom, 2) }.scrollBounceBehavior(.basedOnSize)
                    NoteBlock(kind: .warning, title: L("Avant une nouvelle partie."),
                              text: L("Une sauvegarde de jeu où ce mod est déjà actif garde les anciens numéros : ses objets et ses quêtes seraient perdus."))
                        .padding(.top, 8)
                    backupToggle
                }
            } else {
                ShadexWaitBlock(title: L("Lecture du plugin…"), detail: row.id.lastPathComponent)
                Spacer(minLength: 0)
            }
        } else {
            Spacer(minLength: 0)
        }
    }

    private func steps(_ plan: CompactPlan, _ st: PlanState) -> some View {
        let range = plan.newRange.map { $0.0 == $0.1 ? hex($0.0) : L("{lo} à {hi}", ["lo": hex($0.0), "hi": hex($0.1)]) } ?? ""
        var detail1 = P(plan.moved.count, "{n} enregistrement passe dans la plage des plugins légers ({range}).",
                        "{n} enregistrements passent dans la plage des plugins légers ({range}).", ["range": range])
        if plan.kept > 0 { detail1 += " " + P(plan.kept, "Celui qui y est déjà garde son numéro.", "Les {n} qui y sont déjà gardent leur numéro.") }
        let shown = showAll ? plan.moved : Array(plan.moved.prefix(3))
        let lines = shown.map { m in
            "\(hex(m.old & 0xFFFFFF).padding(toLength: 9, withPad: " ", startingAt: 0)) → \(hex(m.new & 0xFFFFFF))   \(m.editorID.isEmpty ? "—" : m.editorID) (\(m.sig))"
        }
        return VStack(alignment: .leading, spacing: 8) {
            StepCard(number: "1", title: L("Renuméroter les FormID du plugin"), detail: detail1, lines: lines) { Count(n: plan.moved.count) }
            if plan.moved.count > 3 {
                Button(showAll ? L("Voir moins") : L("Voir les {n}…", ["n": plan.moved.count])) { showAll.toggle() }
                    .buttonStyle(.plain).font(.app(size: 13)).foregroundStyle(Socle.C.accent).padding(.leading, 44).padding(.top, -4)
            }
            if plan.dependents.isEmpty {
                StepCard(number: "2", title: L("Plugins qui en dépendent"), detail: L("Aucun plugin du dossier ne le déclare comme maître."),
                         style: .empty) { Count(n: 0) }
            } else {
                StepCard(number: "2", title: L("Mettre à jour les plugins qui en dépendent"),
                         detail: plan.dependents.map { L("{name} : {refs}", ["name": $0.url.lastPathComponent,
                                                                            "refs": P($0.counts.total, "{n} référence", "{n} références")]) }
                             .joined(separator: "\n")) { Count(n: plan.dependents.count) }
            }
            scriptsStep(st)
            if plan.assets.renames.isEmpty {
                StepCard(number: "4", title: L("Visages et voix"), detail: L("Aucun fichier de visage (FaceGen) ni de voix nommé d'après ces FormID."),
                         style: .empty) { Count(n: 0) }
            } else {
                StepCard(number: "4", title: L("Renommer les visages et les voix"),
                         detail: L("Ces fichiers portent le FormID dans leur nom : ils suivent la renumérotation."),
                         lines: plan.assets.renames.prefix(4).map { ($0.from as NSString).lastPathComponent + " → " + ($0.to as NSString).lastPathComponent }) {
                    Count(n: plan.assets.renames.count)
                }
            }
            if !plan.assets.configs.isEmpty {
                StepCard(number: "!", title: L("Réglages SKSE à vérifier"),
                         detail: L("Ces fichiers citent le plugin, peut-être par ses FormID. eSLIFY ne les modifie pas : vérifiez-les après le compactage."),
                         style: .missing, lines: plan.assets.configs.prefix(6).map(\.lastPathComponent)) { Count(n: plan.assets.configs.count) }
            }
            StepCard(number: "5", title: L("Marquer ESL"), detail: L("Drapeau ESL posé dans l'en-tête du plugin.")) { EmptyView() }
        }
    }

    @ViewBuilder private func scriptsStep(_ st: PlanState) -> some View {
        if !model.pexInstalled {
            StepCard(number: "3", title: L("Scripts Papyrus : non vérifiés"),
                     detail: L("Sans l'outil pex, eSLIFY ne peut pas voir si des scripts demandent ces FormID par leur numéro. S'il y en a, ils ne trouveraient plus rien après le compactage : le compactage attend donc pex."),
                     style: .missing) {
                Button(L("Installer pex…")) { model.showSettings = true }.buttonStyle(ShadexButtonStyle())
            }
        } else if st.loading && st.scripts == nil && st.scriptsError == nil {
            StepCard(number: "3", title: L("Scripts Papyrus"), detail: L("pex cherche les scripts qui demandent ces FormID…")) {
                ProgressView().controlSize(.small)
            }
        } else if let err = st.scriptsError {
            StepCard(number: "3", title: L("Scripts Papyrus : lecture impossible"), detail: err, style: .missing) { EmptyView() }
        } else if !st.dynamic.isEmpty {
            StepCard(number: "3", title: L("Scripts Papyrus : un numéro est calculé"),
                     detail: L("Un script calcule le FormID pendant le jeu : pex ne peut pas le corriger. Le compactage est refusé pour ce plugin."),
                     style: .missing, lines: Array(Set(st.dynamic.map(\.script))).sorted()) { Count(n: st.dynamic.count) }
        } else if st.affected.isEmpty {
            StepCard(number: "3", title: L("Scripts Papyrus"), detail: L("Aucun script ne demande ces FormID par leur numéro."), style: .empty) { Count(n: 0) }
        } else {
            let scripts = Array(Set(st.affected.map { r in r.archive.map { "\(r.script) (\($0))" } ?? r.script })).sorted()
            let archived = st.affected.contains { $0.archive != nil }
            StepCard(number: "3", title: L("Mettre à jour les scripts Papyrus"),
                     detail: P(st.affected.count, "{n} appel à GetFormFromFile dans {s}.", "{n} appels à GetFormFromFile dans {s}.",
                               ["s": P(scripts.count, "{n} script", "{n} scripts")])
                         + (archived ? " " + L("Les scripts rangés dans une archive .bsa sont extraits à côté, puis corrigés.") : ""),
                     lines: scripts) { Count(n: scripts.count) }
        }
    }

    /// Après l'opération : ce qui a été fait, étape par étape (mêmes cartes que le plan), puis l'annulation.
    private func doneView(_ row: PluginRow, _ op: EslOperation) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    NoteBlock(kind: .success, title: L("{name} est maintenant un plugin léger (ESL)", ["name": row.id.lastPathComponent]),
                              text: op.kind == .compact ? summary(op) : L("Seul le drapeau ESL de l'en-tête a changé."))
                    if op.kind == .compact { compactSteps(op) } else { flagSteps(op) }
                }
                .padding(.bottom, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                Text(L("Tout se défait depuis ici ou depuis l'Historique.")).font(.app(size: 13)).foregroundStyle(Socle.C.textMuted)
                Spacer(minLength: 8)
                Button(op.kind == .compact ? L("Annuler le compactage") : L("Annuler")) { model.undo(op) }.buttonStyle(ShadexButtonStyle())
            }
            .padding(.top, 10)
            .overlay(alignment: .top) { Rectangle().fill(Socle.C.border).frame(height: 1) }
        }
    }

    @ViewBuilder private func compactSteps(_ op: EslOperation) -> some View {
        StepCard(number: "✓", title: L("FormID du plugin renumérotés"),
                 detail: op.range.map { L("Plage de ses FormID propres : {range}.", ["range": $0]) } ?? "",
                 style: .ok, lines: op.samples ?? []) { Count(n: op.moved) }
        if op.dependents == 0 {
            StepCard(number: "✓", title: L("Plugins qui en dépendent"), detail: L("Aucun plugin du dossier ne le déclare comme maître."),
                     style: .empty) { Count(n: 0) }
        } else {
            StepCard(number: "✓", title: L("Plugins dépendants mis à jour"), detail: (op.dependentNames ?? []).joined(separator: "\n"),
                     style: .ok) { Count(n: op.dependents) }
        }
        if op.scripts == 0 {
            StepCard(number: "✓", title: L("Scripts Papyrus"), detail: L("Aucun script ne demandait ces FormID par leur numéro."),
                     style: .empty) { Count(n: 0) }
        } else {
            StepCard(number: "✓", title: L("Scripts Papyrus corrigés par pex"),
                     detail: L("Leur journal est gardé dans l'Historique : l'annulation remet chaque octet."),
                     style: .ok, lines: op.scriptNames ?? []) { Count(n: op.scripts) }
        }
        if op.renames.isEmpty {
            StepCard(number: "✓", title: L("Visages et voix"), detail: L("Aucun fichier de visage (FaceGen) ni de voix nommé d'après ces FormID."),
                     style: .empty) { Count(n: 0) }
        } else {
            StepCard(number: "✓", title: L("Visages et voix renommés"),
                     style: .ok, lines: op.renames.prefix(4).map { ($0.from as NSString).lastPathComponent + " → " + ($0.to as NSString).lastPathComponent }) {
                Count(n: op.renames.count)
            }
        }
        StepCard(number: "✓", title: L("Marqué ESL"), detail: L("Drapeau ESL posé dans l'en-tête du plugin."), style: .ok) { EmptyView() }
        StepCard(number: "✓", title: L("Vérification"),
                 detail: L("Plus aucun ancien FormID dans le plugin, ses dépendants et les scripts. Le plugin relu est un plugin léger."),
                 style: .ok) { EmptyView() }
        backupNote(op)
    }

    @ViewBuilder private func flagSteps(_ op: EslOperation) -> some View {
        StepCard(number: "✓", title: L("Marqué ESL"),
                 detail: L("Ses FormID tiennent déjà dans la plage des plugins légers : seul le drapeau ESL de l'en-tête change (4 octets)."),
                 style: .ok) { EmptyView() }
        backupNote(op)
    }

    /// Où se trouvent les copies : à côté des fichiers (.bak) et, toujours, dans l'Historique.
    private func backupNote(_ op: EslOperation) -> some View {
        StepCard(number: "✓", title: L("Copies d'origine gardées"),
                 detail: (op.backups ?? model.keepBackup)
                     ? L("Une copie .bak est posée à côté de chaque fichier modifié, et l'Historique garde la sienne.")
                     : L("L'Historique garde une copie de chaque fichier modifié."),
                 style: .ok, lines: op.saved.map { ($0.original as NSString).lastPathComponent }) { Count(n: op.saved.count) }
    }

    private var backupToggle: some View {
        Toggle(isOn: Binding(get: { model.keepBackup }, set: { model.keepBackup = $0 })) {
            Text(L("Copie de sauvegarde (.bak) de chaque fichier modifié")).font(.app(size: 13)).foregroundStyle(Socle.C.text)
        }
        .toggleStyle(LeadingShadexToggle())
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Socle.C.border).frame(height: 1) }
    }
}

/// Résumé chiffré d'une opération de compactage.
func summary(_ op: EslOperation) -> String {
    [P(op.moved, "{n} FormID renuméroté", "{n} FormID renumérotés"),
     P(op.dependents, "{n} plugin dépendant", "{n} plugins dépendants"),
     P(op.scripts, "{n} script", "{n} scripts")].joined(separator: " · ") + "."
}

/// Interrupteur sHADEX suivi de son libellé, à gauche.
struct LeadingShadexToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            Toggle(isOn: configuration.$isOn) { EmptyView() }.toggleStyle(ShadexToggleStyle()).fixedSize()
            configuration.label
        }
    }
}

// MARK: Détails

struct DetailsPanel: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShadexPanelHeading(text: L("Détails"))
            if let row = model.selectedRow {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        item(L("Statut"), row.res.reason)
                        item(L("Enregistrements propres"), fmtInt(row.res.newRecords))
                        item(L("FormID propres"), span(row.res), mono: true)
                        if let st = model.planState, st.url == row.id, let r = st.plan?.afterRange, st.plan?.moved.isEmpty == false {
                            item(L("Après compactage"), "\(hex(r.0)) – \(hex(r.1))", mono: true)
                        }
                        item(L("Maîtres"), model.masters(row.id).joined(separator: ", "))
                        item(L("En-tête"), row.res.hedrVersion == 0 ? "—" : String(format: "%.2f", row.res.hedrVersion))
                        item(L("Dossier"), row.id.deletingLastPathComponent().path, muted: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            Spacer(minLength: 0)
        }
    }

    private func span(_ r: Eligibility) -> String {
        guard let lo = r.minObject, let hi = r.maxObject else { return "—" }
        return "\(hex(lo)) – \(hex(hi))"
    }

    private func item(_ title: String, _ value: String, mono: Bool = false, muted: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.app(size: 11)).foregroundStyle(Socle.C.textMuted)
            Text(value.isEmpty ? "—" : value).font(mono ? .app(size: 12, design: .monospaced) : .app(size: 13))
                .foregroundStyle(muted ? Socle.C.textMuted : Socle.C.text).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: Page Historique

struct HistoryPage: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ShadexPageTitle(title: L("Historique"), subtitle: L("Opérations d'eSLIFY sur ce Mac")) {
                Button(L("Ouvrir le dossier")) {
                    try? FileManager.default.createDirectory(at: model.history.root, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(model.history.root)
                }.buttonStyle(ShadexButtonStyle())
            }
            VStack(alignment: .leading, spacing: 0) {
                if let run = model.running { ShadexWaitBlock(title: run.title, detail: run.detail, progress: run.progress).padding(.bottom, 8) }
                if model.operations.isEmpty {
                    ShadexPanelHeading(text: L("Opérations"))
                    Text(L("Aucune opération pour l'instant.")).font(.app(size: 13)).foregroundStyle(Socle.C.textMuted)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(days, id: \.0) { day, ops in
                            ShadexPanelHeading(text: day).padding(.top, day == days.first?.0 ? 0 : 6)
                            ForEach(ops) { op in item(op) }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                Spacer(minLength: 0)
            }
            .esPanel(grain: model.grain)
            .padding([.horizontal, .bottom], Shadex.margin)
        }
    }

    private var days: [(String, [EslOperation])] {
        let f = DateFormatter()
        f.locale = Locale(identifier: I18n.lang)
        f.dateStyle = .full
        f.timeStyle = .none
        f.doesRelativeDateFormatting = true
        var out: [(String, [EslOperation])] = []
        for op in model.operations {
            let d = f.string(from: op.date).capitalizedFirst
            if out.last?.0 == d { out[out.count - 1].1.append(op) } else { out.append((d, [op])) }
        }
        return out
    }

    private func item(_ op: EslOperation) -> some View {
        let time = DateFormatter.localizedString(from: op.date, dateStyle: .none, timeStyle: .short)
        let title = op.kind == .compact
            ? L("{name} compacté et marqué ESL", ["name": op.plugins.first ?? ""])
            : P(op.plugins.count, "{n} plugin marqué ESL", "{n} plugins marqués ESL")
        let detail = op.kind == .compact ? summary(op) : op.plugins.prefix(6).joined(separator: ", ") + (op.plugins.count > 6 ? "…" : "")
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.app(size: 13, weight: .semibold)).foregroundStyle(op.undone == nil ? Socle.C.textStrong : Socle.C.textMuted)
                Text(time + " · " + detail).font(.app(size: 13)).foregroundStyle(Socle.C.textMuted).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let u = op.undone {
                Text(L("Annulée à {time}", ["time": DateFormatter.localizedString(from: u, dateStyle: .none, timeStyle: .short)]))
                    .font(.app(size: 12)).foregroundStyle(Socle.C.textMuted)
            } else {
                Button(L("Annuler")) { model.undo(op) }.buttonStyle(ShadexButtonStyle()).disabledLook(model.running != nil)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Socle.C.control, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

extension View {
    /// Désactivé et estompé (le style sHADEX ne le montre pas de lui-même).
    func disabledLook(_ off: Bool) -> some View { disabled(off).opacity(off ? 0.45 : 1) }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
