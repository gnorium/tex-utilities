/// Pure-Swift TeX mathematical notation to Presentation MathML Core compiler.
/// Compiles mathematical formulas directly to standards-compliant MathML Core with
/// zero JavaScript or external dependencies.
public enum TeXRenderer: Sendable {
  /// Compiles a TeX mathematical formula (without surrounding dollar delimiters)
  /// directly into a Presentation MathML Core `<math>` element.
  ///
  /// - Parameters:
  ///   - source: The raw TeX math source.
  ///   - displayMode: `true` for block display math (`display="block"`), `false` for inline (`display="inline"`).
  ///   - includeSourceAnnotation: When `true`, wraps the inner presentation in
  ///     `<semantics><mrow>...</mrow><annotation encoding="application/x-tex">...</annotation></semantics>`.
  /// - Throws: ``TeXError`` when the input is empty, exceeds security/DoS bounds,
  ///   invokes an untrusted command, or contains invalid TeX syntax.
  public static func render(
    _ source: String,
    displayMode: Bool = false,
    includeSourceAnnotation: Bool = false
  ) throws -> String {
    let tokens = try TeXTokenizer.tokenize(source)
    var parser = TeXParser(tokens: tokens)
    let ast = try parser.parseDocument()
    return TeXMathMLEmitter.emit(
      ast,
      source: source,
      displayMode: displayMode,
      includeSourceAnnotation: includeSourceAnnotation
    )
  }

  /// Compiles a TeX mathematical formula into Presentation MathML Core HTML.
  /// On any ``TeXError``, returns an escaped fallback `<span>` preserving the original
  /// source notation visibly.
  public static func renderHTML(
    _ source: String,
    displayMode: Bool = false,
    includeSourceAnnotation: Bool = false
  ) -> String {
    do {
      return try render(
        source,
        displayMode: displayMode,
        includeSourceAnnotation: includeSourceAnnotation
      )
    } catch {
      let mode = displayMode ? "block" : "inline"
      let escaped = escapeXML(source)
      return "<span class=\"tex-formula tex-formula-error\" data-tex-display=\"\(mode)\" title=\"Formula could not be rendered; original notation shown.\">\(escaped)</span>"
    }
  }

  /// Escapes XML/HTML metacharacters (`&`, `<`, `>`, `"`, `'`) at the UTF-8 byte
  /// level and strips illegal XML 1.0 control characters so combining marks
  /// following metacharacters (such as NFD `<\u{0338}` / `>\u{0338}` or `"\u{034F}`)
  /// never bypass escaping.
  internal static func escapeXML(_ source: String) -> String {
    let bytes = Array(source.utf8)
    var out: [UInt8] = []
    out.reserveCapacity(bytes.count)

    var i = 0
    while i < bytes.count {
      let byte = bytes[i]
      // Strip illegal XML 1.0 control characters (0x00–0x08, 0x0B, 0x0C, 0x0E–0x1F, 0x7F).
      if (byte < 0x20 && byte != 0x09 && byte != 0x0A && byte != 0x0D) || byte == 0x7F {
        i += 1
        continue
      }
      // Strip Unicode noncharacters U+FFFE (EF BF BE) and U+FFFF (EF BF BF) illegal in XML 1.0.
      if byte == 0xEF && i + 2 < bytes.count && bytes[i + 1] == 0xBF
        && (bytes[i + 2] == 0xBE || bytes[i + 2] == 0xBF)
      {
        i += 3
        continue
      }

      switch byte {
      case 0x26: out.append(contentsOf: "&amp;".utf8)
      case 0x3C: out.append(contentsOf: "&lt;".utf8)
      case 0x3E: out.append(contentsOf: "&gt;".utf8)
      case 0x22: out.append(contentsOf: "&quot;".utf8)
      case 0x27: out.append(contentsOf: "&#39;".utf8)
      default: out.append(byte)
      }
      i += 1
    }
    return String(decoding: out, as: UTF8.self)
  }
}
