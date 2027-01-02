internal struct TeXParser {
  private let tokens: [TeXToken]
  private var index: Int = 0
  private var depth: Int = 0

  static let maxDepth = 64
  static let maxTableColumns = 512
  static let maxTableCells = 50_000

  init(tokens: [TeXToken]) {
    self.tokens = tokens
  }

  private struct StopCondition {
    var closeBrace: Bool = false
    var rightOrMiddle: Bool = false
    var endEnv: Bool = false
    var tableCell: Bool = false
    var closeBracket: Bool = false
    var dollar: Bool = false
    var infix: Bool = false
  }

  private struct ParsedSequence {
    var nodes: [TeXNode]
    var tag: TeXRowTag
    var consumedExpression: Bool
  }

  private enum ControlSequenceAction: Sendable {
    case bcancel
    case begin
    case binom
    case bm
    case bmod
    case boldsymbol
    case boxed
    case cancel
    case cfrac
    case dbinom
    case dfrac
    case frac
    case hphantom
    case hspace
    case kern
    case left
    case limits
    case mathbb
    case mathbf
    case mathbin
    case mathcal
    case mathclose
    case mathfrak
    case mathinner
    case mathit
    case mathop
    case mathopen
    case mathord
    case mathpunct
    case mathrel
    case mathrm
    case mathscr
    case mathsf
    case mathtt
    case mbox
    case mkern
    case mod
    case nolimits
    case not
    case operatorname
    case overset
    case phantom
    case pmod
    case raisebox
    case rule
    case sqrt
    case stackrel
    case strut
    case substack
    case tbinom
    case text
    case textbf
    case textcolor
    case textit
    case textrm
    case textsf
    case texttt
    case tfrac
    case underset
    case vphantom
    case xcancel
  }

  private static let controlSequenceActionsSorted: [(String, ControlSequenceAction)] = [
    ("bcancel", .bcancel),
    ("begin", .begin),
    ("binom", .binom),
    ("bm", .bm),
    ("bmod", .bmod),
    ("boldsymbol", .boldsymbol),
    ("boxed", .boxed),
    ("cancel", .cancel),
    ("cfrac", .cfrac),
    ("dbinom", .dbinom),
    ("dfrac", .dfrac),
    ("frac", .frac),
    ("hphantom", .hphantom),
    ("hspace", .hspace),
    ("kern", .kern),
    ("left", .left),
    ("limits", .limits),
    ("mathbb", .mathbb),
    ("mathbf", .mathbf),
    ("mathbin", .mathbin),
    ("mathcal", .mathcal),
    ("mathclose", .mathclose),
    ("mathfrak", .mathfrak),
    ("mathinner", .mathinner),
    ("mathit", .mathit),
    ("mathop", .mathop),
    ("mathopen", .mathopen),
    ("mathord", .mathord),
    ("mathpunct", .mathpunct),
    ("mathrel", .mathrel),
    ("mathrm", .mathrm),
    ("mathscr", .mathscr),
    ("mathsf", .mathsf),
    ("mathtt", .mathtt),
    ("mbox", .mbox),
    ("mkern", .mkern),
    ("mod", .mod),
    ("nolimits", .nolimits),
    ("not", .not),
    ("operatorname", .operatorname),
    ("overset", .overset),
    ("phantom", .phantom),
    ("pmod", .pmod),
    ("raisebox", .raisebox),
    ("rule", .rule),
    ("sqrt", .sqrt),
    ("stackrel", .stackrel),
    ("strut", .strut),
    ("substack", .substack),
    ("tbinom", .tbinom),
    ("text", .text),
    ("textbf", .textbf),
    ("textcolor", .textcolor),
    ("textit", .textit),
    ("textrm", .textrm),
    ("textsf", .textsf),
    ("texttt", .texttt),
    ("tfrac", .tfrac),
    ("underset", .underset),
    ("vphantom", .vphantom),
    ("xcancel", .xcancel),
  ]

  private enum EnvironmentName: Sendable {
    case Bmatrix
    case Vmatrix
    case align
    case alignStar
    case aligned
    case array
    case bmatrix
    case cases
    case dcases
    case equation
    case equationStar
    case gather
    case gatherStar
    case gathered
    case matrix
    case pmatrix
    case rcases
    case smallmatrix
    case split
    case subarray
    case vmatrix
  }

  private static let environmentNamesSorted: [(String, EnvironmentName)] = [
    ("Bmatrix", .Bmatrix),
    ("Vmatrix", .Vmatrix),
    ("align", .align),
    ("align*", .alignStar),
    ("aligned", .aligned),
    ("array", .array),
    ("bmatrix", .bmatrix),
    ("cases", .cases),
    ("dcases", .dcases),
    ("equation", .equation),
    ("equation*", .equationStar),
    ("gather", .gather),
    ("gather*", .gatherStar),
    ("gathered", .gathered),
    ("matrix", .matrix),
    ("pmatrix", .pmatrix),
    ("rcases", .rcases),
    ("smallmatrix", .smallmatrix),
    ("split", .split),
    ("subarray", .subarray),
    ("vmatrix", .vmatrix),
  ]

  private static let textEscapedCommandsSorted: [(String, String)] = [
    (" ", " "),
    ("#", "#"),
    ("$", "$"),
    ("%", "%"),
    ("&", "&"),
    ("*", "*"),
    (",", "\u{2009}"),
    (":", "\u{2002}"),
    (";", "\u{2002}"),
    ("_", "_"),
    ("enspace", "\u{2002}"),
    ("qquad", "\u{2003}\u{2003}"),
    ("quad", "\u{2003}"),
    ("textbackslash", "\\"),
    ("{", "{"),
    ("}", "}"),
  ]

  mutating func parseDocument() throws(TeXError) -> TeXNode {
    let parsed = try parseSequence(stop: StopCondition(), allowTags: true)
    skipWhitespace()
    if let leftover = peek() {
      switch leftover {
      case .closeBrace:
        throw TeXError.unexpectedToken("}")
      case .controlSequence(let name)
        where utf8Equals(name, "right") || utf8Equals(name, "middle"):
        throw TeXError.unmatchedDelimiter
      default:
        throw TeXError.unexpectedToken(leftover.displayText)
      }
    }
    let content = TeXNode.makeRow(parsed.nodes)
    switch parsed.tag {
    case .explicit(let text, let parenthesized):
      if case .empty = content {
        throw TeXError.emptyInput
      }
      if containsBlockEquationOrTaggedTable(content) {
        throw TeXError.unexpectedToken(parenthesized ? "\\tag" : "\\tag*")
      }
      return .taggedEquation(content: content, tag: text, parenthesized: parenthesized)
    case .none, .auto, .suppressed:
      if case .empty = content {
        throw TeXError.emptyInput
      }
      return content
    }
  }

  private func containsBlockEquationOrTaggedTable(_ node: TeXNode) -> Bool {
    switch node {
    case .table(let kind, let rows):
      switch kind {
      case .equation:
        return true
      case .aligned(_, let blockEquation), .gathered(_, let blockEquation):
        if blockEquation {
          return true
        }
        for row in rows {
          if case .explicit = row.tag {
            return true
          }
        }
        return false
      default:
        for row in rows {
          for cell in row.cells {
            if containsBlockEquationOrTaggedTable(cell) {
              return true
            }
          }
        }
        return false
      }
    case .taggedEquation:
      return true
    case .row(let children):
      for child in children {
        if containsBlockEquationOrTaggedTable(child) {
          return true
        }
      }
      return false
    case .group(let inner),
      .mathFont(_, let inner),
      .mathStyle(_, let inner),
      .color(_, let inner),
      .phantom(_, let inner),
      .boxed(let inner),
      .cancel(_, let inner),
      .raiseBox(_, let inner),
      .mathClass(_, let inner),
      .pmod(let inner):
      return containsBlockEquationOrTaggedTable(inner)
    default:
      return false
    }
  }

  // MARK: - Cursor, Token & Depth Helpers

  private func peek(_ offset: Int = 0) -> TeXToken? {
    let pos = index + offset
    return pos < tokens.count ? tokens[pos] : nil
  }

  @discardableResult
  private mutating func advance() -> TeXToken? {
    guard index < tokens.count else { return nil }
    let tok = tokens[index]
    index += 1
    return tok
  }

  private mutating func skipWhitespace() {
    while index < tokens.count {
      if case .whitespace = tokens[index] {
        index += 1
      } else {
        break
      }
    }
  }

  private func isSymbolASCII(_ tok: TeXToken?, _ byte: UInt8) -> Bool {
    guard case .some(.symbol(let text)) = tok else { return false }
    return utf8SingleASCIIByte(text) == byte
  }

  private func isControlSequence(_ tok: TeXToken?, _ expected: String) -> Bool {
    guard case .some(.controlSequence(let name)) = tok else { return false }
    return utf8Equals(name, expected)
  }

  private func checkUntrustedControlSequence(_ tok: TeXToken?) throws(TeXError) {
    if case .some(.controlSequence(let name)) = tok, TeXSymbols.isUntrustedCommand(name) {
      throw TeXError.untrustedCommand(utf8Concat("\\", name))
    }
  }

  private mutating func withDepth<T>(
    _ body: (inout TeXParser) throws(TeXError) -> T
  ) throws(TeXError) -> T {
    depth += 1
    if depth > Self.maxDepth {
      depth -= 1
      throw TeXError.nestingTooDeep
    }
    defer { depth -= 1 }
    return try body(&self)
  }

  // MARK: - Sequence Parsing

  private mutating func parseSequence(
    stop: StopCondition,
    allowTags: Bool
  ) throws(TeXError) -> ParsedSequence {
    var items: [TeXNode] = []
    var infixPending: (kind: TeXInfixKind, numerator: [TeXNode])? = nil
    var rowTag: TeXRowTag = .none
    var consumedExpression = false

    while index < tokens.count {
      skipWhitespace()
      guard let tok = peek() else { break }

      if shouldStop(at: tok, stop: stop) {
        break
      }

      // Unexpected structural tokens outside their valid enclosing construct.
      switch tok {
      case .closeBrace:
        throw TeXError.unexpectedToken("}")
      case .alignmentTab:
        throw TeXError.unexpectedToken("&")
      case .symbol(let s) where utf8Equals(s, "$"):
        throw TeXError.unexpectedToken("$")
      case .controlSequence(let name)
        where utf8Equals(name, "right") || utf8Equals(name, "middle"):
        throw TeXError.unmatchedDelimiter
      case .controlSequence(let name) where utf8Equals(name, "end"):
        throw TeXError.unexpectedToken("\\end")
      case .controlSequence(let name) where utf8Equals(name, "hline"):
        throw TeXError.unexpectedToken("\\hline")
      case .controlSequence(let name)
        where utf8Equals(name, "\\") || utf8Equals(name, "cr"):
        throw TeXError.unexpectedToken(tok.displayText)
      default:
        break
      }

      // Infix fraction commands split the enclosing group/cell into numerator and denominator.
      if case .controlSequence(let name) = tok, let infixKind = infixKind(for: name) {
        if case .some = infixPending {
          throw TeXError.unexpectedToken(utf8Concat("\\", name))
        }
        advance()
        infixPending = (infixKind, items)
        items = []
        consumedExpression = true
        continue
      }

      // Style switches affect the remainder of the current group (stopping before infix fraction).
      if case .controlSequence(let name) = tok, let style = mathStyleSwitch(for: name) {
        advance()
        var subStop = stop
        subStop.infix = true
        let rest = try withDepth { parser throws(TeXError) in
          try parser.parseSequence(stop: subStop, allowTags: allowTags)
        }
        if !rest.tag.isNone {
          rowTag = try mergeRowTag(rowTag, with: rest.tag)
        }
        items.append(.mathStyle(style, TeXNode.makeRow(rest.nodes)))
        consumedExpression = true
        continue
      }

      // `\color{c}` affects the remainder of the current group (stopping before infix fraction).
      if case .controlSequence(let name) = tok, utf8Equals(name, "color") {
        advance()
        let rawColor = try parseRawBracedText(for: "\\color")
        let color = try TeXSymbols.validateColor(rawColor)
        var subStop = stop
        subStop.infix = true
        let rest = try withDepth { parser throws(TeXError) in
          try parser.parseSequence(stop: subStop, allowTags: allowTags)
        }
        if !rest.tag.isNone {
          rowTag = try mergeRowTag(rowTag, with: rest.tag)
        }
        items.append(.color(color, TeXNode.makeRow(rest.nodes)))
        consumedExpression = true
        continue
      }

      // Equation tagging / numbering directives.
      if case .controlSequence(let name) = tok, utf8Equals(name, "tag") {
        advance()
        skipWhitespace()
        var starred = false
        if isSymbolASCII(peek(), 0x2A) {
          advance()
          starred = true
        }
        let cmd = starred ? "\\tag*" : "\\tag"
        guard allowTags else {
          throw TeXError.unexpectedToken(cmd)
        }
        let label = try parsePlainBracedText(for: cmd)
        rowTag = try mergeRowTag(
          rowTag,
          with: .explicit(label, parenthesized: !starred),
          tokenName: cmd
        )
        consumedExpression = true
        continue
      }

      if case .controlSequence(let name) = tok, utf8Equals(name, "notag") {
        guard allowTags else {
          throw TeXError.unexpectedToken("\\notag")
        }
        advance()
        rowTag = try mergeRowTag(rowTag, with: .suppressed, tokenName: "\\notag")
        consumedExpression = true
        continue
      }

      if case .controlSequence(let name) = tok, utf8Equals(name, "nonumber") {
        guard allowTags else {
          throw TeXError.unexpectedToken("\\nonumber")
        }
        advance()
        rowTag = try mergeRowTag(rowTag, with: .suppressed, tokenName: "\\nonumber")
        consumedExpression = true
        continue
      }

      let atom = try parseAtomWithScripts()
      items.append(atom)
      consumedExpression = true
    }

    if let infix = infixPending {
      let num = TeXNode.makeRow(infix.numerator)
      let den = TeXNode.makeRow(items)
      let fracNode = makeInfixFraction(kind: infix.kind, numerator: num, denominator: den)
      return ParsedSequence(nodes: [fracNode], tag: rowTag, consumedExpression: consumedExpression)
    }

    return ParsedSequence(nodes: items, tag: rowTag, consumedExpression: consumedExpression)
  }

  private func mergeRowTag(
    _ existing: TeXRowTag,
    with incoming: TeXRowTag,
    tokenName: String? = nil
  ) throws(TeXError) -> TeXRowTag {
    switch (existing, incoming) {
    case (.none, let other):
      return other
    case (let other, .none):
      return other
    case (.suppressed, .suppressed):
      return .suppressed
    case (.explicit, .explicit), (.explicit, .suppressed), (.suppressed, .explicit),
      (.auto, _), (_, .auto):
      let fallback: String
      switch incoming {
      case .explicit(_, let paren):
        fallback = paren ? "\\tag" : "\\tag*"
      case .suppressed:
        fallback = "\\notag"
      case .none, .auto:
        fallback = "\\tag"
      }
      throw TeXError.unexpectedToken(tokenName ?? fallback)
    }
  }

  private func shouldStop(at tok: TeXToken, stop: StopCondition) -> Bool {
    switch tok {
    case .closeBrace:
      return stop.closeBrace
    case .symbol(let s) where utf8Equals(s, "]"):
      return stop.closeBracket
    case .symbol(let s) where utf8Equals(s, "$"):
      return stop.dollar
    case .alignmentTab:
      return stop.tableCell
    case .controlSequence(let name):
      if utf8Equals(name, "right") || utf8Equals(name, "middle") {
        return stop.rightOrMiddle
      }
      if utf8Equals(name, "end") {
        return stop.endEnv
      }
      if utf8Equals(name, "\\") || utf8Equals(name, "cr") || utf8Equals(name, "hline") {
        return stop.tableCell
      }
      if stop.infix, case .some = infixKind(for: name) {
        return true
      }
      return false
    default:
      return false
    }
  }

  private func infixKind(for name: String) -> TeXInfixKind? {
    if utf8Equals(name, "over") { return .over }
    if utf8Equals(name, "atop") { return .atop }
    if utf8Equals(name, "choose") { return .choose }
    if utf8Equals(name, "brace") { return .brace }
    if utf8Equals(name, "brack") { return .brack }
    return nil
  }

  private func makeInfixFraction(
    kind: TeXInfixKind,
    numerator: TeXNode,
    denominator: TeXNode
  ) -> TeXNode {
    switch kind {
    case .over:
      return .fraction(
        numerator: numerator, denominator: denominator,
        lineThickness: nil, style: .normal, open: nil, close: nil)
    case .atop:
      return .fraction(
        numerator: numerator, denominator: denominator,
        lineThickness: "0", style: .normal, open: nil, close: nil)
    case .choose:
      return .fraction(
        numerator: numerator, denominator: denominator,
        lineThickness: "0", style: .normal, open: "(", close: ")")
    case .brace:
      return .fraction(
        numerator: numerator, denominator: denominator,
        lineThickness: "0", style: .normal, open: "{", close: "}")
    case .brack:
      return .fraction(
        numerator: numerator, denominator: denominator,
        lineThickness: "0", style: .normal, open: "[", close: "]")
    }
  }

  private func mathStyleSwitch(for name: String) -> TeXMathStyle? {
    if utf8Equals(name, "displaystyle") { return .display }
    if utf8Equals(name, "textstyle") { return .text }
    if utf8Equals(name, "scriptstyle") { return .script }
    if utf8Equals(name, "scriptscriptstyle") { return .scriptScript }
    return nil
  }

  // MARK: - Atoms & Scripts

  private mutating func parseAtomWithScripts() throws(TeXError) -> TeXNode {
    skipWhitespace()
    let base: TeXNode
    if let tok = peek() {
      switch tok {
      case .superscript, .subscript_, .apostrophe:
        // Script with implicit empty base (e.g. `^2`, `_n`, `'`).
        base = .empty
      default:
        base = try parseAtom()
      }
    } else {
      base = try parseAtom()
    }

    var sub: TeXNode? = nil
    var sup: TeXNode? = nil
    var primeCount = 0
    var primesClosed = false
    var limitsMode: TeXLimitsMode = .default

    while true {
      skipWhitespace()
      guard let next = peek() else { break }
      switch next {
      case .controlSequence(let name) where utf8Equals(name, "limits"):
        guard base.isOperatorAtom, case .none = sub, case .none = sup, primeCount == 0 else {
          throw TeXError.unexpectedToken("\\limits")
        }
        advance()
        limitsMode = .limits
      case .controlSequence(let name) where utf8Equals(name, "nolimits"):
        guard base.isOperatorAtom, case .none = sub, case .none = sup, primeCount == 0 else {
          throw TeXError.unexpectedToken("\\nolimits")
        }
        advance()
        limitsMode = .noLimits
      case .apostrophe:
        guard case .none = sup, !primesClosed else {
          throw TeXError.unexpectedToken("'")
        }
        advance()
        primeCount += 1
      case .subscript_:
        guard case .none = sub else {
          throw TeXError.unexpectedToken("_")
        }
        if primeCount > 0 {
          primesClosed = true
        }
        advance()
        sub = try parseMandatoryArgument(for: "_")
      case .superscript:
        guard case .none = sup, !primesClosed else {
          throw TeXError.unexpectedToken("^")
        }
        advance()
        sup = try parseMandatoryArgument(for: "^")
      default:
        return finalizeScripts(
          base: base, sub: sub, sup: sup, primeCount: primeCount, limitsMode: limitsMode)
      }
    }

    return finalizeScripts(
      base: base, sub: sub, sup: sup, primeCount: primeCount, limitsMode: limitsMode)
  }

  private func finalizeScripts(
    base: TeXNode,
    sub: TeXNode?,
    sup: TeXNode?,
    primeCount: Int,
    limitsMode: TeXLimitsMode
  ) -> TeXNode {
    var effectiveSup = sup
    if primeCount > 0 {
      let primeNode = makePrimeNode(count: primeCount)
      if let existingSup = effectiveSup {
        effectiveSup = .row([primeNode, existingSup])
      } else {
        effectiveSup = primeNode
      }
    }

    if case .none = sub, case .none = effectiveSup {
      return base
    }

    if base.isOverOrUnderBrace {
      return .overUnder(base: base, over: effectiveSup, under: sub)
    }

    return .scripts(base: base, sub: sub, sup: effectiveSup, limits: limitsMode)
  }

  private func makePrimeNode(count: Int) -> TeXNode {
    let text: String
    switch count {
    case 1: text = "′"
    case 2: text = "″"
    case 3: text = "‴"
    default: text = utf8String(repeating: "′", count: count)
    }
    return .operator_(
      text, stretchy: nil, fence: nil, form: nil,
      largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
  }

  private mutating func parseAtom() throws(TeXError) -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.unexpectedToken("EOF")
    }

    switch tok {
    case .digit:
      return parseNumber()

    case .symbol(let text) where utf8Equals(text, "."):
      if case .some(.digit) = peek(1) {
        return parseNumber()
      }
      advance()
      return plainOperator(".")

    case .letter(let text):
      advance()
      return .identifier(text, upright: false)

    case .tilde:
      advance()
      return .space(widthEm: "0.25em")

    case .openBrace:
      return try parseExplicitMathGroup()

    case .symbol(let text):
      advance()
      return nodeForSymbol(text)

    case .controlSequence(let name):
      advance()
      return try parseControlSequence(name)

    default:
      throw TeXError.unexpectedToken(tok.displayText)
    }
  }

  private mutating func parseNumber() -> TeXNode {
    var out = TeXByteBuffer(capacity: 16)
    while case .some(.digit(let byte)) = peek() {
      advance()
      out.append(byte)
    }
    if isSymbolASCII(peek(), 0x2E), case .some(.digit) = peek(1) {
      advance()
      out.append(0x2E)
      while case .some(.digit(let byte)) = peek() {
        advance()
        out.append(byte)
      }
    }
    return .number(out.build())
  }

  private func nodeForSymbol(_ text: String) -> TeXNode {
    guard let firstScalar = utf8FirstScalarValue(text) else {
      return plainOperator(text)
    }
    let isSingleScalar = utf8ScalarCount(text) == 1

    if isSingleScalar {
      if let bigOp = TeXSymbols.directUnicodeBigOperator(for: firstScalar) {
        return node(for: bigOp)
      }
      switch firstScalar {
      case 0x2D: // ASCII hyphen-minus -> mathematical minus sign U+2212
        return plainOperator("−")
      case 0x2A: // ASCII asterisk -> mathematical asterisk operator U+2217
        return plainOperator("∗")
      case 0x28, 0x5B: // ( [
        return .operator_(
          text, stretchy: false, fence: true, form: .prefix,
          largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
      case 0x29, 0x5D: // ) ]
        return .operator_(
          text, stretchy: false, fence: true, form: .postfix,
          largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
      default:
        break
      }
    }

    // ASCII digit carrying combining marks (e.g. slashed zero `0\u{0338}`).
    if firstScalar >= 0x30 && firstScalar <= 0x39 {
      return .number(text)
    }

    // Direct Unicode uppercase Greek (excluding unassigned U+03A2, including U+03F4 `ϴ`).
    if (firstScalar >= 0x0391 && firstScalar <= 0x03A1)
      || (firstScalar >= 0x03A3 && firstScalar <= 0x03A9)
      || firstScalar == 0x03F4
    {
      return .identifier(text, upright: true)
    }

    // Direct Unicode lowercase Greek & mathematical Greek variants.
    switch firstScalar {
    case 0x03B1...0x03C9, 0x03D1, 0x03D5, 0x03D6, 0x03F0, 0x03F1, 0x03F5:
      return .identifier(text, upright: false)

    // Direct Unicode upright math letterlike identifiers.
    case 0x2111, // ℑ
      0x211C, // ℜ
      0x2127, // ℧
      0x2132, // Ⅎ
      0x2135...0x2138, // ℵ ℶ ℷ ℸ
      0x2141...0x2144, // ⅁ ⅂ ⅃ ⅄
      0x2205, // ∅
      0x2207, // ∇
      0x221E: // ∞
      return .identifier(text, upright: true)

    // Direct Unicode italic/slanted math letterlike identifiers & Math Alphanumeric nabla/partial.
    case 0x2118, // ℘
      0x2129, // ℩
      0x2202, // ∂
      0x1D6C1, 0x1D6DB, 0x1D6FB, 0x1D715, 0x1D735,
      0x1D74F, 0x1D76F, 0x1D789, 0x1D7A9, 0x1D7C3:
      return .identifier(text, upright: false)

    default:
      break
    }

    // All other Unicode letters (Latin extended `é`/`ñ`, Cyrillic `Д`, Indic `क`,
    // double-struck `ℝ`/`ℂ`/`ℤ`/`ℕ`, letterlike `ℏ`/`ℓ`, Mathematical Alphanumerics, etc.).
    if TeXUnicodeTables.isLetter(firstScalar) {
      return .identifier(text, upright: false)
    }

    return plainOperator(text)
  }

  private func node(for symbol: TeXSymbolInfo) -> TeXNode {
    switch symbol.kind {
    case .identifier(let upright):
      return .identifier(symbol.text, upright: upright)
    case .operator_:
      return plainOperator(symbol.text)
    case .fence(let form):
      return .operator_(
        symbol.text, stretchy: false, fence: true, form: form,
        largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
    case .bigOperator(let movable):
      return .operator_(
        symbol.text, stretchy: nil, fence: nil, form: nil,
        largeOp: true, movableLimits: movable, minSize: nil, maxSize: nil, symmetric: nil)
    }
  }

  private func plainOperator(_ text: String) -> TeXNode {
    .operator_(
      text, stretchy: nil, fence: nil, form: nil,
      largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
  }

  private mutating func parseExplicitMathGroup() throws(TeXError) -> TeXNode {
    .group(try parseBracedGroup())
  }

  private mutating func parseBracedGroup() throws(TeXError) -> TeXNode {
    guard case .some(.openBrace) = advance() else {
      throw TeXError.unexpectedToken("{")
    }
    return try withDepth { parser throws(TeXError) in
      let parsed = try parser.parseSequence(stop: StopCondition(closeBrace: true), allowTags: false)
      guard case .some(.closeBrace) = parser.advance() else {
        throw TeXError.unclosedGroup
      }
      return TeXNode.makeRow(parsed.nodes)
    }
  }

  /// Parses one mandatory TeX argument: either a `{...}` group or a single token/command.
  /// Crucially, unbraced digits consume only a single digit so `\frac12` and `x^12` follow TeX rules.
  private mutating func parseMandatoryArgument(for command: String) throws(TeXError) -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument(command)
    }
    switch tok {
    case .openBrace:
      return try parseBracedGroup()
    case .digit(let byte):
      advance()
      return .number(utf8String(asciiByte: byte))
    case .letter(let text):
      advance()
      return .identifier(text, upright: false)
    case .tilde:
      advance()
      return .space(widthEm: "0.25em")
    case .symbol(let text):
      if utf8Equals(text, "$") {
        throw TeXError.unexpectedToken("$")
      }
      advance()
      return nodeForSymbol(text)
    case .controlSequence(let name):
      advance()
      return try withDepth { parser throws(TeXError) in
        try parser.parseControlSequence(name)
      }
    case .closeBrace, .alignmentTab, .superscript, .subscript_, .apostrophe, .whitespace:
      throw TeXError.missingArgument(command)
    }
  }

  // MARK: - Control Sequences

  private mutating func parseControlSequence(_ name: String) throws(TeXError) -> TeXNode {
    if TeXSymbols.isUntrustedCommand(name) {
      throw TeXError.untrustedCommand(utf8Concat("\\", name))
    }

    if let spaceWidth = TeXSymbols.spacingCommand(named: name) {
      return .space(widthEm: spaceWidth)
    }

    if let action = utf8BinarySearchLookup(Self.controlSequenceActionsSorted, name) {
      switch action {
      // Explicit horizontal spacing
      case .hspace:
        skipWhitespace()
        if isSymbolASCII(peek(), 0x2A) { advance() }
        let raw = try parseRawBracedText(for: "\\hspace")
        let em = try TeXSymbols.parseDimension(raw, allowNegative: true, maxAbsEm: 20.0)
        return .space(widthEm: TeXSymbols.formatEm(em))

      case .kern, .mkern:
        let raw = try parseDimensionArgument(for: utf8Concat("\\", name))
        let em = try TeXSymbols.parseDimension(raw, allowNegative: true, maxAbsEm: 20.0)
        return .space(widthEm: TeXSymbols.formatEm(em))

      // Fractions & binomials
      case .frac, .dfrac, .tfrac:
        let cmd = utf8Concat("\\", name)
        let num = try parseMandatoryArgument(for: cmd)
        let den = try parseMandatoryArgument(for: cmd)
        let style: TeXFractionStyle
        switch action {
        case .dfrac: style = .display
        case .tfrac: style = .text
        default: style = .normal
        }
        return .fraction(
          numerator: num, denominator: den,
          lineThickness: nil, style: style, open: nil, close: nil)

      case .cfrac:
        let alignment: TeXColumnAlign
        if let rawAlign = try parseOptionalBracketText() {
          let trimmed = TeXSymbols.trimASCIIWhitespace(rawAlign)
          alignment = try parseSingleColumnAlign(trimmed)
        } else {
          alignment = .center
        }
        let num = try parseMandatoryArgument(for: "\\cfrac")
        let den = try parseMandatoryArgument(for: "\\cfrac")
        return .fraction(
          numerator: num, denominator: den,
          lineThickness: nil, style: .continued(alignment), open: nil, close: nil)

      case .binom, .dbinom, .tbinom:
        let cmd = utf8Concat("\\", name)
        let num = try parseMandatoryArgument(for: cmd)
        let den = try parseMandatoryArgument(for: cmd)
        let style: TeXFractionStyle
        switch action {
        case .dbinom: style = .display
        case .tbinom: style = .text
        default: style = .normal
        }
        return .fraction(
          numerator: num, denominator: den,
          lineThickness: "0", style: style, open: "(", close: ")")

      // Radicals
      case .sqrt:
        let optIndex = try parseOptionalBracketMath()
        let radicand = try parseMandatoryArgument(for: "\\sqrt")
        return .sqrt(radicand: radicand, index: optIndex)

      // Over/under stacking
      case .overset, .stackrel:
        let cmd = utf8Concat("\\", name)
        let top = try parseMandatoryArgument(for: cmd)
        let base = try parseMandatoryArgument(for: cmd)
        return .overUnder(base: base, over: top, under: nil)

      case .underset:
        let bot = try parseMandatoryArgument(for: "\\underset")
        let base = try parseMandatoryArgument(for: "\\underset")
        return .overUnder(base: base, over: nil, under: bot)

      // Stretchy delimiter pairs `\left ... \middle ... \right`
      case .left:
        return try parseLeftRight()

      // Math fonts
      case .mathrm: return .mathFont(.roman, try parseMandatoryArgument(for: "\\mathrm"))
      case .mathbf: return .mathFont(.bold, try parseMandatoryArgument(for: "\\mathbf"))
      case .mathit: return .mathFont(.italic, try parseMandatoryArgument(for: "\\mathit"))
      case .mathsf: return .mathFont(.sansSerif, try parseMandatoryArgument(for: "\\mathsf"))
      case .mathtt: return .mathFont(.monospace, try parseMandatoryArgument(for: "\\mathtt"))
      case .mathbb: return .mathFont(.doubleStruck, try parseMandatoryArgument(for: "\\mathbb"))
      case .mathcal: return .mathFont(.calligraphic, try parseMandatoryArgument(for: "\\mathcal"))
      case .mathfrak: return .mathFont(.fraktur, try parseMandatoryArgument(for: "\\mathfrak"))
      case .mathscr: return .mathFont(.script, try parseMandatoryArgument(for: "\\mathscr"))
      case .boldsymbol, .bm:
        return .mathFont(.boldItalic, try parseMandatoryArgument(for: utf8Concat("\\", name)))

      // Text mode commands
      case .text, .mbox:
        return try parseTextArgument(style: .normal, command: utf8Concat("\\", name))
      case .textrm: return try parseTextArgument(style: .roman, command: "\\textrm")
      case .textbf: return try parseTextArgument(style: .bold, command: "\\textbf")
      case .textit: return try parseTextArgument(style: .italic, command: "\\textit")
      case .texttt: return try parseTextArgument(style: .monospace, command: "\\texttt")
      case .textsf: return try parseTextArgument(style: .sansSerif, command: "\\textsf")

      // Operator names and modulo operators
      case .operatorname:
        skipWhitespace()
        var starred = false
        if isSymbolASCII(peek(), 0x2A) {
          advance()
          starred = true
        }
        let opName = try parsePlainBracedText(for: starred ? "\\operatorname*" : "\\operatorname")
        return .namedFunction(opName, movableLimits: starred)

      case .bmod:
        return plainOperator("mod")

      case .mod:
        return .mod

      case .pmod:
        let arg = try parseMandatoryArgument(for: "\\pmod")
        return .pmod(arg)

      // Phantoms, struts, boxes, cancellation, color, raisebox, rule, substack
      case .phantom:
        return .phantom(.both, try parseMandatoryArgument(for: "\\phantom"))
      case .hphantom:
        return .phantom(.horizontal, try parseMandatoryArgument(for: "\\hphantom"))
      case .vphantom:
        return .phantom(.vertical, try parseMandatoryArgument(for: "\\vphantom"))
      case .strut:
        return .strut
      case .boxed:
        return .boxed(try parseMandatoryArgument(for: "\\boxed"))
      case .cancel:
        return .cancel(.up, try parseMandatoryArgument(for: "\\cancel"))
      case .bcancel:
        return .cancel(.down, try parseMandatoryArgument(for: "\\bcancel"))
      case .xcancel:
        return .cancel(.cross, try parseMandatoryArgument(for: "\\xcancel"))

      case .textcolor:
        let rawColor = try parseRawBracedText(for: "\\textcolor")
        let color = try TeXSymbols.validateColor(rawColor)
        let body = try parseMandatoryArgument(for: "\\textcolor")
        return .color(color, body)

      case .raisebox:
        let rawOffset = try parseRawBracedText(for: "\\raisebox")
        let em = try TeXSymbols.parseDimension(rawOffset, allowNegative: true, maxAbsEm: 20.0)
        let body = try parseMandatoryArgument(for: "\\raisebox")
        return .raiseBox(voffsetEm: TeXSymbols.formatEm(em), body)

      case .rule:
        let optRaise = try parseOptionalBracketText()
        let raiseEm: Double?
        if let rawRaise = optRaise {
          raiseEm = try TeXSymbols.parseDimension(rawRaise, allowNegative: true, maxAbsEm: 20.0)
        } else {
          raiseEm = nil
        }
        let rawW = try parseRawBracedText(for: "\\rule")
        let rawH = try parseRawBracedText(for: "\\rule")
        let widthEm = try TeXSymbols.parseDimension(rawW, allowNegative: false, maxAbsEm: 20.0)
        let heightEm = try TeXSymbols.parseDimension(rawH, allowNegative: false, maxAbsEm: 20.0)
        return .rule(raiseEm: raiseEm, widthEm: widthEm, heightEm: heightEm)

      case .substack:
        return try parseSubstack()

      case .not:
        return try parseNot()

      case .mathop:
        return .mathClass(.op, try parseMandatoryArgument(for: "\\mathop"))
      case .mathrel:
        return .mathClass(.rel, try parseMandatoryArgument(for: "\\mathrel"))
      case .mathbin:
        return .mathClass(.bin, try parseMandatoryArgument(for: "\\mathbin"))
      case .mathord:
        return .mathClass(.ord, try parseMandatoryArgument(for: "\\mathord"))
      case .mathopen:
        return .mathClass(.open, try parseMandatoryArgument(for: "\\mathopen"))
      case .mathclose:
        return .mathClass(.close, try parseMandatoryArgument(for: "\\mathclose"))
      case .mathpunct:
        return .mathClass(.punct, try parseMandatoryArgument(for: "\\mathpunct"))
      case .mathinner:
        return .mathClass(.inner, try parseMandatoryArgument(for: "\\mathinner"))

      case .begin:
        let envName = try parseRawBracedText(for: "\\begin")
        return try parseEnvironment(TeXSymbols.trimASCIIWhitespace(envName))

      case .limits, .nolimits:
        throw TeXError.unexpectedToken(utf8Concat("\\", name))
      }
    }

    if let accent = TeXSymbols.accent(named: name) {
      let base = try parseMandatoryArgument(for: utf8Concat("\\", name))
      return .accent(
        base: base, symbol: accent.symbol, stretchy: accent.stretchy, under: accent.under)
    }

    if let sizeInfo = TeXSymbols.sizeCommand(named: name) {
      let delim = try parseDelimiter(allowNull: true)
      return .operator_(
        delim,
        stretchy: true,
        fence: sizeInfo.fence ? true : nil,
        form: sizeInfo.form,
        largeOp: false,
        movableLimits: nil,
        minSize: sizeInfo.em,
        maxSize: sizeInfo.em,
        symmetric: true
      )
    }

    if let fn = TeXSymbols.namedFunction(named: name) {
      return .namedFunction(fn.text, movableLimits: fn.movableLimits)
    }

    if let sym = TeXSymbols.symbol(named: name) {
      return node(for: sym)
    }

    throw TeXError.unexpectedToken(utf8Concat("\\", name))
  }

  private func parseSingleColumnAlign(_ trimmed: String) throws(TeXError) -> TeXColumnAlign {
    if let b = utf8SingleASCIIByte(trimmed) {
      switch b {
      case 0x6C: return .left // 'l'
      case 0x63: return .center // 'c'
      case 0x72: return .right // 'r'
      default: break
      }
    }
    throw TeXError.unexpectedToken(trimmed)
  }

  // MARK: - Delimiters

  private mutating func parseDelimiter(allowNull: Bool) throws(TeXError) -> String {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.unmatchedDelimiter
    }
    switch tok {
    case .symbol(let text) where utf8Equals(text, "."):
      guard allowNull else { throw TeXError.unmatchedDelimiter }
      advance()
      return ""
    case .symbol(let text):
      guard utf8ScalarCount(text) == 1,
        let scalar = utf8FirstScalarValue(text),
        let delim = TeXSymbols.charDelimiter(for: scalar)
      else {
        throw TeXError.unmatchedDelimiter
      }
      advance()
      return delim
    case .controlSequence(let name):
      if TeXSymbols.isUntrustedCommand(name) {
        throw TeXError.untrustedCommand(utf8Concat("\\", name))
      }
      guard let delim = TeXSymbols.controlDelimiter(named: name) else {
        throw TeXError.unmatchedDelimiter
      }
      advance()
      return delim
    default:
      throw TeXError.unmatchedDelimiter
    }
  }

  private mutating func parseLeftRight() throws(TeXError) -> TeXNode {
    let openDelim = try parseDelimiter(allowNull: true)
    return try withDepth { parser throws(TeXError) in
      var segments: [TeXDelimitedSegment] = []
      var currentMiddle: String? = nil

      while true {
        let parsed = try parser.parseSequence(
          stop: StopCondition(closeBrace: true, rightOrMiddle: true, endEnv: true, tableCell: true),
          allowTags: false
        )
        segments.append(TeXDelimitedSegment(middle: currentMiddle, content: parsed.nodes))

        guard let tok = parser.peek() else {
          throw TeXError.unmatchedDelimiter
        }
        if case .controlSequence(let name) = tok {
          if utf8Equals(name, "middle") {
            parser.advance()
            currentMiddle = try parser.parseDelimiter(allowNull: true)
            continue
          }
          if utf8Equals(name, "right") {
            parser.advance()
            let closeDelim = try parser.parseDelimiter(allowNull: true)
            return .delimited(open: openDelim, segments: segments, close: closeDelim)
          }
        }
        throw TeXError.unmatchedDelimiter
      }
    }
  }

  // MARK: - Negation (`\not`)

  private mutating func parseNot() throws(TeXError) -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument("\\not")
    }
    switch tok {
    case .symbol(let base):
      if utf8Equals(base, "$") {
        throw TeXError.unexpectedToken("$")
      }
      advance()
      if let negated = TeXSymbols.notNegation(for: base) {
        return plainOperator(negated)
      }
      return plainOperator(utf8Concat(base, "\u{0338}"))
    case .controlSequence(let nextName):
      if TeXSymbols.isUntrustedCommand(nextName) {
        throw TeXError.untrustedCommand(utf8Concat("\\", nextName))
      }
      guard let info = TeXSymbols.symbol(named: nextName) else {
        throw TeXError.unexpectedToken(utf8Concat("\\", nextName))
      }
      advance()
      if let negated = TeXSymbols.notNegation(for: info.text) {
        return plainOperator(negated)
      }
      return plainOperator(utf8Concat(info.text, "\u{0338}"))
    default:
      throw TeXError.unexpectedToken(tok.displayText)
    }
  }

  // MARK: - Optional Brackets, Dimensions & Text Mode

  private mutating func parseOptionalBracketMath() throws(TeXError) -> TeXNode? {
    skipWhitespace()
    guard isSymbolASCII(peek(), 0x5B) else { return nil }
    advance()
    return try withDepth { parser throws(TeXError) in
      let parsed = try parser.parseSequence(stop: StopCondition(closeBracket: true), allowTags: false)
      guard parser.isSymbolASCII(parser.advance(), 0x5D) else {
        throw TeXError.unclosedGroup
      }
      return TeXNode.makeRow(parsed.nodes)
    }
  }

  private mutating func parseOptionalBracketText() throws(TeXError) -> String? {
    skipWhitespace()
    guard isSymbolASCII(peek(), 0x5B) else { return nil }
    advance()
    var out = TeXByteBuffer(capacity: 16)
    while let tok = advance() {
      if case .symbol(let text) = tok, utf8Equals(text, "]") {
        return out.build()
      }
      if case .controlSequence(let name) = tok, TeXSymbols.isUntrustedCommand(name) {
        throw TeXError.untrustedCommand(utf8Concat("\\", name))
      }
      out.append(tok.displayText)
    }
    throw TeXError.unclosedGroup
  }

  private mutating func parseRawBracedText(for command: String) throws(TeXError) -> String {
    skipWhitespace()
    guard case .some(.openBrace) = peek() else {
      throw TeXError.missingArgument(command)
    }
    advance()
    return try withDepth { parser throws(TeXError) in
      var out = TeXByteBuffer(capacity: 32)
      var braceLevel = 1
      while let tok = parser.advance() {
        switch tok {
        case .openBrace:
          braceLevel += 1
          if parser.depth + braceLevel - 1 > Self.maxDepth {
            throw TeXError.nestingTooDeep
          }
          out.append(0x7B)
        case .closeBrace:
          braceLevel -= 1
          if braceLevel == 0 {
            return out.build()
          }
          out.append(0x7D)
        case .controlSequence(let name):
          if TeXSymbols.isUntrustedCommand(name) {
            throw TeXError.untrustedCommand(utf8Concat("\\", name))
          }
          out.append(0x5C)
          out.append(name)
        default:
          out.append(tok.displayText)
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private mutating func parsePlainBracedText(for command: String) throws(TeXError) -> String {
    skipWhitespace()
    guard case .some(.openBrace) = peek() else {
      throw TeXError.missingArgument(command)
    }
    advance()
    return try withDepth { parser throws(TeXError) in
      var out = TeXByteBuffer(capacity: 32)
      var braceLevel = 1
      while let tok = parser.advance() {
        switch tok {
        case .openBrace:
          braceLevel += 1
          if parser.depth + braceLevel - 1 > Self.maxDepth {
            throw TeXError.nestingTooDeep
          }
        case .closeBrace:
          braceLevel -= 1
          if braceLevel == 0 {
            return out.build()
          }
        case .whitespace:
          out.append(0x20)
        case .tilde:
          out.append("\u{00A0}")
        case .controlSequence(let name):
          if TeXSymbols.isUntrustedCommand(name) {
            throw TeXError.untrustedCommand(utf8Concat("\\", name))
          }
          if let escaped = parser.textEscapedCommand(name) {
            out.append(escaped)
          } else if let sym = TeXSymbols.symbol(named: name) {
            out.append(sym.text)
          } else {
            throw TeXError.unexpectedToken(utf8Concat("\\", name))
          }
        default:
          out.append(tok.displayText)
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private mutating func parseDimensionArgument(for command: String) throws(TeXError) -> String {
    skipWhitespace()
    if case .some(.openBrace) = peek() {
      return try parseRawBracedText(for: command)
    }
    guard let first = peek() else {
      throw TeXError.missingArgument(command)
    }
    try checkUntrustedControlSequence(first)

    var out = TeXByteBuffer(capacity: 16)
    // Optional leading sign.
    if isSymbolASCII(peek(), 0x2B) || isSymbolASCII(peek(), 0x2D) {
      if let tok = advance() {
        out.append(tok.displayText)
      }
      try checkUntrustedControlSequence(peek())
    }
    // Numeric portion: digits and at most one decimal point.
    var sawDot = false
    while let tok = peek() {
      if case .digit = tok {
        out.append(tok.displayText)
        advance()
      } else if isSymbolASCII(tok, 0x2E) && !sawDot {
        sawDot = true
        out.append(0x2E)
        advance()
      } else {
        break
      }
    }
    try checkUntrustedControlSequence(peek())

    // Reject scientific notation directly attached to a number (e.g. `1e309em`).
    if case .some(.letter(let s)) = peek(),
      let b = utf8SingleASCIIByte(s),
      b == 0x65 || b == 0x45
    {
      let afterE = peek(1)
      let isExponent: Bool
      if case .some(.digit) = afterE {
        isExponent = true
      } else if isSymbolASCII(afterE, 0x2B) || isSymbolASCII(afterE, 0x2D) {
        isExponent = true
      } else {
        isExponent = false
      }
      if isExponent {
        while let tok = peek(),
          isDigitOrASCIILetter(tok) || isSymbolASCII(tok, 0x2B)
            || isSymbolASCII(tok, 0x2D) || isSymbolASCII(tok, 0x2E)
        {
          out.append(tok.displayText)
          advance()
        }
        try checkUntrustedControlSequence(peek())
        return out.build()
      }
    }
    // Optional spaces between number and 2-letter TeX unit.
    skipWhitespace()
    try checkUntrustedControlSequence(peek())
    var unitLetters = 0
    while case .some(.letter(let s)) = peek(),
      utf8SingleASCIIByte(s) != nil,
      unitLetters < 2
    {
      out.append(s)
      advance()
      unitLetters += 1
    }
    if unitLetters < 2 {
      try checkUntrustedControlSequence(peek())
    }
    return out.build()
  }

  private func isDigitOrASCIILetter(_ tok: TeXToken) -> Bool {
    switch tok {
    case .digit:
      return true
    case .letter(let s):
      return utf8SingleASCIIByte(s) != nil
    default:
      return false
    }
  }

  private mutating func parseTextArgument(
    style: TeXTextStyle,
    command: String
  ) throws(TeXError) -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument(command)
    }
    switch tok {
    case .openBrace:
      break
    case .closeBrace, .alignmentTab, .superscript, .subscript_, .apostrophe, .whitespace:
      throw TeXError.missingArgument(command)
    case .symbol(let s) where utf8Equals(s, "$"):
      throw TeXError.unexpectedToken("$")
    case .tilde:
      advance()
      return .text("\u{00A0}", style: style)
    case .digit, .letter, .symbol:
      advance()
      return .text(tok.displayText, style: style)
    case .controlSequence(let name):
      advance()
      if TeXSymbols.isUntrustedCommand(name) {
        throw TeXError.untrustedCommand(utf8Concat("\\", name))
      }
      if let nestedStyle = textStyleCommand(name) {
        let nestedCmd = utf8Concat("\\", name)
        return try withDepth { parser throws(TeXError) in
          try parser.parseTextArgument(style: nestedStyle, command: nestedCmd)
        }
      }
      if let escaped = textEscapedCommand(name) {
        return .text(escaped, style: style)
      }
      if let sym = TeXSymbols.symbol(named: name) {
        return .text(sym.text, style: style)
      }
      throw TeXError.unexpectedToken(utf8Concat("\\", name))
    }
    advance()
    return try withDepth { parser throws(TeXError) in
      var parts: [TeXNode] = []
      var buffer = TeXByteBuffer(capacity: 32)

      func flushBuffer() {
        if !buffer.isEmpty {
          parts.append(.text(buffer.build(), style: style))
          buffer.clear()
        }
      }

      while let next = parser.advance() {
        switch next {
        case .closeBrace:
          flushBuffer()
          if parts.isEmpty {
            return .text("", style: style)
          }
          return TeXNode.makeRow(parts)

        case .openBrace:
          flushBuffer()
          parser.index -= 1
          parts.append(try parser.parseTextArgument(style: style, command: command))

        case .whitespace:
          buffer.append(0x20)

        case .tilde:
          buffer.append("\u{00A0}")

        case .symbol(let s) where utf8Equals(s, "$"):
          flushBuffer()
          let inlineMath = try parser.withDepth { innerParser throws(TeXError) in
            try innerParser.parseSequence(stop: StopCondition(dollar: true), allowTags: false)
          }
          guard parser.isSymbolASCII(parser.advance(), 0x24) else {
            throw TeXError.unclosedGroup
          }
          if !inlineMath.nodes.isEmpty {
            parts.append(TeXNode.makeRow(inlineMath.nodes))
          }

        case .controlSequence(let name):
          if TeXSymbols.isUntrustedCommand(name) {
            throw TeXError.untrustedCommand(utf8Concat("\\", name))
          }
          if let nestedStyle = parser.textStyleCommand(name) {
            flushBuffer()
            parts.append(
              try parser.parseTextArgument(style: nestedStyle, command: utf8Concat("\\", name)))
          } else if let escaped = parser.textEscapedCommand(name) {
            buffer.append(escaped)
          } else if let sym = TeXSymbols.symbol(named: name) {
            buffer.append(sym.text)
          } else {
            throw TeXError.unexpectedToken(utf8Concat("\\", name))
          }

        default:
          buffer.append(next.displayText)
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private func textStyleCommand(_ name: String) -> TeXTextStyle? {
    if utf8Equals(name, "text") || utf8Equals(name, "mbox") { return .normal }
    if utf8Equals(name, "textrm") { return .roman }
    if utf8Equals(name, "textbf") { return .bold }
    if utf8Equals(name, "textit") { return .italic }
    if utf8Equals(name, "texttt") { return .monospace }
    if utf8Equals(name, "textsf") { return .sansSerif }
    return nil
  }

  private func textEscapedCommand(_ name: String) -> String? {
    utf8BinarySearchLookup(Self.textEscapedCommandsSorted, name)
  }

  // MARK: - Substack & Environments

  private mutating func parseSubstack() throws(TeXError) -> TeXNode {
    skipWhitespace()
    guard case .some(.openBrace) = advance() else {
      throw TeXError.missingArgument("\\substack")
    }
    return try withDepth { parser throws(TeXError) in
      var rows: [TeXTableRow] = []
      while true {
        let parsed = try parser.parseSequence(
          stop: StopCondition(closeBrace: true, tableCell: true),
          allowTags: false
        )
        let rowNode = TeXNode.makeRow(parsed.nodes)
        guard let tok = parser.peek() else {
          throw TeXError.unclosedGroup
        }
        if case .closeBrace = tok {
          parser.advance()
          if rows.isEmpty || parsed.consumedExpression {
            rows.append(
              TeXTableRow(cells: [rowNode], spacingAfterEm: nil, tag: .none, hlineAfter: .none)
            )
            if rows.count > Self.maxTableCells {
              throw TeXError.tokenLimitExceeded
            }
          }
          return .substack(rows)
        }
        if case .controlSequence(let name) = tok,
          utf8Equals(name, "\\") || utf8Equals(name, "cr")
        {
          let isDoubleBackslash = utf8Equals(name, "\\")
          parser.advance()
          var spacingAfterEm: Double? = nil
          if isDoubleBackslash {
            parser.skipWhitespace()
            if parser.isSymbolASCII(parser.peek(), 0x2A) { parser.advance() }
            if let rawLen = try parser.parseOptionalBracketText() {
              spacingAfterEm = try TeXSymbols.parseDimension(
                rawLen, allowNegative: true, maxAbsEm: 20.0)
            }
          }
          rows.append(
            TeXTableRow(
              cells: [rowNode], spacingAfterEm: spacingAfterEm, tag: .none, hlineAfter: .none)
          )
          if rows.count > Self.maxTableCells {
            throw TeXError.tokenLimitExceeded
          }
          continue
        }
        throw TeXError.unexpectedToken(tok.displayText)
      }
    }
  }

  private mutating func parseEnvironment(_ envName: String) throws(TeXError) -> TeXNode {
    return try withDepth { parser throws(TeXError) in
      guard let envKind = utf8BinarySearchLookup(Self.environmentNamesSorted, envName) else {
        throw TeXError.unknownEnvironment(envName)
      }
      switch envKind {
      case .matrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: nil, close: nil, small: false), rows: rows.rows)

      case .pmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "(", close: ")", small: false), rows: rows.rows)

      case .bmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "[", close: "]", small: false), rows: rows.rows)

      case .Bmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "{", close: "}", small: false), rows: rows.rows)

      case .vmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "|", close: "|", small: false), rows: rows.rows)

      case .Vmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "‖", close: "‖", small: false), rows: rows.rows)

      case .smallmatrix:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: nil, close: nil, small: true), rows: rows.rows)

      case .cases:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: false, right: false), rows: rows.rows)

      case .dcases:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: true, right: false), rows: rows.rows)

      case .rcases:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: false, right: true), rows: rows.rows)

      case .aligned, .split:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .aligned(numbered: false, blockEquation: false), rows: rows.rows)

      case .align:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: true)
        return .table(kind: .aligned(numbered: true, blockEquation: true), rows: rows.rows)

      case .alignStar:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .aligned(numbered: false, blockEquation: true), rows: rows.rows)

      case .gathered:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .gathered(numbered: false, blockEquation: false), rows: rows.rows)

      case .gather:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: true)
        return .table(kind: .gathered(numbered: true, blockEquation: true), rows: rows.rows)

      case .gatherStar:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .gathered(numbered: false, blockEquation: true), rows: rows.rows)

      case .equation:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: false, allowHline: false,
          allowTags: true, numberedByDefault: true)
        guard rows.rows.count == 1, rows.rows[0].cells.count == 1 else {
          throw TeXError.unexpectedToken(utf8Concat("\\begin{", envName, "}"))
        }
        return .table(kind: .equation(numbered: true), rows: rows.rows)

      case .equationStar:
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: false, allowHline: false,
          allowTags: true, numberedByDefault: false)
        guard rows.rows.count == 1, rows.rows[0].cells.count == 1 else {
          throw TeXError.unexpectedToken(utf8Concat("\\begin{", envName, "}"))
        }
        return .table(kind: .equation(numbered: false), rows: rows.rows)

      case .array:
        let specRaw = try parser.parseRawBracedText(for: "\\begin{array}")
        let spec = try parser.parseArrayColumnSpec(specRaw)
        let parsed = try parser.parseTableRows(
          environment: envName,
          allowColumns: true,
          maxDeclaredColumns: spec.alignments.count,
          fixedColumnCount: spec.alignments.count,
          allowRowBreaks: true,
          allowHline: true,
          allowTags: false,
          numberedByDefault: false
        )
        return .table(
          kind: .array(
            alignments: spec.alignments,
            columnLines: spec.columnLines,
            leftBorder: spec.leftBorder,
            rightBorder: spec.rightBorder,
            topBorder: parsed.topBorder,
            bottomBorder: parsed.bottomBorder
          ),
          rows: parsed.rows
        )

      case .subarray:
        let specRaw = TeXSymbols.trimASCIIWhitespace(
          try parser.parseRawBracedText(for: "\\begin{subarray}"))
        let alignment = try parser.parseSingleColumnAlign(specRaw)
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .subarray(alignment: alignment), rows: rows.rows)
      }
    }
  }

  private struct ParsedArraySpec {
    var alignments: [TeXColumnAlign]
    var columnLines: [TeXLineStyle]
    var leftBorder: TeXLineStyle
    var rightBorder: TeXLineStyle
  }

  private func parseArrayColumnSpec(_ raw: String) throws(TeXError) -> ParsedArraySpec {
    var alignments: [TeXColumnAlign] = []
    var columnLines: [TeXLineStyle] = []
    var leftBorder: TeXLineStyle = .none
    var rightBorder: TeXLineStyle = .none
    var pendingLine: TeXLineStyle = .none

    let bytes = Array(raw.utf8)
    var pos = 0
    while pos < bytes.count {
      let decoded = utf8DecodeScalar(in: bytes, at: pos)
      let scalar = decoded.value
      pos = decoded.nextIndex
      switch scalar {
      case 0x20, 0x09, 0x0A, 0x0D:
        continue
      case 0x7C: // '|'
        pendingLine = .solid
      case 0x3A: // ':'
        if pendingLine == .none {
          pendingLine = .dashed
        }
      case 0x6C: // 'l'
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.left)
      case 0x63: // 'c'
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.center)
      case 0x72: // 'r'
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.right)
      default:
        throw TeXError.unexpectedToken(utf8String(scalarValue: scalar))
      }
      if alignments.count > Self.maxTableColumns {
        throw TeXError.tokenLimitExceeded
      }
    }

    guard !alignments.isEmpty else {
      throw TeXError.unexpectedToken(raw)
    }
    rightBorder = pendingLine
    return ParsedArraySpec(
      alignments: alignments,
      columnLines: columnLines,
      leftBorder: leftBorder,
      rightBorder: rightBorder
    )
  }

  private struct ParsedTableRows {
    var rows: [TeXTableRow]
    var topBorder: TeXLineStyle
    var bottomBorder: TeXLineStyle
  }

  private mutating func parseTableRows(
    environment: String,
    allowColumns: Bool,
    maxDeclaredColumns: Int?,
    fixedColumnCount: Int?,
    allowRowBreaks: Bool,
    allowHline: Bool,
    allowTags: Bool,
    numberedByDefault: Bool
  ) throws(TeXError) -> ParsedTableRows {
    var rows: [TeXTableRow] = []
    var currentCells: [TeXNode] = []
    var currentTag: TeXRowTag = .none
    var topBorder: TeXLineStyle = .none
    var bottomBorder: TeXLineStyle = .none
    var totalCells = 0
    var maxActualColumns = 1
    var hasTagColumn = false

    func rowRequiresTagColumn(_ tag: TeXRowTag) -> Bool {
      guard allowTags else { return false }
      if numberedByDefault {
        if case .suppressed = tag { return false }
        return true
      }
      if case .explicit = tag {
        return true
      }
      return false
    }

    func validateRectangularDimensions() throws(TeXError) {
      let dataCols = max(fixedColumnCount ?? 1, maxActualColumns)
      let effectiveColumns = dataCols + (hasTagColumn ? 1 : 0)
      if rows.count > Self.maxTableCells / effectiveColumns {
        throw TeXError.tokenLimitExceeded
      }
    }

    func appendRow(spacingAfterEm: Double?, hlineAfter: TeXLineStyle) throws(TeXError) {
      if !hasTagColumn && rowRequiresTagColumn(currentTag) {
        hasTagColumn = true
      }
      rows.append(
        TeXTableRow(
          cells: currentCells,
          spacingAfterEm: spacingAfterEm,
          tag: currentTag,
          hlineAfter: hlineAfter
        )
      )
      try validateRectangularDimensions()
    }

    // Consume leading `\hline` directives before the first row when supported.
    if allowHline {
      while true {
        skipWhitespace()
        if isControlSequence(peek(), "hline") {
          advance()
          topBorder = .solid
        } else {
          break
        }
      }
    }

    while true {
      let cellSeq = try parseSequence(
        stop: StopCondition(endEnv: true, tableCell: true),
        allowTags: allowTags
      )
      let cellNode = TeXNode.makeRow(cellSeq.nodes)
      if !cellSeq.tag.isNone {
        currentTag = try mergeRowTag(currentTag, with: cellSeq.tag)
      }

      guard let tok = peek() else {
        throw TeXError.unclosedGroup
      }

      switch tok {
      case .alignmentTab:
        guard allowColumns else {
          throw TeXError.unexpectedToken("&")
        }
        advance()
        currentCells.append(cellNode)
        totalCells += 1
        let colLimit = maxDeclaredColumns ?? Self.maxTableColumns
        if currentCells.count >= colLimit {
          if let declared = maxDeclaredColumns, currentCells.count >= declared {
            // Next cell will exceed declared column count.
            throw TeXError.unexpectedToken("&")
          }
          if currentCells.count >= Self.maxTableColumns {
            throw TeXError.tokenLimitExceeded
          }
        }
        if totalCells > Self.maxTableCells {
          throw TeXError.tokenLimitExceeded
        }

      case .controlSequence(let name)
        where utf8Equals(name, "\\") || utf8Equals(name, "cr"):
        guard allowRowBreaks else {
          throw TeXError.unexpectedToken(tok.displayText)
        }
        let isDoubleBackslash = utf8Equals(name, "\\")
        advance()
        var spacingAfterEm: Double? = nil
        if isDoubleBackslash {
          skipWhitespace()
          if isSymbolASCII(peek(), 0x2A) { advance() }
          if let rawLen = try parseOptionalBracketText() {
            spacingAfterEm = try TeXSymbols.parseDimension(
              rawLen, allowNegative: true, maxAbsEm: 20.0)
          }
        }

        currentCells.append(cellNode)
        totalCells += 1
        if totalCells > Self.maxTableCells {
          throw TeXError.tokenLimitExceeded
        }
        if currentCells.count > maxActualColumns {
          maxActualColumns = currentCells.count
        }

        var hlineAfter: TeXLineStyle = .none
        if allowHline {
          while true {
            skipWhitespace()
            if isControlSequence(peek(), "hline") {
              advance()
              hlineAfter = .solid
            } else {
              break
            }
          }
        }

        try appendRow(spacingAfterEm: spacingAfterEm, hlineAfter: hlineAfter)
        currentCells = []
        currentTag = .none

        // If `\end{...}` follows immediately after `\\` (with optional `\hline`),
        // any `\hline` belongs to the table's bottom border and no phantom empty row is added.
        skipWhitespace()
        if isControlSequence(peek(), "end") {
          advance()
          let foundEnv = TeXSymbols.trimASCIIWhitespace(try parseRawBracedText(for: "\\end"))
          guard utf8Equals(foundEnv, environment) else {
            throw TeXError.mismatchedEnvironment(expected: environment, found: foundEnv)
          }
          if let lastIdx = rows.indices.last, rows[lastIdx].hlineAfter != .none {
            bottomBorder = rows[lastIdx].hlineAfter
            rows[lastIdx].hlineAfter = .none
          }
          return ParsedTableRows(rows: rows, topBorder: topBorder, bottomBorder: bottomBorder)
        }

      case .controlSequence(let name) where utf8Equals(name, "hline"):
        // Valid `\hline` directives only appear at the beginning of a rule-supporting
        // environment or immediately after a row break (`\\` / `\cr`), both consumed above.
        throw TeXError.unexpectedToken("\\hline")

      case .controlSequence(let name) where utf8Equals(name, "end"):
        advance()
        let foundEnv = TeXSymbols.trimASCIIWhitespace(try parseRawBracedText(for: "\\end"))
        guard utf8Equals(foundEnv, environment) else {
          throw TeXError.mismatchedEnvironment(expected: environment, found: foundEnv)
        }
        let hasTrailingContent =
          !currentCells.isEmpty || cellSeq.consumedExpression || !currentTag.isNone
        if hasTrailingContent || rows.isEmpty {
          currentCells.append(cellNode)
          totalCells += 1
          if totalCells > Self.maxTableCells {
            throw TeXError.tokenLimitExceeded
          }
          if currentCells.count > maxActualColumns {
            maxActualColumns = currentCells.count
          }
          try appendRow(spacingAfterEm: nil, hlineAfter: .none)
        } else {
          try validateRectangularDimensions()
        }
        return ParsedTableRows(rows: rows, topBorder: topBorder, bottomBorder: bottomBorder)

      default:
        throw TeXError.unexpectedToken(tok.displayText)
      }
    }
  }
}
