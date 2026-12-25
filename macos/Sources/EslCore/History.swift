// Historique des opérations d'eSLIFY, et leur annulation. Avant toute écriture, chaque fichier modifié est copié dans
// ~/Library/Application Support/eSLIFY/historique/<opération>/ ; les renommages et les journaux de pex y sont notés.
// Annuler remet les scripts (pex), défait les renommages et recopie les fichiers d'origine : tout se défait, même
// sans les copies .bak posées à côté des plugins.

import Foundation

public struct EslOperation: Codable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case flag, compact }
    public struct Saved: Codable, Sendable {
        public var original: String
        public var copy: String
    }

    public var id: String
    public var date: Date
    public var kind: Kind
    public var plugins: [String]
    public var moved = 0
    public var dependents = 0
    public var scripts = 0
    public var saved: [Saved] = []
    public var renames: [AssetRename] = []
    public var journals: [String] = []
    // Détail montré après coup (vue « Fait ») ; absent des opérations enregistrées avant la 2.1.2
    /// Plage des FormID propres après compactage (« 0x800 – 0x861 »).
    public var range: String?
    /// Premiers FormID déplacés, « ancien → nouveau   EDID (TYPE) ».
    public var samples: [String]?
    /// Noms des plugins dépendants mis à jour, des scripts corrigés.
    public var dependentNames: [String]?
    public var scriptNames: [String]?
    /// Copies .bak posées à côté des fichiers.
    public var backups: Bool?
    public var undone: Date?
}

public final class History: @unchecked Sendable {
    public let root: URL
    public init(root: URL = Config.defaultURL.deletingLastPathComponent().appendingPathComponent("historique")) { self.root = root }

    func folder(_ id: String) -> URL { root.appendingPathComponent(id) }

    /// Nouvelle opération (dossier créé), identifiant daté et unique.
    func begin(_ kind: EslOperation.Kind, plugins: [String], now: Date = Date()) throws -> EslOperation {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        let id = f.string(from: now) + "-" + UUID().uuidString.prefix(6).lowercased()
        try FileManager.default.createDirectory(at: folder(id), withIntermediateDirectories: true)
        return EslOperation(id: id, date: now, kind: kind, plugins: plugins)
    }

    /// Copie un fichier dans le dossier de l'opération avant de le modifier.
    func save(_ url: URL, in op: inout EslOperation) throws {
        let name = "\(op.saved.count + 1)-" + url.lastPathComponent
        try FileManager.default.copyItem(at: url, to: folder(op.id).appendingPathComponent(name))
        op.saved.append(.init(original: url.path, copy: name))
    }

    func write(_ op: EslOperation) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        enc.dateEncodingStrategy = .millisecondsSince1970
        try enc.encode(op).write(to: folder(op.id).appendingPathComponent("operation.json"), options: .atomic)
    }

    /// Opérations, la plus récente d'abord.
    public func list() -> [EslOperation] {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .millisecondsSince1970
        let ids = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        return ids.compactMap { id in
            (try? Data(contentsOf: folder(id).appendingPathComponent("operation.json"))).flatMap { try? dec.decode(EslOperation.self, from: $0) }
        }.sorted { $0.date > $1.date }
    }

    /// Pourquoi une opération ne peut pas encore être annulée (nil : elle peut). Une opération plus récente, non
    /// annulée, qui a touché les mêmes fichiers ou scripts, doit l'être d'abord : remettre la copie d'avant
    /// l'ancienne effacerait son travail et laisserait des références vers des FormID qui n'existent plus.
    public func blocker(for op: EslOperation) -> String? {
        let files = Set(op.saved.map(\.original)), scripts = Set(op.scriptNames ?? [])
        let later = list().filter {
            $0.id != op.id && $0.undone == nil && $0.date > op.date
                && (!files.isDisjoint(with: $0.saved.map(\.original)) || !scripts.isDisjoint(with: $0.scriptNames ?? []))
        }
        guard !later.isEmpty else { return nil }
        return L("Annulez d'abord les opérations plus récentes qui ont modifié les mêmes fichiers : {names}.",
                 ["names": later.flatMap(\.plugins).joined(separator: ", ")])
    }

    /// Défait une opération : scripts (journaux de pex, du dernier au premier), renommages, puis fichiers d'origine.
    /// Les erreurs sont rassemblées : on remet tout ce qui peut l'être.
    public func undo(_ op: EslOperation) throws -> EslOperation {
        if let why = blocker(for: op) { throw PluginError(why) }
        var errors: [String] = []
        let dir = folder(op.id)
        for j in op.journals.reversed() {
            do { try PexTool.undo(journal: dir.appendingPathComponent(j)) } catch { errors.append("\(error)") }
        }
        let fm = FileManager.default
        for r in op.renames.reversed() where fm.fileExists(atPath: r.to) {
            do { try fm.moveItem(atPath: r.to, toPath: r.from) } catch { errors.append(error.localizedDescription) }
        }
        for s in op.saved.reversed() {
            do { try replace(URL(fileURLWithPath: s.original), with: dir.appendingPathComponent(s.copy)) } catch {
                errors.append(L("{name} : {reason}", ["name": (s.original as NSString).lastPathComponent, "reason": error.localizedDescription]))
            }
        }
        var done = op
        done.undone = Date()
        try? write(done)
        if !errors.isEmpty { throw PluginError(errors.joined(separator: "\n")) }
        return done
    }
}

