// zlib du système : les enregistrements compressés d'un plugin sont un flux zlib (en-tête 78 xx, adler32 final),
// précédé dans le plugin de la taille décompressée (uint32).

import CZlib
import Foundation

enum Zlib {
    /// Décompresse un flux zlib dont on connaît la taille finale ; nil si les données sont invalides.
    static func inflate(_ input: Data, expected: Int) -> Data? {
        var out = Data(count: max(expected, 1))
        var strm = z_stream()
        guard inflateInit_(&strm, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
        defer { inflateEnd(&strm) }
        let rc: Int32 = input.withUnsafeBytes { inp in
            out.withUnsafeMutableBytes { o in
                strm.next_in = UnsafeMutablePointer(mutating: inp.bindMemory(to: Bytef.self).baseAddress)
                strm.avail_in = uInt(inp.count)
                strm.next_out = o.bindMemory(to: Bytef.self).baseAddress
                strm.avail_out = uInt(o.count)
                return CZlib.inflate(&strm, Z_FINISH)
            }
        }
        guard rc == Z_STREAM_END, Int(strm.total_out) == expected else { return nil }
        return expected == 0 ? Data() : out
    }

    /// Compresse en flux zlib (niveau par défaut, comme le Creation Kit et xEdit).
    static func deflate(_ input: Data) -> Data {
        var size = compressBound(uLong(input.count))
        var out = Data(count: Int(size))
        let rc: Int32 = input.withUnsafeBytes { inp in
            out.withUnsafeMutableBytes { o in
                compress2(o.bindMemory(to: Bytef.self).baseAddress, &size,
                          inp.bindMemory(to: Bytef.self).baseAddress, uLong(input.count), Z_DEFAULT_COMPRESSION)
            }
        }
        precondition(rc == Z_OK, "compress2 \(rc)")
        return out.prefix(Int(size))
    }
}
