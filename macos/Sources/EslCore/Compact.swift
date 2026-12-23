// Compactage des FormID d'un plugin pour qu'il tienne dans la plage des plugins légers (0x800–0xFFF), sans xEdit.
//
// Méthode (mesurée le 23/12/2026 sur de vrais plugins, voir les tests) :
// - les FormID propres hors de la plage reçoivent les numéros libres de 0x800 à 0xFFF, dans l'ordre ; ceux qui y sont
//   déjà gardent le leur ;
// - chaque référence est un FormID complet de 32 bits (octet haut = index du plugin dans les maîtres de celui qui le
//   lit) : on remplace les valeurs exactes de la table, dans l'en-tête de chaque enregistrement, dans les étiquettes des
//   groupes qui portent un FormID (cellules, mondes, sujets de dialogue), et dans les données à des positions alignées
//   sur 4 octets ; VMAD (scripts attachés, où les tailles varient) est décodé champ par champ ;
// - les sous-enregistrements qui ne contiennent jamais de FormID (textes, chemins, empreintes de textures, grilles de
//   hauteurs, bornes) sont exclus : une valeur qui ressemble par hasard à un FormID n'y est jamais touchée ;
// - les plugins dont des enregistrements propres sont des géométries (NAVM, LAND) sont refusés : leurs données mêlent
//   entiers courts et flottants que cette méthode ne sait pas lire sans risque.

import Foundation

/// Sous-enregistrements sans FormID : jamais lus comme tels.
let NO_FORMID: Set<String> = ["EDID", "FULL", "DESC", "ICON", "MICO", "MOD2", "MOD3", "MOD4", "MOD5", "DMDL", "MODT", "MO2T",
                              "MO3T", "MO4T", "MO5T", "DMDT", "MHDT", "OBND", "VHGT", "VNML", "VCLR", "VTXT", "XCLL"]
/// Types d'enregistrements propres que le compactage refuse (géométries).
let BLOB_RECORDS: Set<String> = ["NAVM", "LAND"]
/// Types de groupes dont l'étiquette est un FormID : enfants de monde (1), de cellule (6, 8, 9, 10), de sujet (7).
let FORMID_GROUPS: Set<UInt32> = [1, 6, 7, 8, 9, 10]
let FLAG_COMPRESSED: UInt32 = 0x0004_0000
/// Nombre de numéros de la plage légère (0x800 à 0xFFF).
public let ESL_SLOTS = Int(ESL_MAX_OBJECT - ESL_MIN_OBJECT_OLD + 1)

extension Data {
    func sigString(_ offset: Int) -> String { String(decoding: sig(offset), as: UTF8.self) }

    mutating func putU32(_ offset: Int, _ v: UInt32) {
        let i = startIndex + offset
        self[i] = UInt8(v & 0xFF); self[i + 1] = UInt8(v >> 8 & 0xFF); self[i + 2] = UInt8(v >> 16 & 0xFF); self[i + 3] = UInt8(v >> 24)
    }
}

// MARK: Lecture des enregistrements

/// Un enregistrement (pas un groupe) : position de son en-tête dans le fichier.
struct RecordInfo {
    var sig: String
    var offset: Int
    var size: Int
    var flags: UInt32
    var formID: UInt32
}

/// Sous-enregistrements d'un bloc de données : (signature, début des données, taille). Gère XXXX (taille sur 32 bits).
func subrecords(_ d: Data) throws -> [(sig: String, start: Int, size: Int)] {
    var out: [(String, Int, Int)] = []
    var q = 0
    var big: Int?
    while q + 6 <= d.count {
        let s = d.sigString(q)
        var sz = Int(try d.u16(q + 4))
        if s == "XXXX" {
            big = Int(try d.u32(q + 6))
            q += 6 + sz
            continue
        }
        if let b = big { sz = b; big = nil }
        guard q + 6 + sz <= d.count else { throw PluginError(L("sous-enregistrement {sig} tronqué", ["sig": s])) }
        out.append((s, q + 6, sz))
        q += 6 + sz
    }
    return out
}

