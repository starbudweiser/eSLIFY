// pex (cecell, https://github.com/cecell/skqe-papyrus-tools, GPL-3.0-only) : outils pour les scripts Papyrus compilés.
// Outil FACULTATIF, programme séparé appelé en sous-processus : aucune ligne de son code n'est reprise ici, eSLIFY
// (MIT) n'en dépend pas. Téléchargé seulement sur un clic de l'utilisateur depuis les releases GitHub, empreinte SHA-256
// vérifiée contre SHA256SUMS.txt de la même release ET contre l'empreinte connue de cette version.
//
// Usage : `pex refs <Data> --plugin X --csv` liste les appels GetFormFromFile qui visent le plugin ;
// `pex patch <Data> --plugin X --formids <table>` les renumérote (fichiers lâches et archives), avec un journal ;
// `pex patch --undo <journal>` remet chaque octet.

import CryptoKit
import Foundation

public enum PexTool {
    public static let version = "0.99"
    public static let repoURL = "https://github.com/cecell/skqe-papyrus-tools"
    public static let licenseURL = "https://github.com/cecell/skqe-papyrus-tools/blob/main/LICENSE"
    static let zipName = "pex-0.99-macos-arm64.zip"
    /// Empreinte du zip publiée dans SHA256SUMS.txt de la release v0.99 (vérifiée le 22/12/2026).
    static let knownZipSHA = "1554216308e3631ec47f78e1440a373c556a860c5c112cd3c4239edc4cf2626c"
    /// Taille du zip à télécharger (2 573 080 octets).
    public static let downloadSize: Int64 = 2_573_080
    static var releaseBase: String { "\(repoURL)/releases/download/v\(version)/" }

    /// Dossier d'installation : ~/Library/Application Support/eSLIFY/tools/pex (ESLIFY_PEX_DIR pour les essais).
    public static var installDir: URL {
        if let o = ProcessInfo.processInfo.environment["ESLIFY_PEX_DIR"], !o.isEmpty { return URL(fileURLWithPath: o) }
        return Config.defaultURL.deletingLastPathComponent().appendingPathComponent("tools/pex")
    }

    /// Exécutable installé, ou nil (eSLIFY marque alors les plugins éligibles, sans compacter).
    public static var executable: URL? {
        let p = installDir.appendingPathComponent("pex")
        return FileManager.default.isExecutableFile(atPath: p.path) ? p : nil
    }
    public static var isInstalled: Bool { executable != nil }

    /// Place occupée par l'installation.
    public static var installedSize: Int64 {
        listFiles(installDir).values.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    public enum Failure: Error, CustomStringConvertible {
        case download(String), checksum, unpack(String), run(String)
        public var description: String {
            switch self {
            case .download(let m): return L("Téléchargement impossible : {m}", ["m": m])
            case .checksum: return L("L'empreinte du fichier téléchargé ne correspond pas à celle publiée : fichier rejeté.")
            case .unpack(let m): return L("Décompression impossible : {m}", ["m": m])
            case .run(let m): return m
            }
        }
    }

    public static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Empreinte de `file` dans un SHA256SUMS.txt (« <hex>  <nom> » par ligne).
    public static func publishedSHA(_ sums: String, file: String) -> String? {
        for line in sums.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            if parts.count >= 2, parts.last.map({ $0.trimmingCharacters(in: CharacterSet(charactersIn: "*")) }) == file {
                return String(parts[0]).lowercased()
            }
        }
        return nil
    }

    /// Le zip est-il celui de la release ? Il doit avoir l'empreinte publiée, et celle-ci doit être l'empreinte connue.
    public static func verify(zip: Data, sums: String) -> Bool {
        guard let published = publishedSHA(sums, file: zipName) else { return false }
        return published == knownZipSHA && sha256(zip) == published
    }

    /// Télécharge, vérifie puis installe pex. `progress` reçoit 0…1.
    public static func install(progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        func get(_ url: String) async throws -> Data {
            do {
                let (data, resp) = try await URLSession.shared.data(from: URL(string: url)!)
                guard let h = resp as? HTTPURLResponse, h.statusCode == 200 else {
                    throw Failure.download("HTTP \((resp as? HTTPURLResponse)?.statusCode ?? 0)")
                }
                return data
            } catch let f as Failure { throw f } catch { throw Failure.download(error.localizedDescription) }
        }
        progress(0.05)
        let sums = String(decoding: try await get(releaseBase + "SHA256SUMS.txt"), as: UTF8.self)
        progress(0.15)
        let zip = try await get(releaseBase + zipName)
        progress(0.8)
        guard verify(zip: zip, sums: sums) else { throw Failure.checksum }
        try unpack(zip)
        progress(1)
    }

