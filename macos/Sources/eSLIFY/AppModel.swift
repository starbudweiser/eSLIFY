// État de l'appli : liste des plugins, plugin choisi et son plan (ce qui va changer), opérations en cours,
// historique et annulation, outil pex, réglages (sauvegarde .bak, thème, grain mat).

import AppKit
import EslCore
import Observation
import SwiftUI

struct PluginRow: Identifiable {
    var res: Eligibility
    var id: URL { res.url }

    enum Status { case eligible, compact, impossible, esl }
    var status: Status {
        res.alreadyESL ? .esl : res.eligible ? .eligible : res.compactable ? .compact : .impossible
    }
}

/// Plan du plugin choisi : calculé à blanc (plugin, dépendants, fichiers liés) puis scripts (pex).
struct PlanState {
    var url: URL
    var plan: CompactPlan?
    var scripts: [PexTool.ScriptRef]?
    var scriptsError: String?
    var error: String?
    var loading = true

    /// Appels de scripts qui visent un FormID déplacé.
    var affected: [PexTool.ScriptRef] {
        guard let plan, let scripts else { return [] }
        let objects = plan.objectMap
        return scripts.filter { $0.formID.map { objects[$0 & 0xFFFFFF] != nil } ?? false }
    }
    var dynamic: [PexTool.ScriptRef] { scripts?.filter { $0.formID == nil } ?? [] }
}

/// Opération en cours (bloc d'attente).
struct Running {
    var title: String
    var detail: String
    var progress: Double
}

@MainActor @Observable
final class AppModel {
    enum MainView: Hashable { case plugins, history }

    var view: MainView = .plugins
    var rows: [PluginRow] = []
    var selected: URL? { didSet { if selected != oldValue { refreshPlan() } } }
    var planState: PlanState?
    var running: Running?
    /// Dernière opération réussie pour un plugin (vue « Fait »).
    var done: [URL: EslOperation] = [:]
    var operations: [EslOperation] = []
    var notice: String?
    var failure: String?
    var confirming = false
    var showSettings = false
    var pexInstalled = PexTool.isInstalled
    var pexProgress: Double?
    var pexError: String?
    var tick = 0  // change à chaque retraduction

    var config: [String: Any] = Config.load()
    let history = History()

    init() { operations = history.list() }

    // MARK: Réglages

    var keepBackup: Bool {
        get { (config["backup"] as? Bool) ?? true }
        set { config["backup"] = newValue; Config.save(config) }
    }
    var grain: Bool {
        get { (config["grain"] as? Bool) ?? true }
        set { config["grain"] = newValue; Config.save(config) }
    }
    var isLight: Bool { (config["theme"] as? String) == "light" }

    // Lecture : police très lisible, taille du texte, taille de l'interface (Look.swift, InterfaceZoom.swift)
    var legibleFont: Bool {
        get { (config["legibleFont"] as? Bool) ?? false }
        set { config["legibleFont"] = newValue; Config.save(config); applyLook() }
    }
    var textSize: Double {
        get { (config["textSize"] as? Double) ?? 1 }
        set { config["textSize"] = newValue; Config.save(config); applyLook() }
    }
    /// Taille de l'interface choisie (enregistrée) et taille affichée (la plus grande qui tienne dans l'écran).
    var zoom: Double { (config["zoom"] as? Double) ?? 1 }
    var shownZoom: Double = 1
    /// Appelé quand la taille affichée change : la fenêtre suit (délégué).
    var onZoom: (() -> Void)?

    func applyLook() { Look.apply(legible: legibleFont, textScale: textSize); tick += 1 }

    func setZoom(_ level: Double) {
        config["zoom"] = level
        Config.save(config)
        shownZoom = InterfaceZoom.fitting(level, in: Look.screenArea, base: Look.base)
        onZoom?()
    }

    /// ⌥ + / ⌥ − / ⌥ 0 : taille suivante, précédente, ou 100 %.
    func zoom(_ step: Int) {
        setZoom(InterfaceZoom.next(from: shownZoom, step: step, in: InterfaceZoom.available(in: Look.screenArea, base: Look.base)))
    }

    func applyTheme() { Socle.apply(isLight ? .light : .dark) }

    func toggleTheme() {
        config["theme"] = isLight ? "dark" : "light"
        Config.save(config)
        applyTheme()
    }

    // MARK: Liste

    var hint: String { L("Ajoutez ou glissez-déposez des fichiers .ESP, .ESM, .ESL ou un dossier.") }

    func addPaths(_ paths: [URL]) {
        var seen = Set(rows.map(\.id))
        let files = pluginFiles(in: paths).filter { seen.insert($0).inserted }
        guard !files.isEmpty else { return }
        Task {
            let results = await Task.detached(priority: .userInitiated) { files.map { checkEligibilitySafe($0) } }.value
            rows += results.map(PluginRow.init)
            if selected == nil { selected = rows.first(where: { $0.status == .compact })?.id ?? rows.first?.id }
        }
    }