/// Données d'un enregistrement, décompressées si besoin.
func recordBody(_ data: Data, _ r: RecordInfo) throws -> Data {
    let raw = data.subdata(in: (data.startIndex + r.offset + 24)..<(data.startIndex + r.offset + 24 + r.size))
    guard r.flags & FLAG_COMPRESSED != 0 else { return raw }
    guard raw.count >= 4 else { throw PluginError(L("enregistrement compressé tronqué")) }
    let expected = Int(try raw.u32(0))
    guard let out = Zlib.inflate(raw.dropFirst(4), expected: expected) else {
        throw PluginError(L("enregistrement {id} : décompression impossible", ["id": String(format: "%08X", r.formID)]))
    }
    return out
}

/// Parcourt les enregistrements (sans entrer dans leurs données) ; `group` reçoit les en-têtes de groupe.
func walk(_ data: Data, record: (RecordInfo) throws -> Void, group: ((Int) throws -> Void)? = nil) throws {
    guard data.sig(0) == TES4 else { throw PluginError(L("Ce n'est pas un plugin Skyrim (en-tête TES4 absent).")) }
    var p = 24 + Int(try data.u32(4))
    while p + 24 <= data.count {
        let s = data.sigString(p)
        let sz = Int(try data.u32(p + 4))
        if s == "GRUP" {
            try group?(p)
            p += 24
            continue
        }
        guard p + 24 + sz <= data.count else { throw PluginError(L("fichier tronqué (octet {offset})", ["offset": p])) }
        try record(RecordInfo(sig: s, offset: p, size: sz, flags: try data.u32(p + 8), formID: try data.u32(p + 12)))
        p += 24 + sz
    }
}

// MARK: VMAD (scripts attachés)

/// Positions (dans `d`, données du sous-enregistrement) des FormID d'objets de VMAD : propriétés des scripts et, pour
/// une quête, scripts des alias et leurs objets. Lève une erreur si la structure ne se lit pas jusqu'au bout.
func vmadFormIDPositions(_ d: Data, recordSig: String) throws -> [Int] {
    var p = 0
    var out: [Int] = []
    func u8() throws -> UInt8 { guard p < d.count else { throw PluginError("VMAD") }; defer { p += 1 }; return d[d.startIndex + p] }
    func u16() throws -> Int { defer { p += 2 }; return Int(try d.u16(p)) }
    func u32() throws -> Int { defer { p += 4 }; return Int(try d.u32(p)) }
    func wstring() throws { let n = try u16(); p += n; guard p <= d.count else { throw PluginError("VMAD") } }
    let version = Int(Int16(bitPattern: UInt16(try u16())))
    let objFormat = Int(Int16(bitPattern: UInt16(try u16())))
    func object(_ fmt: Int) throws {
        guard p + 8 <= d.count else { throw PluginError("VMAD") }
        out.append(fmt == 2 ? p + 4 : p)
        p += 8
    }
    func scripts(_ fmt: Int, _ ver: Int) throws {
        let count = try u16()
        for _ in 0..<count {
            try wstring()
            if ver >= 4 { _ = try u8() }
            let props = try u16()
            for _ in 0..<props {
                try wstring()
                let type = try u8()
                if ver >= 4 { _ = try u8() }
                switch type {
                case 0: break
                case 1: try object(fmt)
                case 2: try wstring()
                case 3, 4: p += 4
                case 5: p += 1
                case 11: for _ in 0..<(try u32()) { try object(fmt) }
                case 12: for _ in 0..<(try u32()) { try wstring() }
                case 13, 14: p += 4 * (try u32())
                case 15: p += try u32()
                default: throw PluginError(L("VMAD : type de propriété inconnu ({t})", ["t": type]))
                }
                guard p <= d.count else { throw PluginError("VMAD") }
            }
        }
    }
    try scripts(objFormat, version)
    // Quête : fragments (sans FormID) puis alias (objet + scripts). Les autres types n'ont pas de FormID après.
    if recordSig == "QUST" && p < d.count {
        _ = try u8()
        let fragments = try u16()
        try wstring()
        for _ in 0..<fragments {
            p += 2 + 2 + 4 + 1
            try wstring(); try wstring()
        }
        let aliases = try u16()
        for _ in 0..<aliases {
            try object(objFormat)
            let aVersion = Int(Int16(bitPattern: UInt16(try u16())))
            let aFormat = Int(Int16(bitPattern: UInt16(try u16())))
            try scripts(aFormat, aVersion)
        }
        guard p == d.count else { throw PluginError(L("VMAD de quête : {n} octet(s) non lus", ["n": d.count - p])) }
    }
    guard p <= d.count else { throw PluginError("VMAD") }
    return out
}