    /// Installe pex depuis un zip déjà vérifié : décompression à part, essai, puis remplacement de l'installation.
    static func unpack(_ zip: Data) throws {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("eslify-pex-" + UUID().uuidString)
        defer { try? fm.removeItem(at: work) }
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        let zpath = work.appendingPathComponent(zipName)
        try zip.write(to: zpath)
        let out = work.appendingPathComponent("x")
        let r = run(URL(fileURLWithPath: "/usr/bin/ditto"), ["-x", "-k", zpath.path, out.path], timeout: 60)
        guard r.status == 0 else { throw Failure.unpack(String(r.stderr.prefix(200))) }
        guard let bin = listFiles(out).first(where: { $0.value.lastPathComponent == "pex" })?.value else {
            throw Failure.unpack(L("exécutable absent du zip"))
        }
        let dir = bin.deletingLastPathComponent()
        try? fm.removeItem(at: installDir)
        try fm.createDirectory(at: installDir, withIntermediateDirectories: true)
        for name in ["pex", "LICENSE", "README.md", "THIRD_PARTY_NOTICES.md", "LICENSES"] {
            let src = dir.appendingPathComponent(name)
            if fm.fileExists(atPath: src.path) { try fm.copyItem(at: src, to: installDir.appendingPathComponent(name)) }
        }
        let exe = installDir.appendingPathComponent("pex")
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
        _ = run(URL(fileURLWithPath: "/usr/bin/xattr"), ["-d", "com.apple.quarantine", exe.path], timeout: 10)
        guard run(exe, ["help"], timeout: 20).status == 0 else {
            try? fm.removeItem(at: installDir)
            throw Failure.unpack(L("pex ne se lance pas sur ce Mac"))
        }
    }

    /// Retire pex (les fichiers du jeu ne sont jamais touchés).
    public static func remove() { try? FileManager.default.removeItem(at: installDir) }

    // MARK: Sous-processus

    public struct Output: Sendable { public var status: Int32; public var stdout: String; public var stderr: String }

