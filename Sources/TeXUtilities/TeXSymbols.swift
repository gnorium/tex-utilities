internal enum TeXMathFont: Equatable, Sendable {
  case roman
  case bold
  case italic
  case sansSerif
  case monospace
  case doubleStruck
  case calligraphic
  case script
  case fraktur
  case boldItalic
}

internal enum TeXTextStyle: Equatable, Sendable {
  case normal
  case roman
  case bold
  case italic
  case monospace
  case sansSerif
}

internal enum TeXSymbolKind: Sendable {
  case identifier(upright: Bool)
  case operator_
  case fence(form: TeXOperatorForm?)
  case bigOperator(movableLimits: Bool)
}

internal struct TeXSymbolInfo: Sendable {
  let text: String
  let kind: TeXSymbolKind
}

internal struct TeXNamedFunctionInfo: Sendable {
  let text: String
  let movableLimits: Bool
}

internal struct TeXAccentInfo: Sendable {
  let symbol: String
  let stretchy: Bool
  let under: Bool
}

internal struct TeXSizeInfo: Sendable {
  let em: String
  let form: TeXOperatorForm?
  let fence: Bool
}

internal enum TeXSymbols {
  // MARK: - Lookup API (UTF-8 Byte Binary Search)

  static func isUntrustedCommand(_ name: String) -> Bool {
    utf8BinarySearchContains(untrustedCommandsSorted, name)
  }

  static func symbol(named name: String) -> TeXSymbolInfo? {
    utf8BinarySearchLookup(symbolsSorted, name)
  }

  static func isBinaryOperatorGlyph(_ text: String) -> Bool {
    utf8BinarySearchContains(binaryOperatorGlyphsSorted, text)
  }

  static func isRelationalOperatorGlyph(_ text: String) -> Bool {
    utf8BinarySearchContains(relationalOperatorGlyphsSorted, text)
  }

  static func isPunctuationOperatorGlyph(_ text: String) -> Bool {
    utf8BinarySearchContains(punctuationOperatorGlyphsSorted, text)
  }

  static func namedFunction(named name: String) -> TeXNamedFunctionInfo? {
    utf8BinarySearchLookup(namedFunctionsSorted, name)
  }

  static func accent(named name: String) -> TeXAccentInfo? {
    utf8BinarySearchLookup(accentsSorted, name)
  }

  static func spacingCommand(named name: String) -> String? {
    utf8BinarySearchLookup(spacingCommandsSorted, name)
  }

  static func sizeCommand(named name: String) -> TeXSizeInfo? {
    utf8BinarySearchLookup(sizeCommandsSorted, name)
  }

  static func controlDelimiter(named name: String) -> String? {
    utf8BinarySearchLookup(controlDelimitersSorted, name)
  }

  static func notNegation(for text: String) -> String? {
    utf8BinarySearchLookup(notNegationsSorted, text)
  }

  static func isNamedColor(_ lowered: String) -> Bool {
    utf8BinarySearchContains(namedColorsSorted, lowered)
  }

  /// Direct Unicode big operators mapped to the same metadata as their TeX commands.
  static func directUnicodeBigOperator(for scalarValue: UInt32) -> TeXSymbolInfo? {
    switch scalarValue {
    case 0x2211: return TeXSymbolInfo(text: "∑", kind: .bigOperator(movableLimits: true))
    case 0x220F: return TeXSymbolInfo(text: "∏", kind: .bigOperator(movableLimits: true))
    case 0x2210: return TeXSymbolInfo(text: "∐", kind: .bigOperator(movableLimits: true))
    case 0x22C3: return TeXSymbolInfo(text: "⋃", kind: .bigOperator(movableLimits: true))
    case 0x22C2: return TeXSymbolInfo(text: "⋂", kind: .bigOperator(movableLimits: true))
    case 0x2A06: return TeXSymbolInfo(text: "⨆", kind: .bigOperator(movableLimits: true))
    case 0x22C1: return TeXSymbolInfo(text: "⋁", kind: .bigOperator(movableLimits: true))
    case 0x22C0: return TeXSymbolInfo(text: "⋀", kind: .bigOperator(movableLimits: true))
    case 0x2A01: return TeXSymbolInfo(text: "⨁", kind: .bigOperator(movableLimits: true))
    case 0x2A02: return TeXSymbolInfo(text: "⨂", kind: .bigOperator(movableLimits: true))
    case 0x2A00: return TeXSymbolInfo(text: "⨀", kind: .bigOperator(movableLimits: true))
    case 0x2A04: return TeXSymbolInfo(text: "⨄", kind: .bigOperator(movableLimits: true))
    case 0x222B: return TeXSymbolInfo(text: "∫", kind: .bigOperator(movableLimits: false))
    case 0x222C: return TeXSymbolInfo(text: "∬", kind: .bigOperator(movableLimits: false))
    case 0x222D: return TeXSymbolInfo(text: "∭", kind: .bigOperator(movableLimits: false))
    case 0x2A0C: return TeXSymbolInfo(text: "⨌", kind: .bigOperator(movableLimits: false))
    case 0x222E: return TeXSymbolInfo(text: "∮", kind: .bigOperator(movableLimits: false))
    case 0x222F: return TeXSymbolInfo(text: "∯", kind: .bigOperator(movableLimits: false))
    case 0x2230: return TeXSymbolInfo(text: "∰", kind: .bigOperator(movableLimits: false))
    default: return nil
    }
  }

  /// Valid single-character delimiter symbols.
  static func charDelimiter(for scalarValue: UInt32) -> String? {
    switch scalarValue {
    case 0x28: return "("
    case 0x29: return ")"
    case 0x5B: return "["
    case 0x5D: return "]"
    case 0x7C: return "|"
    case 0x2F: return "/"
    case 0x3C: return "⟨"
    case 0x3E: return "⟩"
    default: return nil
    }
  }

  // MARK: - Sorted Lookup Tables (Strict UTF-8 Byte Order)

  /// Commands explicitly rejected for security and isolation (no links, raw HTML,
  /// images, macro definitions, file I/O, or TeX primitive escapes).
  private static let untrustedCommandsSorted: [String] = [
    "catcode", "closein", "closeout", "csname", "def", "directlua",
    "edef", "endcsname", "expandafter", "futurelet", "gdef", "global",
    "href", "htmlClass", "htmlData", "htmlId", "htmlStyle", "immediate",
    "include", "includegraphics", "input", "let", "long", "newcommand",
    "noexpand", "openin", "openout", "outer", "pdfliteral", "providecommand",
    "read", "renewcommand", "special", "url", "write", "xdef",
  ]

