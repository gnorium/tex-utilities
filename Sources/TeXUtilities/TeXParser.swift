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

  mutating func parseDocument() throws -> TeXNode {
    let parsed = try parseSequence(stop: StopCondition(), allowTags: true)
    skipWhitespace()
    if let leftover = peek() {
      switch leftover {
      case .closeBrace:
        throw TeXError.unexpectedToken("}")
      case .controlSequence("right"), .controlSequence("middle"):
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
      return .taggedEquation(content: content, tag: text, parenthesized: parenthesized)
    case .none, .auto, .suppressed:
      if case .empty = content {
        throw TeXError.emptyInput
      }
      return content
    }
  }

  // MARK: - Cursor & Depth Helpers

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
    while index < tokens.count, tokens[index] == .whitespace {
      index += 1
    }
  }

  private mutating func withDepth<T>(_ body: (inout TeXParser) throws -> T) throws -> T {
    depth += 1
    if depth > Self.maxDepth {
      depth -= 1
      throw TeXError.nestingTooDeep
    }
    defer { depth -= 1 }
    return try body(&self)
  }

  // MARK: - Sequence Parsing

  private mutating func parseSequence(stop: StopCondition, allowTags: Bool) throws -> ParsedSequence {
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
      case .symbol("$"):
        throw TeXError.unexpectedToken("$")
      case .controlSequence("right"), .controlSequence("middle"):
        throw TeXError.unmatchedDelimiter
      case .controlSequence("end"):
        throw TeXError.unexpectedToken("\\end")
      case .controlSequence("hline"):
        throw TeXError.unexpectedToken("\\hline")
      case .controlSequence("\\"), .controlSequence("cr"):
        throw TeXError.unexpectedToken(tok.displayText)
      default:
        break
      }

      // Infix fraction commands split the enclosing group/cell into numerator and denominator.
      if case .controlSequence(let name) = tok, let infixKind = infixKind(for: name) {
        guard infixPending == nil else {
          throw TeXError.unexpectedToken("\\" + name)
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
        let rest = try withDepth { try $0.parseSequence(stop: subStop, allowTags: allowTags) }
        if rest.tag != .none {
          rowTag = try mergeRowTag(rowTag, with: rest.tag)
        }
        items.append(.mathStyle(style, TeXNode.makeRow(rest.nodes)))
        consumedExpression = true
        continue
      }

      // `\color{c}` affects the remainder of the current group (stopping before infix fraction).
      if case .controlSequence("color") = tok {
        advance()
        let rawColor = try parseRawBracedText(for: "\\color")
        let color = try TeXSymbols.validateColor(rawColor)
        var subStop = stop
        subStop.infix = true
        let rest = try withDepth { try $0.parseSequence(stop: subStop, allowTags: allowTags) }
        if rest.tag != .none {
          rowTag = try mergeRowTag(rowTag, with: rest.tag)
        }
        items.append(.color(color, TeXNode.makeRow(rest.nodes)))
        consumedExpression = true
        continue
      }

      // Equation tagging / numbering directives.
      if case .controlSequence("tag") = tok {
        advance()
        skipWhitespace()
        var starred = false
        if peek() == .symbol("*") {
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

      if case .controlSequence("notag") = tok {
        guard allowTags else {
          throw TeXError.unexpectedToken("\\notag")
        }
        advance()
        rowTag = try mergeRowTag(rowTag, with: .suppressed, tokenName: "\\notag")
        consumedExpression = true
        continue
      }

      if case .controlSequence("nonumber") = tok {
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
  ) throws -> TeXRowTag {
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
    case .symbol("]"):
      return stop.closeBracket
    case .symbol("$"):
      return stop.dollar
    case .alignmentTab:
      return stop.tableCell
    case .controlSequence("right"), .controlSequence("middle"):
      return stop.rightOrMiddle
    case .controlSequence("end"):
      return stop.endEnv
    case .controlSequence("\\"), .controlSequence("cr"), .controlSequence("hline"):
      return stop.tableCell
    case .controlSequence(let name) where stop.infix && infixKind(for: name) != nil:
      return true
    default:
      return false
    }
  }

  private func infixKind(for name: String) -> TeXInfixKind? {
    switch name {
    case "over": return .over
    case "atop": return .atop
    case "choose": return .choose
    case "brace": return .brace
    case "brack": return .brack
    default: return nil
    }
  }

  private func makeInfixFraction(kind: TeXInfixKind, numerator: TeXNode, denominator: TeXNode) -> TeXNode {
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
    switch name {
    case "displaystyle": return .display
    case "textstyle": return .text
    case "scriptstyle": return .script
    case "scriptscriptstyle": return .scriptScript
    default: return nil
    }
  }

  // MARK: - Atoms & Scripts

  private mutating func parseAtomWithScripts() throws -> TeXNode {
    skipWhitespace()
    let base: TeXNode
    if let tok = peek(), tok == .superscript || tok == .subscript_ || tok == .apostrophe {
      // Script with implicit empty base (e.g. `^2`, `_n`, `'`).
      base = .empty
    } else {
      base = try parseAtom()
    }

    var sub: TeXNode? = nil
    var sup: TeXNode? = nil
    var primeCount = 0
    var limitsMode: TeXLimitsMode = .default

    while true {
      skipWhitespace()
      guard let next = peek() else { break }
      switch next {
      case .controlSequence("limits"):
        guard base.isOperatorAtom, sub == nil, sup == nil, primeCount == 0 else {
          throw TeXError.unexpectedToken("\\limits")
        }
        advance()
        limitsMode = .limits
      case .controlSequence("nolimits"):
        guard base.isOperatorAtom, sub == nil, sup == nil, primeCount == 0 else {
          throw TeXError.unexpectedToken("\\nolimits")
        }
        advance()
        limitsMode = .noLimits
      case .apostrophe:
        guard sup == nil else {
          throw TeXError.unexpectedToken("'")
        }
        advance()
        primeCount += 1
      case .subscript_:
        guard sub == nil else {
          throw TeXError.unexpectedToken("_")
        }
        advance()
        sub = try parseMandatoryArgument(for: "_")
      case .superscript:
        guard sup == nil else {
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

    guard sub != nil || effectiveSup != nil else {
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
    default: text = String(repeating: "′", count: count)
    }
    return .operator_(
      text, stretchy: nil, fence: nil, form: nil,
      largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
  }

  private mutating func parseAtom() throws -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.unexpectedToken("EOF")
    }

    switch tok {
    case .digit:
      return parseNumber()

    case .symbol("."):
      if case .digit = peek(1) {
        return parseNumber()
      }
      advance()
      return plainOperator(".")

    case .letter(let scalar):
      advance()
      return .identifier(String(scalar), upright: false)

    case .tilde:
      advance()
      return .space(widthEm: "0.25em")

    case .openBrace:
      return try parseExplicitMathGroup()

    case .symbol(let scalar):
      advance()
      return nodeForSymbolScalar(scalar)

    case .controlSequence(let name):
      advance()
      return try parseControlSequence(name)

    default:
      throw TeXError.unexpectedToken(tok.displayText)
    }
  }

  private mutating func parseNumber() -> TeXNode {
    var out = ""
    while case .digit(let byte) = peek() {
      advance()
      out.append(Character(Unicode.Scalar(byte)))
    }
    if peek() == .symbol("."), case .digit = peek(1) {
      advance()
      out.append(".")
      while case .digit(let byte) = peek() {
        advance()
        out.append(Character(Unicode.Scalar(byte)))
      }
    }
    return .number(out)
  }

  private func nodeForSymbolScalar(_ scalar: Unicode.Scalar) -> TeXNode {
    if let bigOp = TeXSymbols.directUnicodeBigOperators[scalar] {
      return node(for: bigOp)
    }
    switch scalar.value {
    case 0x2D: // ASCII hyphen-minus -> mathematical minus sign U+2212
      return plainOperator("−")
    case 0x2A: // ASCII asterisk -> mathematical asterisk operator U+2217
      return plainOperator("∗")
    case 0x28, 0x5B: // ( [
      return .operator_(
        String(scalar), stretchy: false, fence: true, form: "prefix",
        largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
    case 0x29, 0x5D: // ) ]
      return .operator_(
        String(scalar), stretchy: false, fence: true, form: "postfix",
        largeOp: false, movableLimits: nil, minSize: nil, maxSize: nil, symmetric: nil)
    case 0x0391...0x03A9: // Direct Unicode uppercase Greek
      return .identifier(String(scalar), upright: true)
    case 0x03B1...0x03C9, 0x03D1, 0x03D5, 0x03D6, 0x03F0, 0x03F1, 0x03F5:
      return .identifier(String(scalar), upright: false)
    default:
      return plainOperator(String(scalar))
    }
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

  private mutating func parseExplicitMathGroup() throws -> TeXNode {
    .group(try parseBracedGroup())
  }

  private mutating func parseBracedGroup() throws -> TeXNode {
    guard advance() == .openBrace else {
      throw TeXError.unexpectedToken("{")
    }
    return try withDepth { parser in
      let parsed = try parser.parseSequence(stop: StopCondition(closeBrace: true), allowTags: false)
      guard parser.advance() == .closeBrace else {
        throw TeXError.unclosedGroup
      }
      return TeXNode.makeRow(parsed.nodes)
    }
  }

  /// Parses one mandatory TeX argument: either a `{...}` group or a single token/command.
  /// Crucially, unbraced digits consume only a single digit so `\frac12` and `x^12` follow TeX rules.
  private mutating func parseMandatoryArgument(for command: String) throws -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument(command)
    }
    switch tok {
    case .openBrace:
      return try parseBracedGroup()
    case .digit(let byte):
      advance()
      return .number(String(Unicode.Scalar(byte)))
    case .letter(let scalar):
      advance()
      return .identifier(String(scalar), upright: false)
    case .tilde:
      advance()
      return .space(widthEm: "0.25em")
    case .symbol(let scalar):
      if scalar == "$" {
        throw TeXError.unexpectedToken("$")
      }
      advance()
      return nodeForSymbolScalar(scalar)
    case .controlSequence(let name):
      advance()
      return try withDepth { try $0.parseControlSequence(name) }
    case .closeBrace, .alignmentTab, .superscript, .subscript_, .apostrophe, .whitespace:
      throw TeXError.missingArgument(command)
    }
  }

  // MARK: - Control Sequences

  private mutating func parseControlSequence(_ name: String) throws -> TeXNode {
    if TeXSymbols.untrustedCommands.contains(name) {
      throw TeXError.untrustedCommand("\\" + name)
    }

    if let spaceWidth = TeXSymbols.spacingCommands[name] {
      return .space(widthEm: spaceWidth)
    }

    switch name {
    // Explicit horizontal spacing
    case "hspace":
      skipWhitespace()
      if peek() == .symbol("*") { advance() }
      let raw = try parseRawBracedText(for: "\\hspace")
      let em = try TeXSymbols.parseDimension(raw, allowNegative: true, maxAbsEm: 20.0)
      return .space(widthEm: TeXSymbols.formatEm(em))

    case "kern", "mkern":
      let raw = try parseDimensionArgument(for: "\\" + name)
      let em = try TeXSymbols.parseDimension(raw, allowNegative: true, maxAbsEm: 20.0)
      return .space(widthEm: TeXSymbols.formatEm(em))

    // Fractions & binomials
    case "frac", "dfrac", "tfrac":
      let num = try parseMandatoryArgument(for: "\\" + name)
      let den = try parseMandatoryArgument(for: "\\" + name)
      let style: TeXFractionStyle
      switch name {
      case "dfrac": style = .display
      case "tfrac": style = .text
      default: style = .normal
      }
      return .fraction(
        numerator: num, denominator: den,
        lineThickness: nil, style: style, open: nil, close: nil)

    case "cfrac":
      let alignment: TeXColumnAlign
      if let rawAlign = try parseOptionalBracketText() {
        let trimmed = TeXSymbols.trimASCIIWhitespace(rawAlign)
        switch trimmed {
        case "l": alignment = .left
        case "c": alignment = .center
        case "r": alignment = .right
        default: throw TeXError.unexpectedToken(trimmed)
        }
      } else {
        alignment = .center
      }
      let num = try parseMandatoryArgument(for: "\\cfrac")
      let den = try parseMandatoryArgument(for: "\\cfrac")
      return .fraction(
        numerator: num, denominator: den,
        lineThickness: nil, style: .continued(alignment), open: nil, close: nil)

    case "binom", "dbinom", "tbinom":
      let num = try parseMandatoryArgument(for: "\\" + name)
      let den = try parseMandatoryArgument(for: "\\" + name)
      let style: TeXFractionStyle
      switch name {
      case "dbinom": style = .display
      case "tbinom": style = .text
      default: style = .normal
      }
      return .fraction(
        numerator: num, denominator: den,
        lineThickness: "0", style: style, open: "(", close: ")")

    // Radicals
    case "sqrt":
      let optIndex = try parseOptionalBracketMath()
      let radicand = try parseMandatoryArgument(for: "\\sqrt")
      return .sqrt(radicand: radicand, index: optIndex)

    // Over/under stacking
    case "overset", "stackrel":
      let top = try parseMandatoryArgument(for: "\\" + name)
      let base = try parseMandatoryArgument(for: "\\" + name)
      return .overUnder(base: base, over: top, under: nil)

    case "underset":
      let bot = try parseMandatoryArgument(for: "\\underset")
      let base = try parseMandatoryArgument(for: "\\underset")
      return .overUnder(base: base, over: nil, under: bot)

    // Stretchy delimiter pairs `\left ... \middle ... \right`
    case "left":
      return try parseLeftRight()

    // Math fonts
    case "mathrm": return .mathFont(.roman, try parseMandatoryArgument(for: "\\mathrm"))
    case "mathbf": return .mathFont(.bold, try parseMandatoryArgument(for: "\\mathbf"))
    case "mathit": return .mathFont(.italic, try parseMandatoryArgument(for: "\\mathit"))
    case "mathsf": return .mathFont(.sansSerif, try parseMandatoryArgument(for: "\\mathsf"))
    case "mathtt": return .mathFont(.monospace, try parseMandatoryArgument(for: "\\mathtt"))
    case "mathbb": return .mathFont(.doubleStruck, try parseMandatoryArgument(for: "\\mathbb"))
    case "mathcal": return .mathFont(.calligraphic, try parseMandatoryArgument(for: "\\mathcal"))
    case "mathfrak": return .mathFont(.fraktur, try parseMandatoryArgument(for: "\\mathfrak"))
    case "mathscr": return .mathFont(.script, try parseMandatoryArgument(for: "\\mathscr"))
    case "boldsymbol", "bm":
      return .mathFont(.boldItalic, try parseMandatoryArgument(for: "\\" + name))

    // Text mode commands
    case "text", "mbox": return try parseTextArgument(style: .normal, command: "\\" + name)
    case "textrm": return try parseTextArgument(style: .roman, command: "\\textrm")
    case "textbf": return try parseTextArgument(style: .bold, command: "\\textbf")
    case "textit": return try parseTextArgument(style: .italic, command: "\\textit")
    case "texttt": return try parseTextArgument(style: .monospace, command: "\\texttt")
    case "textsf": return try parseTextArgument(style: .sansSerif, command: "\\textsf")

    // Operator names and modulo operators
    case "operatorname":
      skipWhitespace()
      var starred = false
      if peek() == .symbol("*") {
        advance()
        starred = true
      }
      let opName = try parsePlainBracedText(for: starred ? "\\operatorname*" : "\\operatorname")
      return .namedFunction(opName, movableLimits: starred)

    case "bmod":
      return plainOperator("mod")

    case "mod":
      return .mod

    case "pmod":
      let arg = try parseMandatoryArgument(for: "\\pmod")
      return .pmod(arg)

    // Phantoms, struts, boxes, cancellation, color, raisebox, rule, substack
    case "phantom":
      return .phantom(.both, try parseMandatoryArgument(for: "\\phantom"))
    case "hphantom":
      return .phantom(.horizontal, try parseMandatoryArgument(for: "\\hphantom"))
    case "vphantom":
      return .phantom(.vertical, try parseMandatoryArgument(for: "\\vphantom"))
    case "strut":
      return .strut
    case "boxed":
      return .boxed(try parseMandatoryArgument(for: "\\boxed"))
    case "cancel":
      return .cancel(.up, try parseMandatoryArgument(for: "\\cancel"))
    case "bcancel":
      return .cancel(.down, try parseMandatoryArgument(for: "\\bcancel"))
    case "xcancel":
      return .cancel(.cross, try parseMandatoryArgument(for: "\\xcancel"))

    case "textcolor":
      let rawColor = try parseRawBracedText(for: "\\textcolor")
      let color = try TeXSymbols.validateColor(rawColor)
      let body = try parseMandatoryArgument(for: "\\textcolor")
      return .color(color, body)

    case "raisebox":
      let rawOffset = try parseRawBracedText(for: "\\raisebox")
      let em = try TeXSymbols.parseDimension(rawOffset, allowNegative: true, maxAbsEm: 20.0)
      let body = try parseMandatoryArgument(for: "\\raisebox")
      return .raiseBox(voffsetEm: TeXSymbols.formatEm(em), body)

    case "rule":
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

    case "substack":
      return try parseSubstack()

    case "not":
      return try parseNot()

    case "mathop", "mathrel", "mathbin", "mathord", "mathopen", "mathclose", "mathpunct", "mathinner":
      guard let atomClass = TeXAtomClass(rawValue: name) else {
        throw TeXError.unexpectedToken("\\" + name)
      }
      let arg = try parseMandatoryArgument(for: "\\" + name)
      return .mathClass(atomClass, arg)

    case "begin":
      let envName = try parseRawBracedText(for: "\\begin")
      return try parseEnvironment(TeXSymbols.trimASCIIWhitespace(envName))

    case "limits", "nolimits":
      throw TeXError.unexpectedToken("\\" + name)

    default:
      break
    }

    if let accent = TeXSymbols.accents[name] {
      let base = try parseMandatoryArgument(for: "\\" + name)
      return .accent(base: base, symbol: accent.symbol, stretchy: accent.stretchy, under: accent.under)
    }

    if let sizeInfo = TeXSymbols.sizeCommands[name] {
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

    if let fn = TeXSymbols.namedFunctions[name] {
      return .namedFunction(fn.text, movableLimits: fn.movableLimits)
    }

    if let sym = TeXSymbols.symbols[name] {
      return node(for: sym)
    }

    throw TeXError.unexpectedToken("\\" + name)
  }

  // MARK: - Delimiters

  private mutating func parseDelimiter(allowNull: Bool) throws -> String {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.unmatchedDelimiter
    }
    switch tok {
    case .symbol("."):
      guard allowNull else { throw TeXError.unmatchedDelimiter }
      advance()
      return ""
    case .symbol(let scalar):
      guard let delim = TeXSymbols.charDelimiters[scalar] else {
        throw TeXError.unmatchedDelimiter
      }
      advance()
      return delim
    case .controlSequence(let name):
      if TeXSymbols.untrustedCommands.contains(name) {
        throw TeXError.untrustedCommand("\\" + name)
      }
      guard let delim = TeXSymbols.controlDelimiters[name] else {
        throw TeXError.unmatchedDelimiter
      }
      advance()
      return delim
    default:
      throw TeXError.unmatchedDelimiter
    }
  }

  private mutating func parseLeftRight() throws -> TeXNode {
    let openDelim = try parseDelimiter(allowNull: true)
    return try withDepth { parser in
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
        if case .controlSequence("middle") = tok {
          parser.advance()
          currentMiddle = try parser.parseDelimiter(allowNull: true)
          continue
        }
        if case .controlSequence("right") = tok {
          parser.advance()
          let closeDelim = try parser.parseDelimiter(allowNull: true)
          return .delimited(open: openDelim, segments: segments, close: closeDelim)
        }
        throw TeXError.unmatchedDelimiter
      }
    }
  }

  // MARK: - Negation (`\not`)

  private mutating func parseNot() throws -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument("\\not")
    }
    switch tok {
    case .symbol(let scalar):
      advance()
      let base = String(scalar)
      if let negated = TeXSymbols.notNegations[base] {
        return plainOperator(negated)
      }
      return plainOperator(base + "\u{0338}")
    case .controlSequence(let nextName):
      if TeXSymbols.untrustedCommands.contains(nextName) {
        throw TeXError.untrustedCommand("\\" + nextName)
      }
      guard let info = TeXSymbols.symbols[nextName] else {
        throw TeXError.unexpectedToken("\\" + nextName)
      }
      advance()
      if let negated = TeXSymbols.notNegations[info.text] {
        return plainOperator(negated)
      }
      return plainOperator(info.text + "\u{0338}")
    default:
      throw TeXError.unexpectedToken(tok.displayText)
    }
  }

  // MARK: - Optional Brackets, Dimensions & Text Mode

  private mutating func parseOptionalBracketMath() throws -> TeXNode? {
    skipWhitespace()
    guard peek() == .symbol("[") else { return nil }
    advance()
    return try withDepth { parser in
      let parsed = try parser.parseSequence(stop: StopCondition(closeBracket: true), allowTags: false)
      guard parser.advance() == .symbol("]") else {
        throw TeXError.unclosedGroup
      }
      return TeXNode.makeRow(parsed.nodes)
    }
  }

  private mutating func parseOptionalBracketText() throws -> String? {
    skipWhitespace()
    guard peek() == .symbol("[") else { return nil }
    advance()
    var out = ""
    while let tok = advance() {
      if tok == .symbol("]") {
        return out
      }
      if case .controlSequence(let name) = tok, TeXSymbols.untrustedCommands.contains(name) {
        throw TeXError.untrustedCommand("\\" + name)
      }
      out += tok.displayText
    }
    throw TeXError.unclosedGroup
  }

  private mutating func parseRawBracedText(for command: String) throws -> String {
    skipWhitespace()
    guard peek() == .openBrace else {
      throw TeXError.missingArgument(command)
    }
    advance()
    return try withDepth { parser in
      var out = ""
      var braceLevel = 1
      while let tok = parser.advance() {
        switch tok {
        case .openBrace:
          braceLevel += 1
          if parser.depth + braceLevel - 1 > Self.maxDepth {
            throw TeXError.nestingTooDeep
          }
          out.append("{")
        case .closeBrace:
          braceLevel -= 1
          if braceLevel == 0 {
            return out
          }
          out.append("}")
        case .controlSequence(let name):
          if TeXSymbols.untrustedCommands.contains(name) {
            throw TeXError.untrustedCommand("\\" + name)
          }
          out += "\\" + name
        default:
          out += tok.displayText
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private mutating func parsePlainBracedText(for command: String) throws -> String {
    skipWhitespace()
    guard peek() == .openBrace else {
      throw TeXError.missingArgument(command)
    }
    advance()
    return try withDepth { parser in
      var out = ""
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
            return out
          }
        case .whitespace:
          out.append(" ")
        case .tilde:
          out.append("\u{00A0}")
        case .controlSequence(let name):
          if TeXSymbols.untrustedCommands.contains(name) {
            throw TeXError.untrustedCommand("\\" + name)
          }
          if let escaped = parser.textEscapedCommand(name) {
            out += escaped
          } else if let sym = TeXSymbols.symbols[name] {
            out += sym.text
          } else {
            throw TeXError.unexpectedToken("\\" + name)
          }
        default:
          out += tok.displayText
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private mutating func parseDimensionArgument(for command: String) throws -> String {
    skipWhitespace()
    if peek() == .openBrace {
      return try parseRawBracedText(for: command)
    }
    guard peek() != nil else {
      throw TeXError.missingArgument(command)
    }
    var out = ""
    // Optional leading sign.
    if peek() == .symbol("+") || peek() == .symbol("-") {
      out += advance()!.displayText
    }
    // Numeric portion: digits and at most one decimal point.
    var sawDot = false
    while let tok = peek() {
      if case .digit = tok {
        out += advance()!.displayText
      } else if tok == .symbol(".") && !sawDot {
        sawDot = true
        out += advance()!.displayText
      } else {
        break
      }
    }
    // Reject scientific notation directly attached to a number (e.g. `1e309em`).
    if case .letter(let s) = peek(), (s == "e" || s == "E") {
      let afterE = peek(1)
      let isExponent: Bool
      if case .digit = afterE {
        isExponent = true
      } else if afterE == .symbol("+") || afterE == .symbol("-") {
        isExponent = true
      } else {
        isExponent = false
      }
      if isExponent {
        while let tok = peek(), isDigitOrLetter(tok) || tok == .symbol("+") || tok == .symbol("-") || tok == .symbol(".") {
          out += advance()!.displayText
        }
        return out
      }
    }
    // Optional spaces between number and 2-letter TeX unit.
    skipWhitespace()
    var unitLetters = 0
    while case .letter = peek(), unitLetters < 2 {
      out += advance()!.displayText
      unitLetters += 1
    }
    return out
  }

  private func isDigitOrLetter(_ tok: TeXToken) -> Bool {
    switch tok {
    case .digit, .letter: return true
    default: return false
    }
  }

  private mutating func parseTextArgument(style: TeXTextStyle, command: String) throws -> TeXNode {
    skipWhitespace()
    guard let tok = peek() else {
      throw TeXError.missingArgument(command)
    }
    switch tok {
    case .openBrace:
      break
    case .closeBrace, .alignmentTab, .superscript, .subscript_, .apostrophe, .whitespace:
      throw TeXError.missingArgument(command)
    case .symbol("$"):
      throw TeXError.unexpectedToken("$")
    case .tilde:
      advance()
      return .text("\u{00A0}", style: style)
    case .digit, .letter, .symbol:
      advance()
      return .text(tok.displayText, style: style)
    case .controlSequence(let name):
      advance()
      if TeXSymbols.untrustedCommands.contains(name) {
        throw TeXError.untrustedCommand("\\" + name)
      }
      if let nestedStyle = textStyleCommand(name) {
        return try withDepth { try $0.parseTextArgument(style: nestedStyle, command: "\\" + name) }
      }
      if let escaped = textEscapedCommand(name) {
        return .text(escaped, style: style)
      }
      if let sym = TeXSymbols.symbols[name] {
        return .text(sym.text, style: style)
      }
      throw TeXError.unexpectedToken("\\" + name)
    }
    advance()
    return try withDepth { parser in
      var parts: [TeXNode] = []
      var buffer = ""

      func flushBuffer() {
        if !buffer.isEmpty {
          parts.append(.text(buffer, style: style))
          buffer = ""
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
          buffer.append(" ")

        case .tilde:
          buffer.append("\u{00A0}")

        case .symbol("$"):
          flushBuffer()
          let inlineMath = try parser.withDepth {
            try $0.parseSequence(stop: StopCondition(dollar: true), allowTags: false)
          }
          guard parser.advance() == .symbol("$") else {
            throw TeXError.unclosedGroup
          }
          if !inlineMath.nodes.isEmpty {
            parts.append(TeXNode.makeRow(inlineMath.nodes))
          }

        case .controlSequence(let name):
          if TeXSymbols.untrustedCommands.contains(name) {
            throw TeXError.untrustedCommand("\\" + name)
          }
          if let nestedStyle = parser.textStyleCommand(name) {
            flushBuffer()
            parts.append(try parser.parseTextArgument(style: nestedStyle, command: "\\" + name))
          } else if let escaped = parser.textEscapedCommand(name) {
            buffer += escaped
          } else if let sym = TeXSymbols.symbols[name] {
            buffer += sym.text
          } else {
            throw TeXError.unexpectedToken("\\" + name)
          }

        default:
          buffer += next.displayText
        }
      }
      throw TeXError.unclosedGroup
    }
  }

  private func textStyleCommand(_ name: String) -> TeXTextStyle? {
    switch name {
    case "text", "mbox": return .normal
    case "textrm": return .roman
    case "textbf": return .bold
    case "textit": return .italic
    case "texttt": return .monospace
    case "textsf": return .sansSerif
    default: return nil
    }
  }

  private func textEscapedCommand(_ name: String) -> String? {
    switch name {
    case "{": return "{"
    case "}": return "}"
    case "%": return "%"
    case "$": return "$"
    case "&": return "&"
    case "#": return "#"
    case "_": return "_"
    case " ": return " "
    case ",": return "\u{2009}"
    case ";", ":", "enspace": return "\u{2002}"
    case "quad": return "\u{2003}"
    case "qquad": return "\u{2003}\u{2003}"
    case "textbackslash": return "\\"
    case "*": return "*"
    default: return nil
    }
  }

  // MARK: - Substack & Environments

  private mutating func parseSubstack() throws -> TeXNode {
    skipWhitespace()
    guard advance() == .openBrace else {
      throw TeXError.missingArgument("\\substack")
    }
    return try withDepth { parser in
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
        if tok == .closeBrace {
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
        if tok == .controlSequence("\\") || tok == .controlSequence("cr") {
          let isDoubleBackslash = (tok == .controlSequence("\\"))
          parser.advance()
          var spacingAfterEm: Double? = nil
          if isDoubleBackslash {
            parser.skipWhitespace()
            if parser.peek() == .symbol("*") { parser.advance() }
            if let rawLen = try parser.parseOptionalBracketText() {
              spacingAfterEm = try TeXSymbols.parseDimension(rawLen, allowNegative: true, maxAbsEm: 20.0)
            }
          }
          rows.append(
            TeXTableRow(cells: [rowNode], spacingAfterEm: spacingAfterEm, tag: .none, hlineAfter: .none)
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

  private mutating func parseEnvironment(_ envName: String) throws -> TeXNode {
    return try withDepth { parser in
      switch envName {
      case "matrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: nil, close: nil, small: false), rows: rows.rows)

      case "pmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "(", close: ")", small: false), rows: rows.rows)

      case "bmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "[", close: "]", small: false), rows: rows.rows)

      case "Bmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "{", close: "}", small: false), rows: rows.rows)

      case "vmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "|", close: "|", small: false), rows: rows.rows)

      case "Vmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: "‖", close: "‖", small: false), rows: rows.rows)

      case "smallmatrix":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .matrix(open: nil, close: nil, small: true), rows: rows.rows)

      case "cases":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: false, right: false), rows: rows.rows)

      case "dcases":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: true, right: false), rows: rows.rows)

      case "rcases":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: 2,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .cases(display: false, right: true), rows: rows.rows)

      case "aligned", "split":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .aligned(numbered: false), rows: rows.rows)

      case "align":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: true)
        return .table(kind: .aligned(numbered: true), rows: rows.rows)

      case "align*":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: true, maxDeclaredColumns: nil,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .aligned(numbered: false), rows: rows.rows)

      case "gathered":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .gathered(numbered: false), rows: rows.rows)

      case "gather":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: true)
        return .table(kind: .gathered(numbered: true), rows: rows.rows)

      case "gather*":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: nil, allowRowBreaks: true, allowHline: false,
          allowTags: true, numberedByDefault: false)
        return .table(kind: .gathered(numbered: false), rows: rows.rows)

      case "equation":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: false, allowHline: false,
          allowTags: true, numberedByDefault: true)
        guard rows.rows.count == 1, rows.rows[0].cells.count == 1 else {
          throw TeXError.unexpectedToken("\\begin{\(envName)}")
        }
        return .table(kind: .equation(numbered: true), rows: rows.rows)

      case "equation*":
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: false, allowHline: false,
          allowTags: true, numberedByDefault: false)
        guard rows.rows.count == 1, rows.rows[0].cells.count == 1 else {
          throw TeXError.unexpectedToken("\\begin{\(envName)}")
        }
        return .table(kind: .equation(numbered: false), rows: rows.rows)

      case "array":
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

      case "subarray":
        let specRaw = TeXSymbols.trimASCIIWhitespace(try parser.parseRawBracedText(for: "\\begin{subarray}"))
        let alignment: TeXColumnAlign
        switch specRaw {
        case "l": alignment = .left
        case "c": alignment = .center
        case "r": alignment = .right
        default: throw TeXError.unexpectedToken(specRaw)
        }
        let rows = try parser.parseTableRows(
          environment: envName, allowColumns: false, maxDeclaredColumns: 1,
          fixedColumnCount: 1, allowRowBreaks: true, allowHline: false,
          allowTags: false, numberedByDefault: false)
        return .table(kind: .subarray(alignment: alignment), rows: rows.rows)

      default:
        throw TeXError.unknownEnvironment(envName)
      }
    }
  }

  private struct ParsedArraySpec {
    var alignments: [TeXColumnAlign]
    var columnLines: [TeXLineStyle]
    var leftBorder: TeXLineStyle
    var rightBorder: TeXLineStyle
  }

  private func parseArrayColumnSpec(_ raw: String) throws -> ParsedArraySpec {
    var alignments: [TeXColumnAlign] = []
    var columnLines: [TeXLineStyle] = []
    var leftBorder: TeXLineStyle = .none
    var rightBorder: TeXLineStyle = .none
    var pendingLine: TeXLineStyle = .none

    for scalar in raw.unicodeScalars {
      switch scalar {
      case " ", "\t", "\n", "\r":
        continue
      case "|":
        pendingLine = .solid
      case ":":
        if pendingLine == .none {
          pendingLine = .dashed
        }
      case "l":
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.left)
      case "c":
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.center)
      case "r":
        if alignments.isEmpty {
          leftBorder = pendingLine
        } else {
          columnLines.append(pendingLine)
        }
        pendingLine = .none
        alignments.append(.right)
      default:
        throw TeXError.unexpectedToken(String(scalar))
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
  ) throws -> ParsedTableRows {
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
        return tag != .suppressed
      }
      if case .explicit = tag {
        return true
      }
      return false
    }

    func validateRectangularDimensions() throws {
      let dataCols = max(fixedColumnCount ?? 1, maxActualColumns)
      let effectiveColumns = dataCols + (hasTagColumn ? 1 : 0)
      if rows.count > Self.maxTableCells / effectiveColumns {
        throw TeXError.tokenLimitExceeded
      }
    }

    func appendRow(spacingAfterEm: Double?, hlineAfter: TeXLineStyle) throws {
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
        if peek() == .controlSequence("hline") {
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
      if cellSeq.tag != .none {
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

      case .controlSequence("\\"), .controlSequence("cr"):
        guard allowRowBreaks else {
          throw TeXError.unexpectedToken(tok.displayText)
        }
        let isDoubleBackslash = (tok == .controlSequence("\\"))
        advance()
        var spacingAfterEm: Double? = nil
        if isDoubleBackslash {
          skipWhitespace()
          if peek() == .symbol("*") { advance() }
          if let rawLen = try parseOptionalBracketText() {
            spacingAfterEm = try TeXSymbols.parseDimension(rawLen, allowNegative: true, maxAbsEm: 20.0)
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
            if peek() == .controlSequence("hline") {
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
        if peek() == .controlSequence("end") {
          advance()
          let foundEnv = TeXSymbols.trimASCIIWhitespace(try parseRawBracedText(for: "\\end"))
          guard foundEnv == environment else {
            throw TeXError.mismatchedEnvironment(expected: environment, found: foundEnv)
          }
          if let lastIdx = rows.indices.last, rows[lastIdx].hlineAfter != .none {
            bottomBorder = rows[lastIdx].hlineAfter
            rows[lastIdx].hlineAfter = .none
          }
          return ParsedTableRows(rows: rows, topBorder: topBorder, bottomBorder: bottomBorder)
        }

      case .controlSequence("hline"):
        // Valid `\hline` directives only appear at the beginning of a rule-supporting
        // environment or immediately after a row break (`\\` / `\cr`), both consumed above.
        throw TeXError.unexpectedToken("\\hline")

      case .controlSequence("end"):
        advance()
        let foundEnv = TeXSymbols.trimASCIIWhitespace(try parseRawBracedText(for: "\\end"))
        guard foundEnv == environment else {
          throw TeXError.mismatchedEnvironment(expected: environment, found: foundEnv)
        }
        let hasTrailingContent = !currentCells.isEmpty || cellSeq.consumedExpression || currentTag != .none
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