    /// Lance `exe args` sans shell, sorties lues en continu, arrêt après `timeout` s.
    public static func run(_ exe: URL, _ args: [String], cwd: URL? = nil, timeout: TimeInterval = 600) -> Output {
        let p = Process()
        p.executableURL = exe
        p.arguments = args
        if let cwd { p.currentDirectoryURL = cwd }
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice
        let lock = NSLock()
        var o = Data(), e = Data()
        out.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; lock.lock(); o.append(d); lock.unlock() }
        err.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; lock.lock(); e.append(d); lock.unlock() }
        do { try p.run() } catch { return Output(status: -1, stdout: "", stderr: error.localizedDescription) }
        let deadline = Date().addingTimeInterval(timeout)
        while p.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.02) }
        if p.isRunning { p.terminate(); p.waitUntilExit() }
        out.fileHandleForReading.readabilityHandler = nil
        err.fileHandleForReading.readabilityHandler = nil
        let restO = out.fileHandleForReading.readDataToEndOfFile(), restE = err.fileHandleForReading.readDataToEndOfFile()
        lock.lock(); o.append(restO); e.append(restE); lock.unlock()
        return Output(status: p.terminationStatus, stdout: String(decoding: o, as: UTF8.self), stderr: String(decoding: e, as: UTF8.self))
    }

    // MARK: Références des scripts

    /// Un appel de script qui demande un FormID du plugin par son numéro.
    public struct ScriptRef: Equatable, Sendable {
        public var file: String
        public var function: String
        public var kind: String
        /// FormID écrit dans le script (nil : calculé pendant le jeu, pex ne peut pas le corriger).
        public var formID: UInt32?
        /// Nom du script (sans dossier ni archive).
        public var script: String {
            let f = file.split(separator: ":").last.map(String.init) ?? file
            return f.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? f
        }
        /// Archive qui le contient (« X.bsa »), ou nil pour un fichier lâche.
        public var archive: String? {
            guard let r = file.range(of: ".bsa:", options: .caseInsensitive) else { return nil }
            return String(file[..<r.upperBound].dropLast()).split(separator: "/").last.map(String.init)
        }
    }

    /// Découpe une ligne CSV (guillemets doublés).
    static func csvFields(_ line: Substring) -> [String] {
        var out: [String] = [], cur = "", quoted = false
        var it = line.makeIterator()
        while let c = it.next() {
            if quoted {
                if c == "\"" { quoted = false } else { cur.append(c) }
            } else if c == "\"" {
                if !cur.isEmpty { cur.append(c) }
                quoted = true
            } else if c == "," {
                out.append(cur); cur = ""
            } else {
                cur.append(c)
            }
        }
        out.append(cur)
        return out
    }

    /// Lit la sortie CSV de `pex refs` (colonnes file, …, function, ip, callee, kind, formIdHex, plugin…).
    public static func parseRefs(_ csv: String) -> [ScriptRef] {
        var lines = csv.split(whereSeparator: \.isNewline)
        guard let head = lines.first else { return [] }
        let cols = csvFields(head)
        lines.removeFirst()
        guard let iFile = cols.firstIndex(of: "file"), let iFn = cols.firstIndex(of: "function"),
              let iKind = cols.firstIndex(of: "kind"), let iId = cols.firstIndex(of: "formIdHex") else { return [] }
        return lines.compactMap { l in
            let f = csvFields(l)
            guard f.count > max(iFile, iFn, iKind, iId) else { return nil }
            return ScriptRef(file: f[iFile], function: f[iFn], kind: f[iKind], formID: f[iId].isEmpty ? nil : UInt32(f[iId], radix: 16))
        }
    }

    /// Appels des scripts de `data` (fichiers lâches et archives) qui visent `plugin`.
    public static func refs(data: URL, plugin: String) throws -> [ScriptRef] {
        guard let exe = executable else { throw Failure.run(L("pex n'est pas installé.")) }
        let r = run(exe, ["refs", data.path, "--plugin", plugin, "--csv"], cwd: data)
        guard r.status == 0 || !r.stdout.isEmpty else {
            throw Failure.run(L("pex refs a échoué : {err}", ["err": String(r.stderr.prefix(300))]))
        }
        return parseRefs(r.stdout)
    }

    // MARK: Renumérotation et annulation

    /// Résultat d'un `pex patch` : scripts modifiés, journaux (à garder pour l'annulation).
    public struct PatchResult: Sendable {
        public var patched: [String] = []
        public var edits = 0
        public var journals: [URL] = []
    }

    /// Lit la sortie de `pex patch` (lignes `EDIT|…`, `PATCHED|fichier|…`, `JOURNAL|dossier|journal|…`).
    public static func parsePatch(_ out: String, cwd: URL) -> PatchResult {
        var res = PatchResult()
        for line in out.split(whereSeparator: \.isNewline) {
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            switch f.first {
            case "EDIT": res.edits += 1
            case "PATCHED" where f.count > 1: res.patched.append(f[1])
            case "JOURNAL" where f.count > 2:
                res.journals.append(f[2].hasPrefix("/") ? URL(fileURLWithPath: f[2]) : cwd.appendingPathComponent(f[2]))
            default: break
            }
        }
        return res
    }

    /// Journaux de pex déjà présents dans `data` (d'une autre opération) : on les met de côté le temps de la nôtre.
    static func existingJournals(_ data: URL) -> [URL] {
        var out: [URL] = []
        if let scripts = findDir(data, ["Scripts"]) {
            let j = scripts.appendingPathComponent("pexpatch.journal")
            if FileManager.default.fileExists(atPath: j.path) { out.append(j) }
        }
        for name in (try? FileManager.default.contentsOfDirectory(atPath: data.path)) ?? [] where name.hasSuffix(".pexpatch.journal") {
            out.append(data.appendingPathComponent(name))
        }
        return out
    }

    /// Renumérote dans les scripts de `data` les appels qui visent `plugin`, selon `objects` (24 bits bas, ancien → nouveau).
    /// Les journaux de pex sont déplacés dans `keep` (dossier de l'opération) ; ceux d'avant sont remis en place.
    public static func patch(data: URL, plugin: String, objects: [UInt32: UInt32], keep: URL) throws -> PatchResult {
        guard let exe = executable else { throw Failure.run(L("pex n'est pas installé.")) }
        let fm = FileManager.default
        try fm.createDirectory(at: keep, withIntermediateDirectories: true)
        let table = keep.appendingPathComponent("formids.txt")
        try objects.sorted { $0.key < $1.key }.map { String(format: "0x%06X:0x%06X", $0.key, $0.value) }
            .joined(separator: "\n").appending("\n").write(to: table, atomically: true, encoding: .utf8)
        // Journaux d'une opération précédente : mis de côté, puis remis
        var aside: [(URL, URL)] = []
        for j in existingJournals(data) {
            let tmp = j.deletingLastPathComponent().appendingPathComponent(".eslify-aside-" + UUID().uuidString)
            try fm.moveItem(at: j, to: tmp)
            aside.append((j, tmp))
        }
        defer { for (orig, tmp) in aside { try? fm.moveItem(at: tmp, to: orig) } }
        let r = run(exe, ["patch", data.path, "--plugin", plugin, "--formids", table.path, "--log", keep.appendingPathComponent("pex.log").path],
                    cwd: keep)
        var res = parsePatch(r.stdout, cwd: keep)
        var kept: [URL] = []
        for (i, j) in res.journals.enumerated() where fm.fileExists(atPath: j.path) {
            let dest = keep.appendingPathComponent("journal-\(i + 1).pexpatch.journal")
            try fm.moveItem(at: j, to: dest)
            kept.append(dest)
        }
        res.journals = kept
        guard r.status == 0 else {
            for j in kept { _ = run(exe, ["patch", "--undo", j.path], cwd: keep) }
            throw Failure.run(L("pex patch a échoué : {err}", ["err": String((r.stderr.isEmpty ? r.stdout : r.stderr).suffix(400))]))
        }
        return res
    }

    /// Remet les scripts comme avant, d'après un journal gardé.
    public static func undo(journal: URL) throws {
        guard let exe = executable else { throw Failure.run(L("pex n'est pas installé : il faut le réinstaller pour remettre les scripts.")) }
        let r = run(exe, ["patch", "--undo", journal.path], cwd: journal.deletingLastPathComponent())
        guard r.status == 0 else {
            throw Failure.run(L("Annulation des scripts impossible : {err}", ["err": String((r.stderr.isEmpty ? r.stdout : r.stderr).suffix(400))]))
        }
    }
}