/// Remplace `target` par une copie de `source` (écriture à côté puis échange : jamais de fichier à moitié écrit).
func replace(_ target: URL, with source: URL) throws {
    let tmp = target.deletingLastPathComponent().appendingPathComponent(".eslify-" + UUID().uuidString)
    try FileManager.default.copyItem(at: source, to: tmp)
    _ = try FileManager.default.replaceItemAt(target, withItemAt: tmp)
}

/// Écrit `data` à la place de `target`, de la même façon.
func replace(_ target: URL, with data: Data) throws {
    let tmp = target.deletingLastPathComponent().appendingPathComponent(".eslify-" + UUID().uuidString)
    try data.write(to: tmp)
    if let attrs = try? FileManager.default.attributesOfItem(atPath: target.path), let perm = attrs[.posixPermissions] {
        try? FileManager.default.setAttributes([.posixPermissions: perm], ofItemAtPath: tmp.path)
    }
    _ = try FileManager.default.replaceItemAt(target, withItemAt: tmp)
}

// MARK: Opérations

/// Marque des plugins éligibles comme ESL (4 octets chacun), avec copie dans l'historique (et .bak si demandé).
public func flagPlugins(_ urls: [URL], keepBackup: Bool, history: History) throws -> (op: EslOperation, errors: [String]) {
    var op = try history.begin(.flag, plugins: urls.map(\.lastPathComponent))
    op.backups = keepBackup
    var errors: [String] = []
    var flagged: [String] = []
    for url in urls {
        do {
            try history.save(url, in: &op)
            if keepBackup { try backup(url) }
            if try inspectAndFlagESL(url, applyFix: true).modified { flagged.append(url.lastPathComponent) }
        } catch {
            errors.append(L("{name} : {reason}", ["name": url.lastPathComponent, "reason": "\(error)"]))
        }
    }
    op.plugins = flagged
    try history.write(op)
    return (op, errors)
}

/// Étapes du compactage, pour la barre d'avancement.
public enum CompactStage: Sendable { case plugin, dependents, assets, scripts, verify }

