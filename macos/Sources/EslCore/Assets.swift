// Fichiers du jeu nommés d'après un FormID : visages précalculés (FaceGen) des PNJ et répliques enregistrées (voix) des
// dialogues. Quand le compactage renumérote ces enregistrements, les fichiers lâches sont renommés ; rangés dans une
// archive .bsa, ils ne peuvent pas l'être et le compactage est refusé. Les réglages SKSE en texte (SPID, KID, BOS…) qui
// citent le plugin sont seulement signalés : eSLIFY ne les modifie pas.

import Foundation

/// Fichier à renommer (chemins absolus).
public struct AssetRename: Codable, Equatable, Sendable {
    public var from: String
    public var to: String
}

public struct AssetPlan: Sendable {
    public var renames: [AssetRename] = []
    /// Réglages en texte qui citent le plugin : à vérifier à la main.
    public var configs: [URL] = []
    public var problems: [String] = []
}

/// Fichiers (chemins relatifs, en minuscules → chemin réel) d'un dossier, en profondeur, sans suivre les liens.
func listFiles(_ dir: URL, limit: Int = 200_000) -> [String: URL] {
    var out: [String: URL] = [:]
    guard let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { return out }
    let base = dir.standardizedFileURL.path.count + 1
    for case let u as URL in e {
        guard (try? u.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
        out[String(u.standardizedFileURL.path.dropFirst(base)).lowercased()] = u
        if out.count >= limit { break }
    }
    return out
}

/// Sous-dossier `path` (composants comparés sans casse) de `root`, s'il existe.
func findDir(_ root: URL, _ path: [String]) -> URL? {
    var cur = root
    for comp in path {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: cur.path),
              let hit = names.first(where: { $0.lowercased() == comp.lowercased() }) else { return nil }
        cur = cur.appendingPathComponent(hit)
    }
    return cur
}

let FACEGEOM = ["meshes", "actors", "character", "facegendata", "facegeom"]
let FACETINT = ["textures", "actors", "character", "facegendata", "facetint"]
let VOICE = ["sound", "voice"]

func hex8(_ obj: UInt32) -> String { String(format: "%08X", obj) }

/// Renommages et refus pour les fichiers nommés d'après les FormID déplacés, dans le dossier du plugin (Data).
func planAssets(for plan: CompactPlan) -> AssetPlan {
    var out = AssetPlan()
    let data = plan.url.deletingLastPathComponent()
    let plugin = plan.url.lastPathComponent
    let objects = plan.objectMap

    // Visages : <Data>/meshes/…/facegeom/<plugin>/<FormID>.nif et textures/…/facetint/<plugin>/<FormID>.dds
    let npcs = Set(plan.movedNPCs)
    if !npcs.isEmpty {
        for (path, ext) in [(FACEGEOM, "nif"), (FACETINT, "dds")] {
            guard let dir = findDir(data, path + [plugin]) else { continue }
            let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
            for name in names {
                let stem = (name as NSString).deletingPathExtension
                guard (name as NSString).pathExtension.lowercased() == ext, stem.count == 8, let v = UInt32(stem, radix: 16),
                      npcs.contains(v & 0xFFFFFF), let new = objects[v & 0xFFFFFF] else { continue }
                out.renames.append(AssetRename(from: dir.appendingPathComponent(name).path,
                                               to: dir.appendingPathComponent(hex8(new) + "." + (name as NSString).pathExtension).path))
            }
        }
    }
    // Voix : <Data>/sound/voice/<plugin>/<type de voix>/<…>_<FormID de la réplique>_<n>.fuz|xwm|wav|lip
    let infos = Set(plan.movedINFOs)
    if !infos.isEmpty, let dir = findDir(data, VOICE + [plugin]) {
        let pattern = try! NSRegularExpression(pattern: "_([0-9A-Fa-f]{8})_(\\d+)\\.(fuz|xwm|wav|lip)$", options: [.caseInsensitive])
        for (_, file) in listFiles(dir) {
            let name = file.lastPathComponent
            guard let m = pattern.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
                  let r = Range(m.range(at: 1), in: name), let v = UInt32(name[r], radix: 16),
                  infos.contains(v & 0xFFFFFF), let new = objects[v & 0xFFFFFF] else { continue }
            let renamed = name.replacingCharacters(in: r, with: hex8(new))
            out.renames.append(AssetRename(from: file.path, to: file.deletingLastPathComponent().appendingPathComponent(renamed).path))
        }
    }
    for r in out.renames where FileManager.default.fileExists(atPath: r.to) {
        out.problems.append(L("Le fichier {name} existe déjà : renommage impossible.", ["name": (r.to as NSString).lastPathComponent]))
    }
    // Archives du plugin (<nom>.bsa, <nom> - Textures.bsa) qui rangent ces visages ou ces voix : non modifiables
    if !npcs.isEmpty || !infos.isEmpty {
        let stem = (plugin as NSString).deletingPathExtension.lowercased()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: data.path)) ?? []
        for name in names where name.lowercased().hasSuffix(".bsa") && name.lowercased().hasPrefix(stem) {
            let folders = (try? bsaFolders(data.appendingPathComponent(name))) ?? []
            let p = plugin.lowercased()
            var prefixes: [String] = []
            if !npcs.isEmpty { prefixes += [FACEGEOM, FACETINT].map { $0.joined(separator: "\\") + "\\" + p } }
            if !infos.isEmpty { prefixes.append(VOICE.joined(separator: "\\") + "\\" + p) }
            let hit = folders.contains { f in prefixes.contains { f.hasPrefix($0) } }
            if hit {
                out.problems.append(L("Des visages ou des voix nommés d'après ces FormID sont rangés dans {archive} : eSLIFY ne réécrit pas les archives.",
                                      ["archive": name]))
            }
        }
    }
    out.configs = skseConfigs(citing: plugin, in: data)
    return out
}