// MARK: Renumérotation

/// Comptes d'une renumérotation : références remplacées dans les données, en-têtes d'enregistrements, étiquettes de groupes.
public struct RemapCounts: Equatable, Sendable {
    public var references = 0
    public var headers = 0
    public var groups = 0
    public var recompressed = 0
    public var total: Int { references + headers + groups }
}

/// Remplace dans `body` (données d'un enregistrement) chaque FormID de `map` aux positions où un FormID peut se trouver.
func remapBody(_ body: inout Data, sig: String, map: [UInt32: UInt32]) throws -> Int {
    var n = 0
    for sub in try subrecords(body) where !NO_FORMID.contains(sub.sig) {
        let positions: [Int]
        if sub.sig == "VMAD" {
            let v = body.subdata(in: (body.startIndex + sub.start)..<(body.startIndex + sub.start + sub.size))
            positions = try vmadFormIDPositions(v, recordSig: sig).map { $0 + sub.start }
        } else {
            positions = Array(stride(from: sub.start, through: sub.start + sub.size - 4, by: 4))
        }
        for i in positions {
            if let new = map[try body.u32(i)] { body.putU32(i, new); n += 1 }
        }
    }
    return n
}

/// Réécrit un plugin entier avec `map` (FormID complets → nouveaux). `setESL` pose aussi le drapeau ESL.
/// Les tailles des enregistrements recompressés et des groupes qui les contiennent sont recalculées.
public func remapPlugin(_ data: Data, map: [UInt32: UInt32], setESL: Bool = false) throws -> (data: Data, counts: RemapCounts) {
    var counts = RemapCounts()
    let headerEnd = 24 + Int(try data.u32(4))
    var header = data.subdata(in: data.startIndex..<(data.startIndex + headerEnd))
    if setESL { header.putU32(8, try header.u32(8) | FLAG_ESL) }
    // En-tête TES4 : ONAM (enregistrements des maîtres remplacés) est une liste de FormID
    var hdrBody = header.subdata(in: (header.startIndex + 24)..<header.endIndex)
    for sub in try subrecords(hdrBody) where sub.sig == "ONAM" {
        for i in stride(from: sub.start, through: sub.start + sub.size - 4, by: 4) {
            if let new = map[try hdrBody.u32(i)] { hdrBody.putU32(i, new); counts.references += 1 }
        }
    }
    header.replaceSubrange((header.startIndex + 24)..<header.endIndex, with: hdrBody)

    var out = Data(capacity: data.count + 1024)
    out.append(header)
    var open: [(outPos: Int, srcEnd: Int)] = []
    func close(upTo p: Int) {
        while let last = open.last, last.srcEnd <= p {
            open.removeLast()
            out.putU32(last.outPos + 4, UInt32(out.count - last.outPos))
        }
    }
    var p = headerEnd
    while p + 24 <= data.count {
        close(upTo: p)
        let s = data.sigString(p)
        let sz = Int(try data.u32(p + 4))
        var head = data.subdata(in: (data.startIndex + p)..<(data.startIndex + p + 24))
        if s == "GRUP" {
            if FORMID_GROUPS.contains(try head.u32(12)), let new = map[try head.u32(8)] { head.putU32(8, new); counts.groups += 1 }
            open.append((out.count, p + sz))
            out.append(head)
            p += 24
            continue
        }
        guard p + 24 + sz <= data.count else { throw PluginError(L("fichier tronqué (octet {offset})", ["offset": p])) }
        let info = RecordInfo(sig: s, offset: p, size: sz, flags: try head.u32(8), formID: try head.u32(12))
        if let new = map[info.formID] { head.putU32(12, new); counts.headers += 1 }
        var stored = data.subdata(in: (data.startIndex + p + 24)..<(data.startIndex + p + 24 + sz))
        var body = try recordBody(data, info)
        let n = try remapBody(&body, sig: s, map: map)
        if n > 0 {
            counts.references += n
            if info.flags & FLAG_COMPRESSED != 0 {
                var packed = Data(count: 4)
                packed.putU32(0, UInt32(body.count))
                packed.append(Zlib.deflate(body))
                stored = packed
                counts.recompressed += 1
            } else {
                stored = body
            }
            head.putU32(4, UInt32(stored.count))
        }
        out.append(head)
        out.append(stored)
        p += 24 + sz
    }
    close(upTo: Int.max)
    return (out, counts)
}

