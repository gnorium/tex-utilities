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
  ) throws(TeXError) -> String {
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
      var out = TeXByteBuffer(capacity: source.utf8.count + 160)
      out.append("<span class=\"tex-formula tex-formula-error\" data-tex-display=\"")
      out.append(displayMode ? "block" : "inline")
      out.append("\" title=\"Formula could not be rendered; original notation shown.\">")
      out.appendEscapedXML(source)
      out.append("</span>")
      return out.build()
    }
  }

  /// Escapes XML/HTML metacharacters (`&`, `<`, `>`, `"`, `'`) at the UTF-8 byte
  /// level and strips illegal XML 1.0 control characters so combining marks
  /// following metacharacters (such as NFD `<\u{0338}` / `>\u{0338}` or `"\u{034F}`)
  /// never bypass escaping.
  internal static func escapeXML(_ source: String) -> String {
    var out = TeXByteBuffer(capacity: source.utf8.count)
    out.appendEscapedXML(source)
    return out.build()
  }
}