    func clear() {
        rows = []
        selected = nil
        planState = nil
        done = [:]
    }

    var selectedRow: PluginRow? { rows.first { $0.id == selected } }

    /// Dossier commun des plugins de la liste (titre du panneau), ou nil.
    var folderLabel: String {
        let dirs = Set(rows.map { $0.id.deletingLastPathComponent() })
        guard dirs.count == 1, let d = dirs.first else { return L("Plugins") }
        let parent = d.deletingLastPathComponent().lastPathComponent
        return parent.isEmpty ? d.lastPathComponent : "\(parent) · \(d.lastPathComponent)"
    }

    var subtitle: String {
        guard !rows.isEmpty else { return hint }
        let c = { (s: PluginRow.Status) in self.rows.filter { $0.status == s }.count }
        var parts = [P(rows.count, "{n} plugin", "{n} plugins")]
        if c(.eligible) > 0 { parts.append(P(c(.eligible), "{n} éligible", "{n} éligibles")) }
        if c(.compact) > 0 { parts.append(P(c(.compact), "{n} à compacter", "{n} à compacter")) }
        if c(.impossible) > 0 { parts.append(P(c(.impossible), "{n} impossible", "{n} impossibles")) }
        if c(.esl) > 0 { parts.append(P(c(.esl), "{n} déjà ESL", "{n} déjà ESL")) }
        return parts.joined(separator: " · ")
    }

    /// Plugins que le bouton principal passe en ESL : éligibles, et à compacter si pex est installé.
    var targets: [PluginRow] {
        rows.filter { $0.status == .eligible || ($0.status == .compact && pexInstalled && !blocked.contains($0.id)) }
    }
    /// Plugins à compacter dont le plan a montré un obstacle (refus, script au numéro calculé) : hors du bouton principal.
    var blocked: Set<URL> = []

    private var masterCache: [URL: [String]] = [:]
    /// Noms des maîtres d'un plugin (lus une fois).
    func masters(_ url: URL) -> [String] {
        if let m = masterCache[url] { return m }
        let m = (try? FileHandle(forReadingFrom: url)).flatMap { h -> [String]? in
            defer { try? h.close() }
            guard let head = try? h.read(upToCount: 24), head.count == 24 else { return nil }
            let size = Int(UInt32(head[4]) | UInt32(head[5]) << 8 | UInt32(head[6]) << 16 | UInt32(head[7]) << 24)
            guard let rest = try? h.read(upToCount: size) else { return nil }
            return try? readMasters(head + rest).masters
        } ?? []
        masterCache[url] = m
        return m
    }

    var applyTitle: String { L("Passer en ESL ({n})", ["n": targets.count]) }

    func reload(_ url: URL) {
        if let i = rows.firstIndex(where: { $0.id == url }) { rows[i] = PluginRow(res: checkEligibilitySafe(url)) }
    }

    // MARK: Plan

    func refreshPlan() {
        guard let row = selectedRow, row.status == .compact else { planState = nil; return }
        let url = row.id
        planState = PlanState(url: url)
        let pex = pexInstalled
        Task {
            let result: (CompactPlan?, String?) = await Task.detached(priority: .userInitiated) {
                do { return (try planCompaction(url), nil) } catch { return (nil, "\(error)") }
            }.value
            guard planState?.url == url else { return }
            planState?.plan = result.0
            planState?.error = result.1
            if pex, let plan = result.0, plan.problems.isEmpty {
                let scan: ([PexTool.ScriptRef]?, String?) = await Task.detached(priority: .userInitiated) {
                    do { return (try PexTool.refs(data: url.deletingLastPathComponent(), plugin: url.lastPathComponent), nil) } catch {
                        return (nil, "\(error)")
                    }
                }.value
                guard planState?.url == url else { return }
                planState?.scripts = scan.0
                planState?.scriptsError = scan.1
            }
            planState?.loading = false
            if let st = planState, st.url == url {
                let bad = st.error != nil || !(st.plan?.problems.isEmpty ?? true) || !st.dynamic.isEmpty || st.scriptsError != nil
                if bad { blocked.insert(url) } else { blocked.remove(url) }
            }
        }
    }

    // MARK: Passage en ESL

    func askConfirmation() {
        guard !targets.isEmpty, running == nil else { return }
        confirming = true
    }