/// Nombre de FormID de `ids` encore présents dans un plugin (en-têtes, groupes, et données à n'importe quelle position).
/// Sert à vérifier qu'une renumérotation n'a rien oublié.
public func countFormIDs(_ data: Data, _ ids: Set<UInt32>) throws -> Int {
    guard !ids.isEmpty else { return 0 }
    var n = 0
    try walk(data, record: { r in
        if ids.contains(r.formID) { n += 1 }
        let body = try recordBody(data, r)
        for sub in try subrecords(body) where !NO_FORMID.contains(sub.sig) && sub.size >= 4 {
            for i in sub.start...(sub.start + sub.size - 4) where ids.contains(try body.u32(i)) { n += 1 }
        }
    }, group: { g in
        if FORMID_GROUPS.contains(try data.u32(g + 12)), ids.contains(try data.u32(g + 8)) { n += 1 }
    })
    return n
}

// MARK: Plan de compactage

/// Un FormID déplacé, avec de quoi le reconnaître (EDID, type).
public struct MovedForm: Equatable, Sendable {
    public var old: UInt32
    public var new: UInt32
    public var sig: String
    public var editorID: String
}

/// Ce que le compactage du plugin changera, calculé à blanc (rien n'est écrit).
public struct CompactPlan: Sendable {
    public var url: URL
    public var masterIndex: Int
    public var ownRecords = 0
    /// FormID complets (octet haut = index du plugin pour lui-même) : ancien → nouveau.
    public var map: [UInt32: UInt32] = [:]
    public var moved: [MovedForm] = []
    public var kept = 0
    /// Plus petit et plus grand objet gardé à sa place (déjà dans la plage).
    public var keptRange: (UInt32, UInt32)?
    public var counts = RemapCounts()
    public var dependents: [DependentPlan] = []
    public var assets = AssetPlan()
    /// Raisons qui empêchent le compactage (vide : possible).
    public var problems: [String] = []

    /// Plage des FormID propres après compactage (gardés et déplacés).
    public var afterRange: (UInt32, UInt32)? {
        guard let n = newRange else { return keptRange }
        guard let k = keptRange else { return n }
        return (min(n.0, k.0), max(n.1, k.1))
    }
    public var newRange: (UInt32, UInt32)? {
        let all = moved.map { $0.new & 0xFFFFFF }
        guard let lo = all.min(), let hi = all.max() else { return nil }
        return (lo, hi)
    }
    /// Table des objets (24 bits bas) : ancien → nouveau, pour pex et les fichiers nommés par FormID.
    public var objectMap: [UInt32: UInt32] {
        Dictionary(uniqueKeysWithValues: map.map { ($0.key & 0xFFFFFF, $0.value & 0xFFFFFF) })
    }
    public var movedNPCs: [UInt32] { moved.filter { $0.sig == "NPC_" }.map { $0.old & 0xFFFFFF } }
    public var movedINFOs: [UInt32] { moved.filter { $0.sig == "INFO" }.map { $0.old & 0xFFFFFF } }
}

/// Plugin qui déclare celui qu'on compacte comme maître : ses références sont renumérotées avec son propre index.
public struct DependentPlan: Sendable {
    public var url: URL
    public var masterIndex: Int
    public var map: [UInt32: UInt32]
    public var counts = RemapCounts()
}

/// Éditeur ID d'un enregistrement (premier EDID), ou chaîne vide.
func editorID(_ body: Data) -> String {
    guard body.count >= 6, body.sigString(0) == "EDID", let n = try? body.u16(4) else { return "" }
    return decodeCP1252(body.prefix(6 + Int(n)).dropFirst(6).prefix { $0 != 0 })
}

/// Index d'un maître dans la liste MAST d'un plugin (nom sans casse), ou nil.
func masterIndex(of name: String, in data: Data) -> Int? {
    guard let masters = try? readMasters(data).masters else { return nil }
    return masters.firstIndex { $0.lowercased() == name.lowercased() }
}