/// Noms des dossiers (en minuscules, séparateur « \ ») d'une archive BSA de Skyrim SE (v104 ou v105), sans rien décompresser.
func bsaFolders(_ url: URL) throws -> [String] {
    let h = try FileHandle(forReadingFrom: url)
    defer { try? h.close() }
    let head = try h.read(upToCount: 36) ?? Data()
    guard head.count == 36, head.prefix(4) == Data("BSA\0".utf8) else { return [] }
    let version = try head.u32(4), flags = try head.u32(12), folderCount = Int(try head.u32(16))
    guard version == 104 || version == 105, flags & 1 != 0 else { return [] }   // noms de dossiers présents
    let recSize = version == 105 ? 24 : 16
    let recs = try h.read(upToCount: folderCount * recSize) ?? Data()
    var out: [String] = []
    for i in 0..<folderCount {
        let fileCount = Int(try recs.u32(i * recSize + 8))
        guard let len = try h.read(upToCount: 1)?.first, let name = try h.read(upToCount: Int(len)) else { break }
        out.append(decodeCP1252(name.prefix { $0 != 0 }).lowercased())
        _ = try h.read(upToCount: fileCount * 16)
    }
    return out
}

/// Fichiers de réglages SKSE en texte qui citent le plugin : <Data>/*_DISTR.ini, *_KID.ini, *_SWAP.ini…, et
/// <Data>/SKSE/Plugins (ini, json, toml, yaml), 2 Mo au plus chacun.
func skseConfigs(citing plugin: String, in data: URL) -> [URL] {
    let needle = Data(plugin.lowercased().utf8)
    var candidates: [URL] = []
    let fm = FileManager.default
    for name in (try? fm.contentsOfDirectory(atPath: data.path)) ?? [] where name.lowercased().hasSuffix(".ini") && name.contains("_") {
        candidates.append(data.appendingPathComponent(name))
    }
    if let skse = findDir(data, ["SKSE", "Plugins"]) {
        for (rel, u) in listFiles(skse, limit: 20_000) where ["ini", "json", "toml", "yaml", "yml"].contains((rel as NSString).pathExtension) {
            candidates.append(u)
        }
    }
    return candidates.filter { u in
        guard let size = try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 2_000_000,
              let d = try? Data(contentsOf: u) else { return false }
        return Data(d.map { $0 >= 0x41 && $0 <= 0x5A ? $0 + 32 : $0 }).range(of: needle) != nil
    }.sorted { $0.path < $1.path }
}
