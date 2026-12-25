// Compactage des FormID : plugins fabriqués octet par octet (références alignées, VMAD, groupes de dialogue,
// enregistrements compressés, dépendants, visages), opération complète puis annulation à l'octet près.
// Essai sur de vrais plugins (copies) : ESLIFY_REAL_PLUGINS=<dossier> ; avec pex, ESLIFY_PEX_DIR=<dossier de pex>.

import Foundation
import XCTest
@testable import EslCore

private func le32(_ v: UInt32) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
private func le16(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF)] }
private func sub(_ sig: String, _ data: [UInt8]) -> [UInt8] { Array(sig.utf8) + le16(data.count) + data }
private func wstr(_ s: String) -> [UInt8] { le16(s.utf8.count) + Array(s.utf8) }

private func rec(_ sig: String, _ formID: UInt32, _ data: [UInt8] = [], compressed: Bool = false) -> [UInt8] {
    var body = data, flags: UInt32 = 0
    if compressed {
        body = le32(UInt32(data.count)) + Array(Zlib.deflate(Data(data)))
        flags = 0x0004_0000
    }
    return Array(sig.utf8) + le32(UInt32(body.count)) + le32(flags) + le32(formID) + le32(0) + le32(0) + body
}

private func grup(_ label: UInt32, type: UInt32, _ items: [[UInt8]]) -> [UInt8] {
    let body = items.flatMap { $0 }
    return Array("GRUP".utf8) + le32(UInt32(24 + body.count)) + le32(label) + le32(type) + le32(0) + le32(0) + body
}

private func plugin(_ items: [[UInt8]], masters: [String] = ["Skyrim.esm"], version: Float = 1.7) -> Data {
    var head = sub("HEDR", le32(version.bitPattern) + le32(0) + le32(0x800))
    for m in masters { head += sub("MAST", Array(m.utf8) + [0]) + sub("DATA", [UInt8](repeating: 0, count: 8)) }
    return Data(Array("TES4".utf8) + le32(UInt32(head.count)) + le32(0) + le32(0) + le32(0) + le32(0) + head + items.flatMap { $0 })
}

/// VMAD v5, objets au format 2 : un script avec une propriété objet et un tableau d'objets.
private func vmad(_ objs: [UInt32], quest aliasObj: UInt32? = nil) -> [UInt8] {
    func obj(_ id: UInt32) -> [UInt8] { le16(0) + le16(0xFFFF) + le32(id) }
    var v = le16(5) + le16(2) + le16(1) + wstr("MyScript") + [0] + le16(2)
    v += wstr("Target") + [1, 1] + obj(objs[0])
    v += wstr("List") + [11, 1] + le32(UInt32(objs.count - 1)) + objs.dropFirst().flatMap(obj)
    if let a = aliasObj {
        v += [2] + le16(0) + wstr("")                                    // fragments : aucun
        v += le16(1) + obj(a) + le16(5) + le16(2) + le16(1) + wstr("AliasScript") + [0] + le16(1) + wstr("Ref") + [1, 1] + obj(a)
    }
    return sub("VMAD", v)
}

final class CompactTests: XCTestCase {
    var dir: URL!
    var history: History!