/// Calcule à blanc le compactage d'un plugin : table des FormID, comptes dans le plugin et ses dépendants, fichiers liés.
/// `dependents` : plugins à mettre à jour (par défaut, ceux du même dossier qui le déclarent comme maître).
public func planCompaction(_ url: URL, dependents given: [URL]? = nil) throws -> CompactPlan {
    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    let parsed = try readMasters(data)
    let mi = parsed.masters.count
    var plan = CompactPlan(url: url, masterIndex: mi)
    guard try data.u32(8) & FLAG_ESL == 0 else { plan.problems.append(L("Déjà marqué ESL.")); return plan }
    guard mi < 0xFE else { plan.problems.append(L("Trop de maîtres.")); return plan }

    var own: [(id: UInt32, sig: String, edid: String)] = []
    var cells = 0, blobs: Set<String> = []
    try walk(data, record: { r in
        guard Int(r.formID >> 24) == mi else { return }
        if r.sig == "CELL" || r.sig == "WRLD" { cells += 1 }
        if BLOB_RECORDS.contains(r.sig) { blobs.insert(r.sig) }
        own.append((r.formID, r.sig, editorID(try recordBody(data, r))))
    })
    plan.ownRecords = own.count
    if cells > 0 {
        plan.problems.append(L("Ajoute {n} cellule(s) ou worldspace(s) : le jeu gère mal les nouvelles cellules d'un plugin ESL (modifications perdues, objets qui disparaissent).", ["n": cells]))
    }
    if !blobs.isEmpty {
        plan.problems.append(L("Contient des enregistrements {types} propres (géométrie) : eSLIFY ne les renumérote pas sans risque.",
                               ["types": blobs.sorted().joined(separator: ", ")]))
    }
    if own.count > ESL_SLOTS {
        plan.problems.append(L("{n} enregistrements propres : un plugin léger en accepte {max} au plus.", ["n": own.count, "max": ESL_SLOTS]))
    }
    guard plan.problems.isEmpty else { return plan }

    // Numéros gardés : déjà dans la plage (sous 0x800 seulement avec un en-tête 1.71)
    func inRange(_ obj: UInt32) -> Bool {
        obj <= ESL_MAX_OBJECT && (obj >= ESL_MIN_OBJECT_OLD || parsed.version >= HEDR_VERSION_171)
    }
    let used = Set(own.map { $0.id & 0xFFFFFF }.filter(inRange))
    var free = (ESL_MIN_OBJECT_OLD...ESL_MAX_OBJECT).lazy.filter { !used.contains($0) }.makeIterator()
    for o in own.sorted(by: { $0.id < $1.id }) where !inRange(o.id & 0xFFFFFF) {
        guard let slot = free.next() else {
            plan.problems.append(L("{n} enregistrements propres : un plugin léger en accepte {max} au plus.", ["n": own.count, "max": ESL_SLOTS]))
            return plan
        }
        let new = UInt32(mi) << 24 | slot
        plan.map[o.id] = new
        plan.moved.append(MovedForm(old: o.id, new: new, sig: o.sig, editorID: o.edid))
    }
    plan.kept = own.count - plan.moved.count
    if let lo = used.min(), let hi = used.max() { plan.keptRange = (lo, hi) }
    guard !plan.map.isEmpty else { return plan }

    // À blanc : comptes dans le plugin, puis dans chaque dépendant (avec l'index que celui-ci donne au plugin)
    do {
        plan.counts = try remapPlugin(data, map: plan.map).counts
    } catch {
        plan.problems.append(L("{name} : {reason}", ["name": url.lastPathComponent, "reason": "\(error)"]))
        return plan
    }
    let objects = plan.objectMap
    let deps = given ?? EslCore.dependents(of: url).map { url.deletingLastPathComponent().appendingPathComponent($0) }
    for dep in deps {
        do {
            let d = try Data(contentsOf: dep, options: .mappedIfSafe)
            guard let idx = masterIndex(of: url.lastPathComponent, in: d) else { continue }
            let map = Dictionary(uniqueKeysWithValues: objects.map { (UInt32(idx) << 24 | $0.key, UInt32(idx) << 24 | $0.value) })
            let counts = try remapPlugin(d, map: map).counts
            plan.dependents.append(DependentPlan(url: dep, masterIndex: idx, map: map, counts: counts))
        } catch {
            plan.problems.append(L("{name} : {reason}", ["name": dep.lastPathComponent, "reason": "\(error)"]))
        }
    }
    plan.assets = planAssets(for: plan)
    plan.problems += plan.assets.problems
    return plan
}