    var confirmText: String {
        let t = targets
        let flags = t.filter { $0.status == .eligible }.count, compacts = t.count - flags
        var parts: [String] = []
        if flags > 0 { parts.append(P(flags, "{n} plugin éligible sera marqué ESL.", "{n} plugins éligibles seront marqués ESL.")) }
        if compacts > 0 {
            parts.append(P(compacts, "{n} plugin sera compacté puis marqué ESL, avec ses plugins dépendants et ses scripts.",
                           "{n} plugins seront compactés puis marqués ESL, avec leurs plugins dépendants et leurs scripts."))
        }
        parts.append(keepBackup ? L("Une copie .bak de chaque fichier est posée à côté de lui.") : L("Aucune copie .bak ne sera posée à côté des fichiers."))
        parts.append(L("Tout se défait depuis l'Historique."))
        return parts.joined(separator: "\n\n")
    }

    func apply() {
        let todo = targets
        guard !todo.isEmpty, running == nil else { return }
        let keep = keepBackup, history = history
        let flags = todo.filter { $0.status == .eligible }.map(\.id)
        let compacts = todo.filter { $0.status == .compact }.map(\.id)
        running = Running(title: L("Passage en ESL…"), detail: "", progress: 0)
        Task {
            var errors: [String] = []
            if !flags.isEmpty {
                running?.detail = P(flags.count, "Marquage de {n} plugin", "Marquage de {n} plugins")
                let r = await Task.detached { try? flagPlugins(flags, keepBackup: keep, history: history) }.value
                errors += r?.errors ?? [L("Marquage impossible.")]
                for u in flags { reload(u); if let op = r?.op { done[u] = op } }
            }
            for (i, url) in compacts.enumerated() {
                let name = url.lastPathComponent
                running = Running(title: L("Compactage de {name}…", ["name": name]), detail: L("Lecture du plugin"),
                                  progress: Double(i) / Double(compacts.count))
                let outcome: Result<EslOperation, Error> = await Task.detached {
                    do {
                        let plan = try planCompaction(url)
                        let refs = try PexTool.refs(data: url.deletingLastPathComponent(), plugin: name)
                        let op = try compactPlugin(plan, scripts: refs, keepBackup: keep, history: history) { stage, f in
                            Task { @MainActor in self.progress(stage, f, index: i, of: compacts.count) }
                        }
                        return .success(op)
                    } catch { return .failure(error) }
                }.value
                switch outcome {
                case .success(let op): done[url] = op
                case .failure(let e): errors.append(L("{name} : {reason}", ["name": name, "reason": "\(e)"]))
                }
                reload(url)
                for dep in dependents(of: url) { reload(url.deletingLastPathComponent().appendingPathComponent(dep)) }
            }
            running = nil
            operations = history.list()
            refreshPlan()
            if !errors.isEmpty { failure = errors.prefix(10).joined(separator: "\n\n") }
        }
    }

    private func progress(_ stage: CompactStage, _ f: Double, index: Int, of count: Int) {
        guard running != nil else { return }
        running?.detail = switch stage {
        case .plugin: L("Renumérotation des FormID du plugin")
        case .dependents: L("Mise à jour des plugins dépendants")
        case .assets: L("Renommage des visages et des voix")
        case .scripts: L("pex corrige les scripts Papyrus")
        case .verify: L("Vérification")
        }
        running?.progress = (Double(index) + f) / Double(max(count, 1))
    }

    // MARK: Historique

    func undo(_ op: EslOperation) {
        guard running == nil else { return }
        if let why = history.blocker(for: op) { failure = why; return }
        running = Running(title: L("Annulation…"), detail: op.plugins.joined(separator: ", "), progress: 0.5)
        let history = history
        Task {
            let r: String? = await Task.detached { do { _ = try history.undo(op); return nil } catch { return "\(error)" } }.value
            running = nil
            operations = history.list()
            for s in op.saved { reload(URL(fileURLWithPath: s.original)) }
            for (u, o) in done where o.id == op.id { done[u] = nil }
            refreshPlan()
            if let r { failure = L("Annulation incomplète :") + "\n" + r } else { notice = L("Opération annulée : les fichiers sont revenus à leur état d'avant.") }
        }
    }

    // MARK: pex

    func installPex() {
        guard pexProgress == nil else { return }
        pexProgress = 0
        pexError = nil
        Task {
            do {
                try await PexTool.install { p in Task { @MainActor in self.pexProgress = p } }
            } catch {
                pexError = "\(error)"
            }
            pexProgress = nil
            pexInstalled = PexTool.isInstalled
            refreshPlan()
        }
    }

    func removePex() {
        PexTool.remove()
        pexInstalled = PexTool.isInstalled
        refreshPlan()
    }

    // MARK: Langue

    /// Choix mémorisé (« auto » ou un code) ; le changement passe par le délégué (menus à refaire).
    var languageChoice: String { Config.choice(config) }
    var chooseLanguage: ((String) -> Void)?

    func retranslate() {
        tick += 1
        rows = rows.map { PluginRow(res: checkEligibilitySafe($0.id)) }
        refreshPlan()
    }
}