  private static let symbolsSorted: [(String, TeXSymbolInfo)] = [
    ("#", TeXSymbolInfo(text: "#", kind: .operator_)),
    ("$", TeXSymbolInfo(text: "$", kind: .operator_)),
    ("%", TeXSymbolInfo(text: "%", kind: .operator_)),
    ("&", TeXSymbolInfo(text: "&", kind: .operator_)),
    ("Alpha", TeXSymbolInfo(text: "Α", kind: .identifier(upright: true))),
    ("Bbbk", TeXSymbolInfo(text: "𝕜", kind: .identifier(upright: true))),
    ("Beta", TeXSymbolInfo(text: "Β", kind: .identifier(upright: true))),
    ("Box", TeXSymbolInfo(text: "□", kind: .operator_)),
    ("Chi", TeXSymbolInfo(text: "Χ", kind: .identifier(upright: true))),
    ("Delta", TeXSymbolInfo(text: "Δ", kind: .identifier(upright: true))),
    ("Diamond", TeXSymbolInfo(text: "◇", kind: .operator_)),
    ("Downarrow", TeXSymbolInfo(text: "⇓", kind: .operator_)),
    ("Epsilon", TeXSymbolInfo(text: "Ε", kind: .identifier(upright: true))),
    ("Eta", TeXSymbolInfo(text: "Η", kind: .identifier(upright: true))),
    ("Finv", TeXSymbolInfo(text: "Ⅎ", kind: .identifier(upright: true))),
    ("Game", TeXSymbolInfo(text: "⅁", kind: .identifier(upright: true))),
    ("Gamma", TeXSymbolInfo(text: "Γ", kind: .identifier(upright: true))),
    ("Im", TeXSymbolInfo(text: "ℑ", kind: .identifier(upright: true))),
    ("Iota", TeXSymbolInfo(text: "Ι", kind: .identifier(upright: true))),
    ("Kappa", TeXSymbolInfo(text: "Κ", kind: .identifier(upright: true))),
    ("Lambda", TeXSymbolInfo(text: "Λ", kind: .identifier(upright: true))),
    ("Leftarrow", TeXSymbolInfo(text: "⇐", kind: .operator_)),
    ("Leftrightarrow", TeXSymbolInfo(text: "⇔", kind: .operator_)),
    ("Longleftarrow", TeXSymbolInfo(text: "⟸", kind: .operator_)),
    ("Longleftrightarrow", TeXSymbolInfo(text: "⟺", kind: .operator_)),
    ("Longrightarrow", TeXSymbolInfo(text: "⟹", kind: .operator_)),
    ("Mu", TeXSymbolInfo(text: "Μ", kind: .identifier(upright: true))),
    ("Nu", TeXSymbolInfo(text: "Ν", kind: .identifier(upright: true))),
    ("Omega", TeXSymbolInfo(text: "Ω", kind: .identifier(upright: true))),
    ("Omicron", TeXSymbolInfo(text: "Ο", kind: .identifier(upright: true))),
    ("P", TeXSymbolInfo(text: "¶", kind: .operator_)),
    ("Phi", TeXSymbolInfo(text: "Φ", kind: .identifier(upright: true))),
    ("Pi", TeXSymbolInfo(text: "Π", kind: .identifier(upright: true))),
    ("Psi", TeXSymbolInfo(text: "Ψ", kind: .identifier(upright: true))),
    ("Re", TeXSymbolInfo(text: "ℜ", kind: .identifier(upright: true))),
    ("Rho", TeXSymbolInfo(text: "Ρ", kind: .identifier(upright: true))),
    ("Rightarrow", TeXSymbolInfo(text: "⇒", kind: .operator_)),
    ("S", TeXSymbolInfo(text: "§", kind: .operator_)),
    ("Sigma", TeXSymbolInfo(text: "Σ", kind: .identifier(upright: true))),
    ("Tau", TeXSymbolInfo(text: "Τ", kind: .identifier(upright: true))),
    ("Theta", TeXSymbolInfo(text: "Θ", kind: .identifier(upright: true))),
    ("Uparrow", TeXSymbolInfo(text: "⇑", kind: .operator_)),
    ("Updownarrow", TeXSymbolInfo(text: "⇕", kind: .operator_)),
    ("Upsilon", TeXSymbolInfo(text: "Υ", kind: .identifier(upright: true))),
    ("Vdash", TeXSymbolInfo(text: "⊩", kind: .operator_)),
    ("Vert", TeXSymbolInfo(text: "‖", kind: .fence(form: nil))),
    ("Xi", TeXSymbolInfo(text: "Ξ", kind: .identifier(upright: true))),
    ("Zeta", TeXSymbolInfo(text: "Ζ", kind: .identifier(upright: true))),
    ("_", TeXSymbolInfo(text: "_", kind: .operator_)),
    ("aleph", TeXSymbolInfo(text: "ℵ", kind: .identifier(upright: true))),
    ("alpha", TeXSymbolInfo(text: "α", kind: .identifier(upright: false))),
    ("amalg", TeXSymbolInfo(text: "⨿", kind: .operator_)),
    ("angle", TeXSymbolInfo(text: "∠", kind: .operator_)),
    ("approx", TeXSymbolInfo(text: "≈", kind: .operator_)),
    ("ast", TeXSymbolInfo(text: "∗", kind: .operator_)),
    ("asymp", TeXSymbolInfo(text: "≍", kind: .operator_)),
    ("backprime", TeXSymbolInfo(text: "‵", kind: .operator_)),
    ("backslash", TeXSymbolInfo(text: "\\", kind: .operator_)),
    ("barwedge", TeXSymbolInfo(text: "⊼", kind: .operator_)),
    ("because", TeXSymbolInfo(text: "∵", kind: .operator_)),
    ("beta", TeXSymbolInfo(text: "β", kind: .identifier(upright: false))),
    ("beth", TeXSymbolInfo(text: "ℶ", kind: .identifier(upright: true))),
    ("between", TeXSymbolInfo(text: "≬", kind: .operator_)),
    ("bigcap", TeXSymbolInfo(text: "⋂", kind: .bigOperator(movableLimits: true))),
    ("bigcirc", TeXSymbolInfo(text: "◯", kind: .operator_)),
    ("bigcup", TeXSymbolInfo(text: "⋃", kind: .bigOperator(movableLimits: true))),
    ("bigodot", TeXSymbolInfo(text: "⨀", kind: .bigOperator(movableLimits: true))),
    ("bigoplus", TeXSymbolInfo(text: "⨁", kind: .bigOperator(movableLimits: true))),
    ("bigotimes", TeXSymbolInfo(text: "⨂", kind: .bigOperator(movableLimits: true))),
    ("bigsqcup", TeXSymbolInfo(text: "⨆", kind: .bigOperator(movableLimits: true))),
    ("bigtriangledown", TeXSymbolInfo(text: "▽", kind: .operator_)),
    ("bigtriangleup", TeXSymbolInfo(text: "△", kind: .operator_)),
    ("biguplus", TeXSymbolInfo(text: "⨄", kind: .bigOperator(movableLimits: true))),
    ("bigvee", TeXSymbolInfo(text: "⋁", kind: .bigOperator(movableLimits: true))),
    ("bigwedge", TeXSymbolInfo(text: "⋀", kind: .bigOperator(movableLimits: true))),
    ("blacklozenge", TeXSymbolInfo(text: "◆", kind: .operator_)),
    ("blacksquare", TeXSymbolInfo(text: "■", kind: .operator_)),
    ("bot", TeXSymbolInfo(text: "⊥", kind: .operator_)),
    ("bowtie", TeXSymbolInfo(text: "⋈", kind: .operator_)),
    ("boxdot", TeXSymbolInfo(text: "⊡", kind: .operator_)),
    ("boxminus", TeXSymbolInfo(text: "⊟", kind: .operator_)),
    ("boxplus", TeXSymbolInfo(text: "⊞", kind: .operator_)),
    ("boxtimes", TeXSymbolInfo(text: "⊠", kind: .operator_)),
    ("bullet", TeXSymbolInfo(text: "∙", kind: .operator_)),
    ("cap", TeXSymbolInfo(text: "∩", kind: .operator_)),
    ("cdot", TeXSymbolInfo(text: "⋅", kind: .operator_)),
    ("cdotp", TeXSymbolInfo(text: "⋅", kind: .operator_)),
    ("cdots", TeXSymbolInfo(text: "⋯", kind: .operator_)),
    ("centerdot", TeXSymbolInfo(text: "⋅", kind: .operator_)),
    ("checkmark", TeXSymbolInfo(text: "✓", kind: .operator_)),
    ("chi", TeXSymbolInfo(text: "χ", kind: .identifier(upright: false))),
    ("circ", TeXSymbolInfo(text: "∘", kind: .operator_)),
    ("circlearrowleft", TeXSymbolInfo(text: "↺", kind: .operator_)),
    ("circlearrowright", TeXSymbolInfo(text: "↻", kind: .operator_)),
    ("clubsuit", TeXSymbolInfo(text: "♣", kind: .operator_)),
    ("colon", TeXSymbolInfo(text: ":", kind: .operator_)),
    ("coloneqq", TeXSymbolInfo(text: "≔", kind: .operator_)),
    ("complement", TeXSymbolInfo(text: "∁", kind: .operator_)),
    ("cong", TeXSymbolInfo(text: "≅", kind: .operator_)),
    ("coprod", TeXSymbolInfo(text: "∐", kind: .bigOperator(movableLimits: true))),
    ("copyright", TeXSymbolInfo(text: "©", kind: .operator_)),
    ("cup", TeXSymbolInfo(text: "∪", kind: .operator_)),
    ("dagger", TeXSymbolInfo(text: "†", kind: .operator_)),
    ("daleth", TeXSymbolInfo(text: "ℸ", kind: .identifier(upright: true))),
    ("dashv", TeXSymbolInfo(text: "⊣", kind: .operator_)),
    ("ddagger", TeXSymbolInfo(text: "‡", kind: .operator_)),
    ("ddots", TeXSymbolInfo(text: "⋱", kind: .operator_)),
    ("degree", TeXSymbolInfo(text: "°", kind: .operator_)),
    ("delta", TeXSymbolInfo(text: "δ", kind: .identifier(upright: false))),
    ("diamond", TeXSymbolInfo(text: "⋄", kind: .operator_)),
    ("diamondsuit", TeXSymbolInfo(text: "♢", kind: .operator_)),
    ("div", TeXSymbolInfo(text: "÷", kind: .operator_)),
    ("doteq", TeXSymbolInfo(text: "≐", kind: .operator_)),
    ("dots", TeXSymbolInfo(text: "…", kind: .operator_)),
    ("downarrow", TeXSymbolInfo(text: "↓", kind: .operator_)),
    ("ell", TeXSymbolInfo(text: "ℓ", kind: .identifier(upright: false))),
    ("emptyset", TeXSymbolInfo(text: "∅", kind: .identifier(upright: true))),
    ("epsilon", TeXSymbolInfo(text: "ϵ", kind: .identifier(upright: false))),
    ("eqqcolon", TeXSymbolInfo(text: "≕", kind: .operator_)),
    ("equiv", TeXSymbolInfo(text: "≡", kind: .operator_)),
    ("eta", TeXSymbolInfo(text: "η", kind: .identifier(upright: false))),
    ("eth", TeXSymbolInfo(text: "ð", kind: .identifier(upright: false))),
    ("exists", TeXSymbolInfo(text: "∃", kind: .operator_)),
    ("flat", TeXSymbolInfo(text: "♭", kind: .operator_)),
    ("forall", TeXSymbolInfo(text: "∀", kind: .operator_)),
    ("frown", TeXSymbolInfo(text: "⌢", kind: .operator_)),
    ("gamma", TeXSymbolInfo(text: "γ", kind: .identifier(upright: false))),
    ("ge", TeXSymbolInfo(text: "≥", kind: .operator_)),
    ("geq", TeXSymbolInfo(text: "≥", kind: .operator_)),
    ("geqslant", TeXSymbolInfo(text: "⩾", kind: .operator_)),
    ("gets", TeXSymbolInfo(text: "←", kind: .operator_)),
    ("gg", TeXSymbolInfo(text: "≫", kind: .operator_)),
    ("ggg", TeXSymbolInfo(text: "⋙", kind: .operator_)),
    ("gimel", TeXSymbolInfo(text: "ℷ", kind: .identifier(upright: true))),
    ("hbar", TeXSymbolInfo(text: "ℏ", kind: .identifier(upright: false))),
    ("heartsuit", TeXSymbolInfo(text: "♡", kind: .operator_)),
    ("hookleftarrow", TeXSymbolInfo(text: "↩", kind: .operator_)),
    ("hookrightarrow", TeXSymbolInfo(text: "↪", kind: .operator_)),
    ("hslash", TeXSymbolInfo(text: "ℏ", kind: .identifier(upright: false))),
    ("iff", TeXSymbolInfo(text: "⟺", kind: .operator_)),
    ("iiiint", TeXSymbolInfo(text: "⨌", kind: .bigOperator(movableLimits: false))),
    ("iiint", TeXSymbolInfo(text: "∭", kind: .bigOperator(movableLimits: false))),
    ("iint", TeXSymbolInfo(text: "∬", kind: .bigOperator(movableLimits: false))),
    ("imath", TeXSymbolInfo(text: "ı", kind: .identifier(upright: false))),
    ("impliedby", TeXSymbolInfo(text: "⟸", kind: .operator_)),
    ("implies", TeXSymbolInfo(text: "⟹", kind: .operator_)),
    ("in", TeXSymbolInfo(text: "∈", kind: .operator_)),
    ("infty", TeXSymbolInfo(text: "∞", kind: .identifier(upright: true))),
    ("int", TeXSymbolInfo(text: "∫", kind: .bigOperator(movableLimits: false))),
    ("intercal", TeXSymbolInfo(text: "⊺", kind: .operator_)),
    ("intop", TeXSymbolInfo(text: "∫", kind: .bigOperator(movableLimits: true))),
    ("iota", TeXSymbolInfo(text: "ι", kind: .identifier(upright: false))),
    ("jmath", TeXSymbolInfo(text: "ȷ", kind: .identifier(upright: false))),
    ("kappa", TeXSymbolInfo(text: "κ", kind: .identifier(upright: false))),
    ("lVert", TeXSymbolInfo(text: "‖", kind: .fence(form: .prefix))),
    ("lambda", TeXSymbolInfo(text: "λ", kind: .identifier(upright: false))),
    ("land", TeXSymbolInfo(text: "∧", kind: .operator_)),
    ("langle", TeXSymbolInfo(text: "⟨", kind: .fence(form: .prefix))),
    ("lbrace", TeXSymbolInfo(text: "{", kind: .fence(form: .prefix))),
    ("lbrack", TeXSymbolInfo(text: "[", kind: .fence(form: .prefix))),
    ("lceil", TeXSymbolInfo(text: "⌈", kind: .fence(form: .prefix))),
    ("ldots", TeXSymbolInfo(text: "…", kind: .operator_)),
    ("le", TeXSymbolInfo(text: "≤", kind: .operator_)),
    ("leadsto", TeXSymbolInfo(text: "⇝", kind: .operator_)),
    ("leftarrow", TeXSymbolInfo(text: "←", kind: .operator_)),
    ("leftarrowtail", TeXSymbolInfo(text: "↢", kind: .operator_)),
    ("leftharpoondown", TeXSymbolInfo(text: "↽", kind: .operator_)),
    ("leftharpoonup", TeXSymbolInfo(text: "↼", kind: .operator_)),
    ("leftrightarrow", TeXSymbolInfo(text: "↔", kind: .operator_)),
    ("leftrightharpoons", TeXSymbolInfo(text: "⇋", kind: .operator_)),
    ("leq", TeXSymbolInfo(text: "≤", kind: .operator_)),
    ("leqslant", TeXSymbolInfo(text: "⩽", kind: .operator_)),
    ("lfloor", TeXSymbolInfo(text: "⌊", kind: .fence(form: .prefix))),
    ("ll", TeXSymbolInfo(text: "≪", kind: .operator_)),
    ("llcorner", TeXSymbolInfo(text: "└", kind: .fence(form: .prefix))),
    ("lll", TeXSymbolInfo(text: "⋘", kind: .operator_)),
    ("lnot", TeXSymbolInfo(text: "¬", kind: .operator_)),
    ("longleftarrow", TeXSymbolInfo(text: "⟵", kind: .operator_)),
    ("longleftrightarrow", TeXSymbolInfo(text: "⟷", kind: .operator_)),
    ("longmapsto", TeXSymbolInfo(text: "⟼", kind: .operator_)),
    ("longrightarrow", TeXSymbolInfo(text: "⟶", kind: .operator_)),
    ("lor", TeXSymbolInfo(text: "∨", kind: .operator_)),
    ("lozenge", TeXSymbolInfo(text: "◊", kind: .operator_)),
    ("lrcorner", TeXSymbolInfo(text: "┘", kind: .fence(form: .postfix))),
    ("ltimes", TeXSymbolInfo(text: "⋉", kind: .operator_)),
    ("lvert", TeXSymbolInfo(text: "|", kind: .fence(form: .prefix))),
    ("mapsto", TeXSymbolInfo(text: "↦", kind: .operator_)),
    ("measuredangle", TeXSymbolInfo(text: "∡", kind: .operator_)),
    ("mho", TeXSymbolInfo(text: "℧", kind: .identifier(upright: true))),
    ("mid", TeXSymbolInfo(text: "∣", kind: .operator_)),
    ("models", TeXSymbolInfo(text: "⊨", kind: .operator_)),
    ("mp", TeXSymbolInfo(text: "∓", kind: .operator_)),
    ("mu", TeXSymbolInfo(text: "μ", kind: .identifier(upright: false))),
    ("nLeftarrow", TeXSymbolInfo(text: "⇍", kind: .operator_)),
    ("nLeftrightarrow", TeXSymbolInfo(text: "⇎", kind: .operator_)),
    ("nRightarrow", TeXSymbolInfo(text: "⇏", kind: .operator_)),
    ("nabla", TeXSymbolInfo(text: "∇", kind: .identifier(upright: true))),
    ("natural", TeXSymbolInfo(text: "♮", kind: .operator_)),
    ("ncong", TeXSymbolInfo(text: "≇", kind: .operator_)),
    ("ne", TeXSymbolInfo(text: "≠", kind: .operator_)),
    ("nearrow", TeXSymbolInfo(text: "↗", kind: .operator_)),
    ("neg", TeXSymbolInfo(text: "¬", kind: .operator_)),
    ("neq", TeXSymbolInfo(text: "≠", kind: .operator_)),
    ("nequiv", TeXSymbolInfo(text: "≢", kind: .operator_)),
    ("nexists", TeXSymbolInfo(text: "∄", kind: .operator_)),
    ("ngeq", TeXSymbolInfo(text: "≱", kind: .operator_)),
    ("ngtr", TeXSymbolInfo(text: "≯", kind: .operator_)),
    ("ni", TeXSymbolInfo(text: "∋", kind: .operator_)),
    ("nleftarrow", TeXSymbolInfo(text: "↚", kind: .operator_)),
    ("nleq", TeXSymbolInfo(text: "≰", kind: .operator_)),
    ("nless", TeXSymbolInfo(text: "≮", kind: .operator_)),
    ("nmid", TeXSymbolInfo(text: "∤", kind: .operator_)),
    ("notin", TeXSymbolInfo(text: "∉", kind: .operator_)),
    ("nrightarrow", TeXSymbolInfo(text: "↛", kind: .operator_)),
    ("nsim", TeXSymbolInfo(text: "≁", kind: .operator_)),
    ("nsubseteq", TeXSymbolInfo(text: "⊈", kind: .operator_)),
    ("nsupseteq", TeXSymbolInfo(text: "⊉", kind: .operator_)),
    ("nu", TeXSymbolInfo(text: "ν", kind: .identifier(upright: false))),
    ("nvDash", TeXSymbolInfo(text: "⊭", kind: .operator_)),
    ("nvdash", TeXSymbolInfo(text: "⊬", kind: .operator_)),
    ("nwarrow", TeXSymbolInfo(text: "↖", kind: .operator_)),
    ("odot", TeXSymbolInfo(text: "⊙", kind: .operator_)),
    ("oiiint", TeXSymbolInfo(text: "∰", kind: .bigOperator(movableLimits: false))),
    ("oiint", TeXSymbolInfo(text: "∯", kind: .bigOperator(movableLimits: false))),
    ("oint", TeXSymbolInfo(text: "∮", kind: .bigOperator(movableLimits: false))),
    ("omega", TeXSymbolInfo(text: "ω", kind: .identifier(upright: false))),
    ("omicron", TeXSymbolInfo(text: "ο", kind: .identifier(upright: false))),
    ("ominus", TeXSymbolInfo(text: "⊖", kind: .operator_)),
    ("oplus", TeXSymbolInfo(text: "⊕", kind: .operator_)),
    ("oslash", TeXSymbolInfo(text: "⊘", kind: .operator_)),
    ("otimes", TeXSymbolInfo(text: "⊗", kind: .operator_)),
    ("owns", TeXSymbolInfo(text: "∋", kind: .operator_)),
    ("parallel", TeXSymbolInfo(text: "∥", kind: .operator_)),
    ("partial", TeXSymbolInfo(text: "∂", kind: .identifier(upright: false))),
    ("perp", TeXSymbolInfo(text: "⊥", kind: .operator_)),
    ("phi", TeXSymbolInfo(text: "ϕ", kind: .identifier(upright: false))),
    ("pi", TeXSymbolInfo(text: "π", kind: .identifier(upright: false))),
    ("pitchfork", TeXSymbolInfo(text: "⋔", kind: .operator_)),
    ("pm", TeXSymbolInfo(text: "±", kind: .operator_)),
    ("pounds", TeXSymbolInfo(text: "£", kind: .operator_)),
    ("prec", TeXSymbolInfo(text: "≺", kind: .operator_)),
    ("preceq", TeXSymbolInfo(text: "⪯", kind: .operator_)),
    ("prime", TeXSymbolInfo(text: "′", kind: .operator_)),
    ("prod", TeXSymbolInfo(text: "∏", kind: .bigOperator(movableLimits: true))),
    ("propto", TeXSymbolInfo(text: "∝", kind: .operator_)),
    ("psi", TeXSymbolInfo(text: "ψ", kind: .identifier(upright: false))),
    ("rVert", TeXSymbolInfo(text: "‖", kind: .fence(form: .postfix))),
    ("rangle", TeXSymbolInfo(text: "⟩", kind: .fence(form: .postfix))),
    ("rbrace", TeXSymbolInfo(text: "}", kind: .fence(form: .postfix))),
    ("rbrack", TeXSymbolInfo(text: "]", kind: .fence(form: .postfix))),
    ("rceil", TeXSymbolInfo(text: "⌉", kind: .fence(form: .postfix))),
    ("rfloor", TeXSymbolInfo(text: "⌋", kind: .fence(form: .postfix))),
    ("rho", TeXSymbolInfo(text: "ρ", kind: .identifier(upright: false))),
    ("rightarrow", TeXSymbolInfo(text: "→", kind: .operator_)),
    ("rightarrowtail", TeXSymbolInfo(text: "↣", kind: .operator_)),
    ("rightharpoondown", TeXSymbolInfo(text: "⇁", kind: .operator_)),
    ("rightharpoonup", TeXSymbolInfo(text: "⇀", kind: .operator_)),
    ("rightleftharpoons", TeXSymbolInfo(text: "⇌", kind: .operator_)),
    ("rightsquigarrow", TeXSymbolInfo(text: "⇝", kind: .operator_)),
    ("rtimes", TeXSymbolInfo(text: "⋊", kind: .operator_)),
    ("rvert", TeXSymbolInfo(text: "|", kind: .fence(form: .postfix))),
    ("searrow", TeXSymbolInfo(text: "↘", kind: .operator_)),
    ("setminus", TeXSymbolInfo(text: "∖", kind: .operator_)),
    ("sharp", TeXSymbolInfo(text: "♯", kind: .operator_)),
    ("sigma", TeXSymbolInfo(text: "σ", kind: .identifier(upright: false))),
    ("sim", TeXSymbolInfo(text: "∼", kind: .operator_)),
    ("simeq", TeXSymbolInfo(text: "≃", kind: .operator_)),
    ("slash", TeXSymbolInfo(text: "/", kind: .operator_)),
    ("smallint", TeXSymbolInfo(text: "∫", kind: .bigOperator(movableLimits: false))),
    ("smallsetminus", TeXSymbolInfo(text: "∖", kind: .operator_)),
    ("smile", TeXSymbolInfo(text: "⌣", kind: .operator_)),
    ("spadesuit", TeXSymbolInfo(text: "♠", kind: .operator_)),
    ("sphericalangle", TeXSymbolInfo(text: "∢", kind: .operator_)),
    ("sqcap", TeXSymbolInfo(text: "⊓", kind: .operator_)),
    ("sqcup", TeXSymbolInfo(text: "⊔", kind: .operator_)),
    ("sqsubset", TeXSymbolInfo(text: "⊏", kind: .operator_)),
    ("sqsubseteq", TeXSymbolInfo(text: "⊑", kind: .operator_)),
    ("sqsupset", TeXSymbolInfo(text: "⊐", kind: .operator_)),
    ("sqsupseteq", TeXSymbolInfo(text: "⊒", kind: .operator_)),
    ("square", TeXSymbolInfo(text: "□", kind: .operator_)),
    ("star", TeXSymbolInfo(text: "⋆", kind: .operator_)),
    ("subset", TeXSymbolInfo(text: "⊂", kind: .operator_)),
    ("subseteq", TeXSymbolInfo(text: "⊆", kind: .operator_)),
    ("subsetneq", TeXSymbolInfo(text: "⊊", kind: .operator_)),
    ("succ", TeXSymbolInfo(text: "≻", kind: .operator_)),
    ("succeq", TeXSymbolInfo(text: "⪰", kind: .operator_)),
    ("sum", TeXSymbolInfo(text: "∑", kind: .bigOperator(movableLimits: true))),
    ("supset", TeXSymbolInfo(text: "⊃", kind: .operator_)),
    ("supseteq", TeXSymbolInfo(text: "⊇", kind: .operator_)),
    ("supsetneq", TeXSymbolInfo(text: "⊋", kind: .operator_)),
    ("surd", TeXSymbolInfo(text: "√", kind: .operator_)),
    ("swarrow", TeXSymbolInfo(text: "↙", kind: .operator_)),
    ("tau", TeXSymbolInfo(text: "τ", kind: .identifier(upright: false))),
    ("therefore", TeXSymbolInfo(text: "∴", kind: .operator_)),
    ("theta", TeXSymbolInfo(text: "θ", kind: .identifier(upright: false))),
    ("times", TeXSymbolInfo(text: "×", kind: .operator_)),
    ("to", TeXSymbolInfo(text: "→", kind: .operator_)),
    ("top", TeXSymbolInfo(text: "⊤", kind: .operator_)),
    ("triangle", TeXSymbolInfo(text: "△", kind: .operator_)),
    ("triangleleft", TeXSymbolInfo(text: "◁", kind: .operator_)),
    ("triangleq", TeXSymbolInfo(text: "≜", kind: .operator_)),
    ("triangleright", TeXSymbolInfo(text: "▷", kind: .operator_)),
    ("twoheadleftarrow", TeXSymbolInfo(text: "↞", kind: .operator_)),
    ("twoheadrightarrow", TeXSymbolInfo(text: "↠", kind: .operator_)),
    ("ulcorner", TeXSymbolInfo(text: "┌", kind: .fence(form: .prefix))),
    ("uparrow", TeXSymbolInfo(text: "↑", kind: .operator_)),
    ("updownarrow", TeXSymbolInfo(text: "↕", kind: .operator_)),
    ("uplus", TeXSymbolInfo(text: "⊎", kind: .operator_)),
    ("upsilon", TeXSymbolInfo(text: "υ", kind: .identifier(upright: false))),
    ("urcorner", TeXSymbolInfo(text: "┐", kind: .fence(form: .postfix))),
    ("vDash", TeXSymbolInfo(text: "⊨", kind: .operator_)),
    ("varDelta", TeXSymbolInfo(text: "𝛥", kind: .identifier(upright: false))),
    ("varGamma", TeXSymbolInfo(text: "𝛤", kind: .identifier(upright: false))),
    ("varLambda", TeXSymbolInfo(text: "𝛬", kind: .identifier(upright: false))),
    ("varOmega", TeXSymbolInfo(text: "𝛺", kind: .identifier(upright: false))),
    ("varPhi", TeXSymbolInfo(text: "𝛷", kind: .identifier(upright: false))),
    ("varPi", TeXSymbolInfo(text: "𝛱", kind: .identifier(upright: false))),
    ("varPsi", TeXSymbolInfo(text: "𝛹", kind: .identifier(upright: false))),
    ("varSigma", TeXSymbolInfo(text: "𝛴", kind: .identifier(upright: false))),
    ("varTheta", TeXSymbolInfo(text: "𝛩", kind: .identifier(upright: false))),
    ("varUpsilon", TeXSymbolInfo(text: "𝛶", kind: .identifier(upright: false))),
    ("varXi", TeXSymbolInfo(text: "𝛯", kind: .identifier(upright: false))),
    ("varepsilon", TeXSymbolInfo(text: "ε", kind: .identifier(upright: false))),
    ("varkappa", TeXSymbolInfo(text: "ϰ", kind: .identifier(upright: false))),
    ("varnothing", TeXSymbolInfo(text: "∅", kind: .identifier(upright: true))),
    ("varphi", TeXSymbolInfo(text: "φ", kind: .identifier(upright: false))),
    ("varpi", TeXSymbolInfo(text: "ϖ", kind: .identifier(upright: false))),
    ("varrho", TeXSymbolInfo(text: "ϱ", kind: .identifier(upright: false))),
    ("varsigma", TeXSymbolInfo(text: "ς", kind: .identifier(upright: false))),
    ("vartheta", TeXSymbolInfo(text: "ϑ", kind: .identifier(upright: false))),
    ("vdash", TeXSymbolInfo(text: "⊢", kind: .operator_)),
    ("vdots", TeXSymbolInfo(text: "⋮", kind: .operator_)),
    ("vee", TeXSymbolInfo(text: "∨", kind: .operator_)),
    ("veebar", TeXSymbolInfo(text: "⊻", kind: .operator_)),
    ("vert", TeXSymbolInfo(text: "|", kind: .fence(form: nil))),
    ("wedge", TeXSymbolInfo(text: "∧", kind: .operator_)),
    ("wp", TeXSymbolInfo(text: "℘", kind: .identifier(upright: false))),
    ("wr", TeXSymbolInfo(text: "≀", kind: .operator_)),
    ("xi", TeXSymbolInfo(text: "ξ", kind: .identifier(upright: false))),
    ("yen", TeXSymbolInfo(text: "¥", kind: .operator_)),
    ("zeta", TeXSymbolInfo(text: "ζ", kind: .identifier(upright: false))),
    ("{", TeXSymbolInfo(text: "{", kind: .fence(form: .prefix))),
    ("|", TeXSymbolInfo(text: "‖", kind: .fence(form: nil))),
    ("}", TeXSymbolInfo(text: "}", kind: .fence(form: .postfix))),
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Bin`.
  private static let binaryOperatorGlyphsSorted: [String] = [
    "+", "mod", "±", "×", "÷", "†",
    "‡", "−", "∓", "∖", "∗", "∘",
    "∙", "∧", "∨", "∩", "∪", "≀",
    "⊎", "⊓", "⊔", "⊕", "⊖", "⊗",
    "⊘", "⊙", "⊞", "⊟", "⊠", "⊡",
    "⊺", "⊻", "⊼", "⋄", "⋅", "⋆",
    "⋈", "⋉", "⋊", "△", "▷", "▽",
    "◁", "◯", "⨿",
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Rel`.
  private static let relationalOperatorGlyphsSorted: [String] = [
    ":", "<", "=", ">", "←", "↑",
    "→", "↓", "↔", "↕", "↖", "↗",
    "↘", "↙", "↚", "↛", "↞", "↠",
    "↢", "↣", "↦", "↩", "↪", "↮",
    "↺", "↻", "↼", "↽", "⇀", "⇁",
    "⇋", "⇌", "⇍", "⇎", "⇏", "⇐",
    "⇑", "⇒", "⇓", "⇔", "⇕", "⇝",
    "∈", "∉", "∋", "∌", "∝", "∣",
    "∤", "∥", "∦", "∼", "≁", "≃",
    "≄", "≅", "≇", "≈", "≉", "≍",
    "≐", "≔", "≕", "≜", "≠", "≡",
    "≢", "≤", "≥", "≪", "≫", "≬",
    "≮", "≯", "≰", "≱", "≺", "≻",
    "⊀", "⊁", "⊂", "⊃", "⊄", "⊅",
    "⊆", "⊇", "⊈", "⊉", "⊊", "⊋",
    "⊏", "⊐", "⊑", "⊒", "⊢", "⊣",
    "⊥", "⊨", "⊩", "⊬", "⊭", "⊮",
    "⋔", "⋘", "⋙", "⋠", "⋡", "⌢",
    "⌣", "⟵", "⟶", "⟷", "⟸", "⟹",
    "⟺", "⟼", "⩽", "⩾", "⪯", "⪰",
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Punct`.
  private static let punctuationOperatorGlyphsSorted: [String] = [
    ",", ";",
  ]

  /// Named functions: maps TeX command name to display text and movable-limits behavior.
  private static let namedFunctionsSorted: [(String, TeXNamedFunctionInfo)] = [
    ("Pr", TeXNamedFunctionInfo(text: "Pr", movableLimits: true)),
    ("arccos", TeXNamedFunctionInfo(text: "arccos", movableLimits: false)),
    ("arcsin", TeXNamedFunctionInfo(text: "arcsin", movableLimits: false)),
    ("arctan", TeXNamedFunctionInfo(text: "arctan", movableLimits: false)),
    ("arg", TeXNamedFunctionInfo(text: "arg", movableLimits: false)),
    ("cos", TeXNamedFunctionInfo(text: "cos", movableLimits: false)),
    ("cosh", TeXNamedFunctionInfo(text: "cosh", movableLimits: false)),
    ("cot", TeXNamedFunctionInfo(text: "cot", movableLimits: false)),
    ("coth", TeXNamedFunctionInfo(text: "coth", movableLimits: false)),
    ("csc", TeXNamedFunctionInfo(text: "csc", movableLimits: false)),
    ("deg", TeXNamedFunctionInfo(text: "deg", movableLimits: false)),
    ("det", TeXNamedFunctionInfo(text: "det", movableLimits: true)),
    ("dim", TeXNamedFunctionInfo(text: "dim", movableLimits: false)),
    ("exp", TeXNamedFunctionInfo(text: "exp", movableLimits: false)),
    ("gcd", TeXNamedFunctionInfo(text: "gcd", movableLimits: true)),
    ("hom", TeXNamedFunctionInfo(text: "hom", movableLimits: false)),
    ("inf", TeXNamedFunctionInfo(text: "inf", movableLimits: true)),
    ("ker", TeXNamedFunctionInfo(text: "ker", movableLimits: false)),
    ("lg", TeXNamedFunctionInfo(text: "lg", movableLimits: false)),
    ("lim", TeXNamedFunctionInfo(text: "lim", movableLimits: true)),
    ("liminf", TeXNamedFunctionInfo(text: "lim inf", movableLimits: true)),
    ("limsup", TeXNamedFunctionInfo(text: "lim sup", movableLimits: true)),
    ("ln", TeXNamedFunctionInfo(text: "ln", movableLimits: false)),
    ("log", TeXNamedFunctionInfo(text: "log", movableLimits: false)),
    ("max", TeXNamedFunctionInfo(text: "max", movableLimits: true)),
    ("min", TeXNamedFunctionInfo(text: "min", movableLimits: true)),
    ("sec", TeXNamedFunctionInfo(text: "sec", movableLimits: false)),
    ("sin", TeXNamedFunctionInfo(text: "sin", movableLimits: false)),
    ("sinh", TeXNamedFunctionInfo(text: "sinh", movableLimits: false)),
    ("sup", TeXNamedFunctionInfo(text: "sup", movableLimits: true)),
    ("tan", TeXNamedFunctionInfo(text: "tan", movableLimits: false)),
    ("tanh", TeXNamedFunctionInfo(text: "tanh", movableLimits: false)),
  ]

  private static let accentsSorted: [(String, TeXAccentInfo)] = [
    ("acute", TeXAccentInfo(symbol: "´", stretchy: false, under: false)),
    ("bar", TeXAccentInfo(symbol: "¯", stretchy: false, under: false)),
    ("breve", TeXAccentInfo(symbol: "˘", stretchy: false, under: false)),
    ("check", TeXAccentInfo(symbol: "ˇ", stretchy: false, under: false)),
    ("dddot", TeXAccentInfo(symbol: "⃛", stretchy: false, under: false)),
    ("ddot", TeXAccentInfo(symbol: "¨", stretchy: false, under: false)),
    ("dot", TeXAccentInfo(symbol: "˙", stretchy: false, under: false)),
    ("grave", TeXAccentInfo(symbol: "`", stretchy: false, under: false)),
    ("hat", TeXAccentInfo(symbol: "ˆ", stretchy: false, under: false)),
    ("overbrace", TeXAccentInfo(symbol: "⏞", stretchy: true, under: false)),
    ("overleftarrow", TeXAccentInfo(symbol: "←", stretchy: true, under: false)),
    ("overline", TeXAccentInfo(symbol: "‾", stretchy: true, under: false)),
    ("overrightarrow", TeXAccentInfo(symbol: "→", stretchy: true, under: false)),
    ("tilde", TeXAccentInfo(symbol: "˜", stretchy: false, under: false)),
    ("underbrace", TeXAccentInfo(symbol: "⏟", stretchy: true, under: true)),
    ("underline", TeXAccentInfo(symbol: "_", stretchy: true, under: true)),
    ("vec", TeXAccentInfo(symbol: "→", stretchy: false, under: false)),
    ("widehat", TeXAccentInfo(symbol: "^", stretchy: true, under: false)),
    ("widetilde", TeXAccentInfo(symbol: "~", stretchy: true, under: false)),
  ]

  private static let spacingCommandsSorted: [(String, String)] = [
    (" ", "0.25em"),
    ("!", "-0.1667em"),
    (",", "0.1667em"),
    (":", "0.2222em"),
    (";", "0.2778em"),
    (">", "0.2222em"),
    ("enspace", "0.5em"),
    ("medspace", "0.2222em"),
    ("negmedspace", "-0.2222em"),
    ("negthickspace", "-0.2778em"),
    ("negthinspace", "-0.1667em"),
    ("qquad", "2em"),
    ("quad", "1em"),
    ("thickspace", "0.2778em"),
    ("thinspace", "0.1667em"),
  ]

  private static let sizeCommandsSorted: [(String, TeXSizeInfo)] = [
    ("Big", TeXSizeInfo(em: "1.8em", form: nil, fence: false)),
    ("Bigg", TeXSizeInfo(em: "3em", form: nil, fence: false)),
    ("Biggl", TeXSizeInfo(em: "3em", form: .prefix, fence: true)),
    ("Biggm", TeXSizeInfo(em: "3em", form: .infix, fence: false)),
    ("Biggr", TeXSizeInfo(em: "3em", form: .postfix, fence: true)),
    ("Bigl", TeXSizeInfo(em: "1.8em", form: .prefix, fence: true)),
    ("Bigm", TeXSizeInfo(em: "1.8em", form: .infix, fence: false)),
    ("Bigr", TeXSizeInfo(em: "1.8em", form: .postfix, fence: true)),
    ("big", TeXSizeInfo(em: "1.2em", form: nil, fence: false)),
    ("bigg", TeXSizeInfo(em: "2.4em", form: nil, fence: false)),
    ("biggl", TeXSizeInfo(em: "2.4em", form: .prefix, fence: true)),
    ("biggm", TeXSizeInfo(em: "2.4em", form: .infix, fence: false)),
    ("biggr", TeXSizeInfo(em: "2.4em", form: .postfix, fence: true)),
    ("bigl", TeXSizeInfo(em: "1.2em", form: .prefix, fence: true)),
    ("bigm", TeXSizeInfo(em: "1.2em", form: .infix, fence: false)),
    ("bigr", TeXSizeInfo(em: "1.2em", form: .postfix, fence: true)),
  ]

  /// Valid delimiter control sequence names mapped to their Unicode glyph.
  private static let controlDelimitersSorted: [(String, String)] = [
    ("Downarrow", "⇓"),
    ("Uparrow", "⇑"),
    ("Updownarrow", "⇕"),
    ("Vert", "‖"),
    ("backslash", "\\"),
    ("downarrow", "↓"),
    ("lVert", "‖"),
    ("langle", "⟨"),
    ("lbrace", "{"),
    ("lbrack", "["),
    ("lceil", "⌈"),
    ("lfloor", "⌊"),
    ("lvert", "|"),
    ("rVert", "‖"),
    ("rangle", "⟩"),
    ("rbrace", "}"),
    ("rbrack", "]"),
    ("rceil", "⌉"),
    ("rfloor", "⌋"),
    ("rvert", "|"),
    ("uparrow", "↑"),
    ("updownarrow", "↕"),
    ("vert", "|"),
    ("{", "{"),
    ("|", "‖"),
    ("}", "}"),
  ]

  private static let notNegationsSorted: [(String, String)] = [
    ("<", "≮"),
    ("=", "≠"),
    (">", "≯"),
    ("←", "↚"),
    ("→", "↛"),
    ("↔", "↮"),
    ("⇐", "⇍"),
    ("⇒", "⇏"),
    ("⇔", "⇎"),
    ("∃", "∄"),
    ("∈", "∉"),
    ("∋", "∌"),
    ("∣", "∤"),
    ("∥", "∦"),
    ("∼", "≁"),
    ("≃", "≄"),
    ("≅", "≇"),
    ("≈", "≉"),
    ("≡", "≢"),
    ("≤", "≰"),
    ("≥", "≱"),
    ("≺", "⊀"),
    ("≻", "⊁"),
    ("⊂", "⊄"),
    ("⊃", "⊅"),
    ("⊆", "⊈"),
    ("⊇", "⊉"),
    ("⊢", "⊬"),
    ("⊨", "⊭"),
    ("⪯", "⋠"),
    ("⪰", "⋡"),
  ]

  /// Strict CSS color allowlist (named colors + `#RGB` / `#RRGGBB` hex only).
  private static let namedColorsSorted: [String] = [
    "aqua", "beige", "black", "blue", "brown", "chocolate",
    "coral", "crimson", "currentcolor", "cyan", "darkblue", "darkgray",
    "darkgreen", "darkgrey", "darkred", "fuchsia", "gold", "gray",
    "green", "grey", "indigo", "ivory", "khaki", "lavender",
    "lightblue", "lightgray", "lightgreen", "lightgrey", "lime", "magenta",
    "maroon", "navy", "olive", "orange", "orchid", "pink",
    "plum", "purple", "red", "salmon", "sienna", "silver",
    "tan", "teal", "transparent", "turquoise", "violet", "white",
    "yellow",
  ]

  // MARK: - Color, Dimension & Math-Font Helpers

  static func validateColor(_ raw: String) throws(TeXError) -> String {
    let trimmed = trimASCIIWhitespace(raw)
    guard !utf8IsEmpty(trimmed), trimmed.utf8.count <= 32 else {
      throw TeXError.invalidColor(raw)
    }
    let lowered = asciiLowercased(trimmed)
    let bytes = Array(lowered.utf8)
    if bytes[0] == 0x23 {
      let hexLen = bytes.count - 1
      guard hexLen == 3 || hexLen == 6 else {
        throw TeXError.invalidColor(raw)
      }
      var i = 1
      while i < bytes.count {
        let byte = bytes[i]
        let isHex = (byte >= 0x30 && byte <= 0x39) || (byte >= 0x61 && byte <= 0x66)
        guard isHex else {
          throw TeXError.invalidColor(raw)
        }
        i += 1
      }
      return lowered
    }
    if isNamedColor(lowered) {
      return utf8Equals(lowered, "currentcolor") ? "currentColor" : lowered
    }
    throw TeXError.invalidColor(raw)
  }

  /// Parses a TeX length (e.g. `1.5em`, `-10pt`, `18mu`), converts to `em`,
  /// rejects non-finite or malformed strings, and clamps symmetrically to `±maxAbsEm`.
  static func parseDimension(
    _ raw: String,
    allowNegative: Bool = true,
    maxAbsEm: Double = 20.0
  ) throws(TeXError) -> Double {
    let trimmed = trimASCIIWhitespace(raw)
    guard !utf8IsEmpty(trimmed), trimmed.utf8.count <= 48 else {
      throw TeXError.invalidDimension(raw)
    }

    let bytes = Array(trimmed.utf8)
    var pos = 0

    var negative = false
    if bytes[pos] == 0x2D {
      negative = true
      pos += 1
    } else if bytes[pos] == 0x2B {
      pos += 1
    }

    let numStart = pos
    var intDigits = 0
    var fracDigits = 0
    var sawDot = false
    var value: Double = 0.0
    var fracScale: Double = 0.1

    while pos < bytes.count {
      let b = bytes[pos]
      if b >= 0x30 && b <= 0x39 {
        let d = Double(b - 0x30)
        if sawDot {
          if fracDigits < 15 {
            value += d * fracScale
            fracScale *= 0.1
          }
          fracDigits += 1
        } else {
          intDigits += 1
          guard intDigits <= 20 else {
            throw TeXError.invalidDimension(raw)
          }
          value = value * 10.0 + d
        }
        pos += 1
      } else if b == 0x2E && !sawDot {
        sawDot = true
        pos += 1
      } else {
        break
      }
    }

    guard intDigits > 0 || fracDigits > 0, pos > numStart else {
      throw TeXError.invalidDimension(raw)
    }

    // Optional spaces between number and unit.
    while pos < bytes.count && (bytes[pos] == 0x20 || bytes[pos] == 0x09) {
      pos += 1
    }

    guard pos + 2 == bytes.count else {
      throw TeXError.invalidDimension(raw)
    }

    let u0 = asciiLowerByte(bytes[pos])
    let u1 = asciiLowerByte(bytes[pos + 1])

    let factor: Double
    switch (u0, u1) {
    case (0x65, 0x6D): factor = 1.0 // em
    case (0x65, 0x78): factor = 0.431 // ex
    case (0x70, 0x74): factor = 0.1 // pt
    case (0x70, 0x63): factor = 1.2 // pc
    case (0x69, 0x6E): factor = 7.227 // in
    case (0x63, 0x6D): factor = 7.227 / 2.54 // cm
    case (0x6D, 0x6D): factor = 7.227 / 25.4 // mm
    case (0x70, 0x78): factor = 0.075 // px
    case (0x6D, 0x75): factor = 1.0 / 18.0 // mu
    case (0x62, 0x70): factor = 7.227 / 72.0 // bp
    case (0x73, 0x70): factor = 0.1 / 65_536.0 // sp
    default:
      throw TeXError.invalidDimension(raw)
    }

    let signed = negative ? -value : value
    let emValue = signed * factor
    guard emValue.isFinite else {
      throw TeXError.invalidDimension(raw)
    }
    if !allowNegative && emValue < 0 {
      throw TeXError.invalidDimension(raw)
    }

    let clamped = min(max(emValue, -maxAbsEm), maxAbsEm)
    return clamped == 0 ? 0 : clamped
  }

  /// Pure-Swift decimal formatter producing clean `em` lengths (up to 4 decimal places).
  static func formatEm(_ value: Double) -> String {
    guard value.isFinite else { return "0em" }
    let negative = value < 0
    let absVal = negative ? -value : value
    let scaled = absVal * 10_000.0
    guard scaled <= 9_007_199_254_740_992.0 else { return "0em" }
    let absInt = UInt64(scaled + 0.5)
    if absInt == 0 {
      return "0em"
    }
    let whole = absInt / 10_000
    var frac = absInt % 10_000

    var out = TeXByteBuffer(capacity: 16)
    if negative {
      out.append(0x2D)
    }
    out.appendUInt64(whole)
    if frac != 0 {
      var digits = 4
      while frac % 10 == 0 {
        frac /= 10
        digits -= 1
      }
      var fracBuf = TeXByteBuffer(capacity: 4)
      fracBuf.appendUInt64(frac)
      out.append(0x2E)
      var pad = digits - fracBuf.bytes.count
      while pad > 0 {
        out.append(0x30)
        pad -= 1
      }
      out.bytes.append(contentsOf: fracBuf.bytes)
    }
    out.append("em")
    return out.build()
  }

  /// Maps a Latin, Greek, or digit scalar value into the corresponding Unicode
  /// Mathematical Alphanumeric Symbol (or Letterlike Symbol exception) for
  /// MathML Core compliance, since `mathvariant` values other than `normal`
  /// are deprecated in MathML Core.
  static func mapMathFont(_ v: UInt32, font: TeXMathFont) -> UInt32? {
    switch font {
    case .roman:
      return nil

    case .bold:
      if v >= 0x41 && v <= 0x5A { return 0x1D400 + (v - 0x41) }
      if v >= 0x61 && v <= 0x7A { return 0x1D41A + (v - 0x61) }
      if v >= 0x30 && v <= 0x39 { return 0x1D7CE + (v - 0x30) }
      return mapGreek(v, upper1: 0x1D6A8, thetaSymbol: 0x1D6B9, upper2: 0x1D6BA, nabla: 0x1D6C1, lower: 0x1D6C2)

    case .italic:
      if v >= 0x41 && v <= 0x5A { return 0x1D434 + (v - 0x41) }
      if v == 0x68 { return 0x210E } // ℎ
      if v >= 0x61 && v <= 0x7A { return 0x1D44E + (v - 0x61) }
      return mapGreek(v, upper1: 0x1D6E2, thetaSymbol: 0x1D6F3, upper2: 0x1D6F4, nabla: 0x1D6FB, lower: 0x1D6FC)

    case .boldItalic:
      if v >= 0x41 && v <= 0x5A { return 0x1D468 + (v - 0x41) }
      if v >= 0x61 && v <= 0x7A { return 0x1D482 + (v - 0x61) }
      if v >= 0x30 && v <= 0x39 { return 0x1D7CE + (v - 0x30) }
      return mapGreek(v, upper1: 0x1D71C, thetaSymbol: 0x1D72D, upper2: 0x1D72E, nabla: 0x1D735, lower: 0x1D736)

    case .calligraphic, .script:
      switch v {
      case 0x42: return 0x212C // ℬ
      case 0x45: return 0x2130 // ℰ
      case 0x46: return 0x2131 // ℱ
      case 0x48: return 0x210B // ℋ
      case 0x49: return 0x2110 // ℐ
      case 0x4C: return 0x2112 // ℒ
      case 0x4D: return 0x2133 // ℳ
      case 0x52: return 0x211B // ℛ
      case 0x65: return 0x212F // ℯ
      case 0x67: return 0x210A // ℊ
      case 0x6F: return 0x2134 // ℴ
      case 0x41...0x5A: return 0x1D49C + (v - 0x41)
      case 0x61...0x7A: return 0x1D4B6 + (v - 0x61)
      default: return nil
      }

    case .fraktur:
      switch v {
      case 0x43: return 0x212D // ℭ
      case 0x48: return 0x210C // ℌ
      case 0x49: return 0x2111 // ℑ
      case 0x52: return 0x211C // ℜ
      case 0x5A: return 0x2128 // ℨ
      case 0x41...0x5A: return 0x1D504 + (v - 0x41)
      case 0x61...0x7A: return 0x1D51E + (v - 0x61)
      default: return nil
      }

    case .doubleStruck:
      switch v {
      case 0x43: return 0x2102 // ℂ
      case 0x48: return 0x210D // ℍ
      case 0x4E: return 0x2115 // ℕ
      case 0x50: return 0x2119 // ℙ
      case 0x51: return 0x211A // ℚ
      case 0x52: return 0x211D // ℝ
      case 0x5A: return 0x2124 // ℤ
      case 0x41...0x5A: return 0x1D538 + (v - 0x41)
      case 0x61...0x7A: return 0x1D552 + (v - 0x61)
      case 0x30...0x39: return 0x1D7D8 + (v - 0x30)
      default: return nil
      }

    case .sansSerif:
      if v >= 0x41 && v <= 0x5A { return 0x1D5A0 + (v - 0x41) }
      if v >= 0x61 && v <= 0x7A { return 0x1D5BA + (v - 0x61) }
      if v >= 0x30 && v <= 0x39 { return 0x1D7E2 + (v - 0x30) }
      return nil

    case .monospace:
      if v >= 0x41 && v <= 0x5A { return 0x1D670 + (v - 0x41) }
      if v >= 0x61 && v <= 0x7A { return 0x1D68A + (v - 0x61) }
      if v >= 0x30 && v <= 0x39 { return 0x1D7F6 + (v - 0x30) }
      return nil
    }
  }

  private static func mapGreek(
    _ v: UInt32,
    upper1: UInt32,
    thetaSymbol: UInt32,
    upper2: UInt32,
    nabla: UInt32,
    lower: UInt32
  ) -> UInt32? {
    switch v {
    case 0x0391...0x03A1: return upper1 + (v - 0x0391)
    case 0x03F4: return thetaSymbol
    case 0x03A3...0x03A9: return upper2 + (v - 0x03A3)
    case 0x2207: return nabla
    case 0x03B1...0x03C9: return lower + (v - 0x03B1)
    case 0x2202: return lower + 25 // ∂
    case 0x03F5: return lower + 26 // ϵ
    case 0x03D1: return lower + 27 // ϑ
    case 0x03F0: return lower + 28 // ϰ
    case 0x03D5: return lower + 29 // ϕ
    case 0x03F1: return lower + 30 // ϱ
    case 0x03D6: return lower + 31 // ϖ
    default: return nil
    }
  }

  static func trimASCIIWhitespace(_ s: String) -> String {
    let bytes = Array(s.utf8)
    var start = 0
    var end = bytes.count
    while start < end && isASCIIWhitespaceByte(bytes[start]) { start += 1 }
    while end > start && isASCIIWhitespaceByte(bytes[end - 1]) { end -= 1 }
    return String(decoding: bytes[start..<end], as: UTF8.self)
  }

  static func asciiLowercased(_ s: String) -> String {
    var out: [UInt8] = []
    out.reserveCapacity(s.utf8.count)
    for byte in s.utf8 {
      out.append(asciiLowerByte(byte))
    }
    return String(decoding: out, as: UTF8.self)
  }

  private static func asciiLowerByte(_ byte: UInt8) -> UInt8 {
    (byte >= 0x41 && byte <= 0x5A) ? byte + 32 : byte
  }

  private static func isASCIIWhitespaceByte(_ byte: UInt8) -> Bool {
    byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D || byte == 0x0C
  }
}