    override func setUpWithError() throws {
        I18n.setLang("fr")
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("eslify-compact-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        history = History(root: dir.appendingPathComponent("_historique"))
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    @discardableResult
    func write(_ name: String, _ data: Data) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    /// Plugin A.esp (1 maître) : arme 0x01001000, recette qui la cite, texte et grille qui contiennent la même valeur.
    func samplePlugin() -> Data {
        let weap: UInt32 = 0x0100_1000, misc: UInt32 = 0x0100_0801, glob: UInt32 = 0x0100_2000
        return plugin([
            grup(0x5745_4150, type: 0, [rec("WEAP", weap, sub("EDID", Array("Sword\0".utf8)) + sub("DATA", le32(weap)))]),
            grup(0x4D49_5343, type: 0, [rec("MISC", misc, sub("EDID", le32(weap)) + sub("MHDT", [0] + le32(weap) + [0, 0, 0]))]),
            grup(0x434F_424A, type: 0, [rec("COBJ", 0x0100_3000, sub("CNAM", le32(weap)) + sub("BNAM", le32(0x0001_2345)), compressed: true)]),
            grup(0x474C_4F42, type: 0, [rec("GLOB", glob, sub("EDID", Array("G\0".utf8)))]),
            grup(0x5155_5354, type: 0, [rec("QUST", 0x0100_4000, vmad([weap, glob, misc], quest: glob))]),
            grup(0x4449_414C, type: 0, [rec("DIAL", 0x0100_5000, sub("QNAM", le32(0x0100_4000))),
                                        grup(0x0100_5000, type: 7, [rec("INFO", 0x0100_5001, sub("PNAM", le32(0x0100_5001)), compressed: true)])]),
        ])
    }

    func testPlanKeepsInRangeAndFillsFreeSlots() throws {
        let plan = try planCompaction(try write("A.esp", samplePlugin()), dependents: [])
        XCTAssertEqual(plan.problems, [])
        XCTAssertEqual(plan.ownRecords, 7)
        XCTAssertEqual(plan.kept, 1)                                   // 0x801 est déjà dans la plage
        XCTAssertEqual(plan.map[0x0100_1000], 0x0100_0800)
        XCTAssertEqual(plan.map[0x0100_2000], 0x0100_0802)              // 0x801 est pris
        XCTAssertNil(plan.map[0x0100_0801])
        XCTAssertEqual(plan.moved.first?.editorID, "Sword")
    }

    func testRemapTouchesOnlyFormIDFields() throws {
        let url = try write("A.esp", samplePlugin())
        let plan = try planCompaction(url, dependents: [])
        let out = try remapPlugin(try Data(contentsOf: url), map: plan.map, setESL: true)
        XCTAssertEqual(out.counts.headers, 6)
        XCTAssertEqual(out.counts.groups, 1)                            // groupe du sujet de dialogue
        XCTAssertEqual(out.counts.recompressed, 2)
        // Plus aucun ancien FormID hors des champs exclus ; le texte et la grille gardent la valeur d'origine
        XCTAssertEqual(try countFormIDs(out.data, Set(plan.map.keys)), 0)
        XCTAssertNotNil(out.data.range(of: Data(sub("EDID", le32(0x0100_1000)))))
        XCTAssertNotNil(out.data.range(of: Data(sub("MHDT", [0] + le32(0x0100_1000) + [0, 0, 0]))))
        // Le résultat se relit : drapeau ESL, FormID dans la plage, tailles des groupes justes
        let back = try write("B.esp", out.data)
        let e = try checkEligibility(back, dependents: [])
        XCTAssertTrue(e.alreadyESL)
        XCTAssertLessThanOrEqual(e.maxObject ?? 0, 0xFFF)
        XCTAssertEqual(e.newRecords, 7)
        var groupsOK = true
        try walk(out.data, record: { _ in }, group: { g in if g + Int(try out.data.u32(g + 4)) > out.data.count { groupsOK = false } })
        XCTAssertTrue(groupsOK)
    }

    func testVMADPositions() throws {
        let v = Data(vmad([0x0100_1000, 0x0100_2000, 0x0100_0801], quest: 0x0100_2000).dropFirst(6))
        let pos = try vmadFormIDPositions(v, recordSig: "QUST")
        XCTAssertEqual(pos.count, 5)                                    // 3 dans le script, 2 dans l'alias
        XCTAssertEqual(try pos.map { try v.u32($0) }, [0x0100_1000, 0x0100_2000, 0x0100_0801, 0x0100_2000, 0x0100_2000])
        XCTAssertThrowsError(try vmadFormIDPositions(v.dropLast(3), recordSig: "QUST"))
    }

    func testDependentUsesItsOwnMasterIndex() throws {
        let a = try write("A.esp", samplePlugin())
        // B.esp : A.esp est son 2e maître (index 01) ; il remplace l'arme et la cite
        try write("B.esp", plugin([grup(0x5745_4150, type: 0, [rec("WEAP", 0x0100_1000, sub("DATA", le32(0x0100_1000)))])],
                                  masters: ["Skyrim.esm", "A.esp"]))
        let plan = try planCompaction(a)
        XCTAssertEqual(plan.dependents.count, 1)
        XCTAssertEqual(plan.dependents[0].masterIndex, 1)
        XCTAssertEqual(plan.dependents[0].counts.headers, 1)
        XCTAssertEqual(plan.dependents[0].counts.references, 1)
    }

    func testRefusals() throws {
        let navm = try planCompaction(try write("N.esp", plugin([rec("NAVM", 0x0100_1000)])), dependents: [])
        XCTAssertFalse(navm.problems.isEmpty)
        let cell = try planCompaction(try write("C.esp", plugin([rec("CELL", 0x0100_1000)])), dependents: [])
        XCTAssertFalse(cell.problems.isEmpty)
        let many = try planCompaction(try write("M.esp", plugin((0..<2049).map { rec("GLOB", 0x0100_1000 + UInt32($0)) })), dependents: [])
        XCTAssertFalse(many.problems.isEmpty)
        let e = try checkEligibility(try write("E.esp", plugin([rec("GLOB", 0x0100_1000)])), dependents: [])
        XCTAssertFalse(e.eligible)
        XCTAssertTrue(e.compactable)
        let n = try checkEligibility(dir.appendingPathComponent("N.esp"), dependents: [])
        XCTAssertFalse(n.compactable)
    }

    func testCompactThenUndoRestoresEveryByte() throws {
        let a = try write("A.esp", samplePlugin())
        let b = try write("B.esp", plugin([rec("WEAP", 0x0100_1000, sub("DATA", le32(0x0100_1000)))], masters: ["Skyrim.esm", "A.esp"]))
        // Visage précalculé d'un PNJ nommé d'après son FormID
        let npcPlugin = try write("P.esp", plugin([rec("NPC_", 0x0100_1234)]))
        let face = dir.appendingPathComponent("meshes/actors/character/FaceGenData/FaceGeom/P.esp")
        try FileManager.default.createDirectory(at: face, withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: face.appendingPathComponent("00001234.NIF"))

        let before = (try Data(contentsOf: a), try Data(contentsOf: b))
        let plan = try planCompaction(a)
        let op = try compactPlugin(plan, scripts: [], keepBackup: true, history: history)
        XCTAssertEqual(op.moved, 6)
        XCTAssertEqual(op.dependents, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path + ".bak"))
        XCTAssertTrue(try checkEligibility(a, dependents: []).alreadyESL)
        XCTAssertNotEqual(try Data(contentsOf: b), before.1)
        XCTAssertEqual(history.list().first?.id, op.id)
        _ = try history.undo(op)
        XCTAssertEqual(try Data(contentsOf: a), before.0)
        XCTAssertEqual(try Data(contentsOf: b), before.1)
        XCTAssertNotNil(history.list().first?.undone)

        let pplan = try planCompaction(npcPlugin, dependents: [])
        XCTAssertEqual(pplan.assets.renames.map { ($0.to as NSString).lastPathComponent }, ["00000800.NIF"])
        let pop = try compactPlugin(pplan, scripts: [], keepBackup: false, history: history)
        XCTAssertTrue(FileManager.default.fileExists(atPath: face.appendingPathComponent("00000800.NIF").path))
        _ = try history.undo(pop)
        XCTAssertTrue(FileManager.default.fileExists(atPath: face.appendingPathComponent("00001234.NIF").path))
    }

    /// Deux compactages modifient le même dépendant : annuler le premier d'abord effacerait le second, c'est refusé.
    func testUndoOlderOperationSharingAFileIsRefused() throws {
        let m1 = try write("M1.esp", plugin([rec("GLOB", 0x0100_1000)]))
        let m2 = try write("M2.esp", plugin([rec("GLOB", 0x0100_1100)]))
        let d = try write("D.esp", plugin([rec("WEAP", 0x0200_0900, sub("DATA", le32(0x0000_1000) + le32(0x0100_1100)))],
                                          masters: ["M1.esp", "M2.esp"]))
        let before = (try Data(contentsOf: m1), try Data(contentsOf: d))
        let op1 = try compactPlugin(try planCompaction(m1), scripts: [], keepBackup: false, history: history)
        Thread.sleep(forTimeInterval: 0.01)
        let op2 = try compactPlugin(try planCompaction(m2), scripts: [], keepBackup: false, history: history)
        let after = try Data(contentsOf: d)
        XCTAssertThrowsError(try history.undo(op1))
        XCTAssertEqual(try Data(contentsOf: d), after)                 // rien n'a été touché
        XCTAssertNil(history.list().last?.undone)
        _ = try history.undo(op2)
        _ = try history.undo(op1)
        XCTAssertEqual(try Data(contentsOf: m1), before.0)
        XCTAssertEqual(try Data(contentsOf: d), before.1)
    }

    func testDynamicScriptRefBlocks() throws {
        let plan = try planCompaction(try write("A.esp", samplePlugin()), dependents: [])
        let dyn = PexTool.ScriptRef(file: "x.pex", function: "f", kind: "dynamic", formID: nil)
        XCTAssertThrowsError(try compactPlugin(plan, scripts: [dyn], keepBackup: false, history: history))
        XCTAssertTrue(history.list().isEmpty)
    }

    func testFlagThenUndo() throws {
        let a = try write("A.esp", plugin([rec("GLOB", 0x0100_0801)]))
        let before = try Data(contentsOf: a)
        let res = try flagPlugins([a], keepBackup: false, history: history)
        XCTAssertEqual(res.op.plugins, ["A.esp"])
        XCTAssertTrue(try checkEligibility(a, dependents: []).alreadyESL)
        _ = try history.undo(res.op)
        XCTAssertEqual(try Data(contentsOf: a), before)
    }

    func testBSAFolders() throws {
        // BSA v105 minimale : 1 dossier, 0 fichier, noms de dossiers présents
        let name = "meshes\\actors\\character\\facegendata\\facegeom\\p.esp"
        var d = Array("BSA\0".utf8) + le32(105) + le32(36) + le32(3) + le32(1) + le32(0) + le32(UInt32(name.count + 1)) + le32(0) + le32(0)
        d += [UInt8](repeating: 0, count: 8) + le32(0) + le32(0) + [UInt8](repeating: 0, count: 8)
        d += [UInt8(name.count + 1)] + Array(name.utf8) + [0]
        let url = try write("P.bsa", Data(d))
        XCTAssertEqual(try bsaFolders(url), [name])
        try write("P.esp", plugin([rec("NPC_", 0x0100_1234)]))
        let plan = try planCompaction(dir.appendingPathComponent("P.esp"), dependents: [])
        XCTAssertTrue(plan.problems.contains { $0.contains("P.bsa") })
    }

    func testParsePexOutputs() {
        let csv = """
        file,object,state,function,ip,callee,kind,formIdHex,plugin,pluginKind,variable
        "/D/Scripts/a.pex","A","","Load",3,"game.GetFormFromFile",literal,0000590B,"X.esp",literal,""
        "M.bsa:scripts\\b.pex","B","","Go",0,"game.GetFormFromFile",dynamic,,"X.esp",literal,"v, w"
        """
        let refs = PexTool.parseRefs(csv)
        XCTAssertEqual(refs.count, 2)
        XCTAssertEqual(refs[0].formID, 0x590B)
        XCTAssertEqual(refs[0].script, "a.pex")
        XCTAssertNil(refs[1].formID)
        XCTAssertEqual(refs[1].archive, "M.bsa")
        XCTAssertEqual(refs[1].script, "b.pex")
        let out = """
        EDIT|D/Scripts/a.pex|Load|3|game.GetFormFromFile|0000590B|0000080B|X.esp
        PATCHED|D/Scripts/a.pex|1 edits, 0 renames
        JOURNAL|/x/D/Scripts|D/Scripts/pexpatch.journal|1 ranges
        """
        let p = PexTool.parsePatch(out, cwd: URL(fileURLWithPath: "/w"))
        XCTAssertEqual(p.edits, 1)
        XCTAssertEqual(p.patched, ["D/Scripts/a.pex"])
        XCTAssertEqual(p.journals, [URL(fileURLWithPath: "/w/D/Scripts/pexpatch.journal")])
        XCTAssertTrue(PexTool.verify(zip: Data(), sums: "") == false)
    }

    /// Chaque texte de l'appli (L, P) a ses trois traductions (sources lues depuis le dépôt).
    func testEveryUITextTranslated() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let pattern = try NSRegularExpression(pattern: #"\b(?:L\(\s*"((?:[^"\\]|\\.)*)"|P\([^,]+,\s*"((?:[^"\\]|\\.)*)",\s*"((?:[^"\\]|\\.)*)")"#)
        var missing: [String] = []
        for case let f as URL in FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)!
            where f.pathExtension == "swift" && !["Strings.swift", "I18n.swift"].contains(f.lastPathComponent) {
            let text = try String(contentsOf: f, encoding: .utf8)
            for m in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                for g in 1...3 {
                    guard let r = Range(m.range(at: g), in: text) else { continue }
                    let key = String(text[r]).replacingOccurrences(of: "\\\"", with: "\"")
                    if key.contains("\\(") { continue }   // interpolation : pas une clé
                    if (I18n.translation(key)?.contains("") ?? true) { missing.append("\(f.lastPathComponent) : \(key)") }
                }
            }
        }
        XCTAssertEqual(missing, [])
    }

    // MARK: Vrais plugins (copies)

    /// Copie chaque plugin du dossier, le compacte (scripts compris si pex est là), vérifie, annule et compare.
    func testRealPlugins() throws {
        guard let src = ProcessInfo.processInfo.environment["ESLIFY_REAL_PLUGINS"] else { throw XCTSkip("ESLIFY_REAL_PLUGINS absent") }
        let fm = FileManager.default
        let data = dir.appendingPathComponent("Data")
        try fm.copyItem(at: URL(fileURLWithPath: src), to: data)
        var compacted = 0
        for url in pluginFiles(in: [data]) {
            let e = checkEligibilitySafe(url)
            guard e.compactable else { continue }
            let before = try Data(contentsOf: url)
            let deps = try dependents(of: url).map { data.appendingPathComponent($0) }.map { ($0, try Data(contentsOf: $0)) }
            let plan = try planCompaction(url)
            XCTAssertEqual(plan.problems, [], url.lastPathComponent)
            let refs = PexTool.isInstalled ? try PexTool.refs(data: data, plugin: url.lastPathComponent) : []
            let op = try compactPlugin(plan, scripts: refs, keepBackup: false, history: history)
            print("✓ \(url.lastPathComponent) : \(op.moved) FormID, \(op.dependents) dépendant(s), \(op.scripts) script(s), \(plan.counts.total) changements")
            compacted += 1
            _ = try history.undo(op)
            XCTAssertEqual(try Data(contentsOf: url), before, url.lastPathComponent)
            for (u, d) in deps { XCTAssertEqual(try Data(contentsOf: u), d, u.lastPathComponent) }
        }
        XCTAssertGreaterThan(compacted, 0)
    }
}