/// Compacte un plugin d'après son plan, met à jour ses dépendants, ses fichiers nommés par FormID et les scripts
/// (`scripts` : appels trouvés par pex, vides s'il n'y en a pas), pose le drapeau ESL, puis vérifie tout.
/// Au moindre échec, tout ce qui a été écrit est défait avant de lever l'erreur.
public func compactPlugin(_ plan: CompactPlan, scripts: [PexTool.ScriptRef], keepBackup: Bool, history: History,
                          progress: @Sendable (CompactStage, Double) -> Void = { _, _ in }) throws -> EslOperation {
    guard plan.problems.isEmpty, !plan.map.isEmpty else { throw PluginError(plan.problems.first ?? L("Rien à compacter.")) }
    let objects = plan.objectMap
    let affected = scripts.filter { $0.formID.map { objects[$0 & 0xFFFFFF] != nil } ?? false }
    if !affected.isEmpty && !PexTool.isInstalled { throw PexTool.Failure.run(L("pex n'est pas installé.")) }
    if scripts.contains(where: { $0.formID == nil }) {
        throw PluginError(L("Un script calcule le FormID pendant le jeu : pex ne peut pas le corriger."))
    }

    var op = try history.begin(.compact, plugins: [plan.url.lastPathComponent])
    op.moved = plan.moved.count
    op.dependents = plan.dependents.count
    op.dependentNames = plan.dependents.map(\.url.lastPathComponent)
    op.backups = keepBackup
    func hx(_ v: UInt32) -> String { "0x" + String(v & 0xFFFFFF, radix: 16, uppercase: true) }
    if let r = plan.afterRange { op.range = "\(hx(r.0)) – \(hx(r.1))" }
    op.samples = plan.moved.prefix(3).map { "\(hx($0.old).padding(toLength: 9, withPad: " ", startingAt: 0)) → \(hx($0.new))   \($0.editorID.isEmpty ? "—" : $0.editorID) (\($0.sig))" }
    let data = plan.url.deletingLastPathComponent()
    do {
        // Copies d'abord (historique, et .bak à côté si demandé), puis écritures
        for url in [plan.url] + plan.dependents.map(\.url) {
            try history.save(url, in: &op)
            if keepBackup { try backup(url) }
        }
        try history.write(op)
        progress(.plugin, 0.1)
        let original = try Data(contentsOf: plan.url)
        try replace(plan.url, with: try remapPlugin(original, map: plan.map, setESL: true).data)
        progress(.dependents, 0.3)
        for dep in plan.dependents {
            try replace(dep.url, with: try remapPlugin(try Data(contentsOf: dep.url), map: dep.map).data)
        }
        progress(.assets, 0.45)
        for r in plan.assets.renames {
            try FileManager.default.moveItem(atPath: r.from, toPath: r.to)
            op.renames.append(r)
        }
        try history.write(op)
        progress(.scripts, 0.55)
        if !affected.isEmpty {
            let res = try PexTool.patch(data: data, plugin: plan.url.lastPathComponent, objects: objects, keep: history.folder(op.id))
            op.journals = res.journals.map(\.lastPathComponent)
            op.scripts = Set(res.patched).count
            op.scriptNames = Set(res.patched.map { ($0 as NSString).lastPathComponent }).sorted()
            try history.write(op)
        }
        progress(.verify, 0.85)
        try verifyCompaction(plan, scriptsChecked: !affected.isEmpty)
        progress(.verify, 1)
        try history.write(op)
        return op
    } catch {
        _ = try? history.undo(op)
        try? FileManager.default.removeItem(at: history.folder(op.id))
        throw error
    }
}

/// Après compactage : plugin marqué ESL et éligible, plus aucun ancien FormID dans le plugin, ses dépendants et les scripts.
func verifyCompaction(_ plan: CompactPlan, scriptsChecked: Bool) throws {
    let after = try checkEligibility(plan.url, dependents: [])
    guard after.alreadyESL, (after.maxObject ?? 0) <= ESL_MAX_OBJECT else {
        throw PluginError(L("Vérification : {name} n'est pas éligible après compactage.", ["name": plan.url.lastPathComponent]))
    }
    let left = try countFormIDs(try Data(contentsOf: plan.url), Set(plan.map.keys))
    guard left == 0 else {
        throw PluginError(L("Vérification : {n} ancien(s) FormID restent dans {name}.", ["n": left, "name": plan.url.lastPathComponent]))
    }
    for dep in plan.dependents {
        let n = try countFormIDs(try Data(contentsOf: dep.url), Set(dep.map.keys))
        guard n == 0 else { throw PluginError(L("Vérification : {n} ancien(s) FormID restent dans {name}.", ["n": n, "name": dep.url.lastPathComponent])) }
    }
    if scriptsChecked {
        let objects = plan.objectMap
        let still = try PexTool.refs(data: plan.url.deletingLastPathComponent(), plugin: plan.url.lastPathComponent)
            .filter { $0.formID.map { objects[$0 & 0xFFFFFF] != nil } ?? false }
        guard still.isEmpty else {
            throw PluginError(L("Vérification : {n} appel(s) de script visent encore les anciens FormID.", ["n": still.count]))
        }
    }
}
