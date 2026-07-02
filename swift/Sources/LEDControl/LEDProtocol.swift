import Foundation

/// LEDDMX-00/03 BLE protocol ("LED LAMP" app). Frame = 7B .. BF, write to char FFE1.
enum LEDProtocol {
    private static func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { max(lo, min(hi, v)) }
    private static func b(_ v: Int) -> UInt8 { UInt8(clamp(v, 0, 255)) }

    /// 0x01 = on, 0x00 = off  (this unit; the documented 0x03/0x02 do nothing)
    static func power(_ on: Bool) -> Data {
        Data([0x7B, 0xFF, 0x04, on ? 0x01 : 0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xBF])
    }

    static func color(_ r: Int, _ g: Int, _ b: Int) -> Data {
        Data([0x7B, 0xFF, 0x07, Self.b(r), Self.b(g), Self.b(b), 0x00, 0xFF, 0xBF])
    }

    static func brightness(_ pct: Int) -> Data {
        let p = clamp(pct, 0, 100)
        return Data([0x7B, 0xFF, 0x01, b(p * 32 / 100), b(p), 0x00, 0xFF, 0xFF, 0xBF])
    }

    static func temperature(_ t: Int) -> Data {
        let v = clamp(t, 0, 100)
        return Data([0x7B, 0xFF, 0x09, b(v * 32 / 100), b(v), 0xFF, 0xFF, 0xFF, 0xBF])
    }

    static func pattern(_ index: Int) -> Data {
        Data([0x7B, 0xFF, 0x03, b(clamp(index, 0, 210)), 0xFF, 0xFF, 0xFF, 0xFF, 0xBF])
    }

    /// Pattern speed 0–100. Not in the LEDDMX-00 reference repo — found by probing
    /// (command 02, by analogy with the 7E-family) and verified on this unit.
    static func speed(_ pct: Int) -> Data {
        Data([0x7B, 0xFF, 0x02, b(clamp(pct, 0, 100)), 0x00, 0xFF, 0xFF, 0xFF, 0xBF])
    }

    static func mic(_ eq: Int) -> Data {
        Data([0x7B, 0xFF, 0x0B, b(eq), 0x00, 0xFF, 0xFF, 0xBF])
    }
}
