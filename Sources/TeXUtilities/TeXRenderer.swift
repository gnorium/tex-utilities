/// TeX formula output shared by server-rendered views and the browser renderer.
/// This package renders mathematical notation; it does not compile LaTeX documents.
public enum TeXRenderer {
  /// An escaped, readable source fragment. `Browser/tex.js` progressively replaces
  /// its contents with typeset HTML and MathML. Asset or parse failures keep this
  /// source visible. Callers pass the formula itself, without dollar delimiters.
  public static func placeholder(_ source: String, displayMode: Bool = false) -> String {
    let escaped = escapeHTML(source)
    let mode = displayMode ? "display" : "inline"
    return "<span class=\"tex-formula\" data-tex-display=\"\(mode)\">\(escaped)</span>"
  }

  /// Escapes HTML metacharacters at the UTF-8 byte level so combining marks
  /// following `<`, `>`, `&`, `"`, or `'` (such as NFD `<\u{0338}` / `>\u{0338}`
  /// or `"\u{034F}`) never bypass escaping.
  private static func escapeHTML(_ source: String) -> String {
    var out: [UInt8] = []
    out.reserveCapacity(source.utf8.count)
    for byte in source.utf8 {
      switch byte {
      case 0x26: out.append(contentsOf: "&amp;".utf8)
      case 0x3C: out.append(contentsOf: "&lt;".utf8)
      case 0x3E: out.append(contentsOf: "&gt;".utf8)
      case 0x22: out.append(contentsOf: "&quot;".utf8)
      case 0x27: out.append(contentsOf: "&#39;".utf8)
      default: out.append(byte)
      }
    }
    return String(decoding: out, as: UTF8.self)
  }
}
