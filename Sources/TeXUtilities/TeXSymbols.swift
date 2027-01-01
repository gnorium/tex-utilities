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

internal enum TeXSymbolKind: Equatable, Sendable {
  case identifier(upright: Bool)
  case operator_
  case fence(form: String?)
  case bigOperator(movableLimits: Bool)
}

internal struct TeXSymbolInfo: Equatable, Sendable {
  let text: String
  let kind: TeXSymbolKind
}

internal struct TeXAccentInfo: Equatable, Sendable {
  let symbol: String
  let stretchy: Bool
  let under: Bool
}

internal struct TeXSizeInfo: Equatable, Sendable {
  let em: String
  let form: String?
  let fence: Bool
}

internal enum TeXSymbols {
  /// Commands explicitly rejected for security and isolation (no links, raw HTML,
  /// images, macro definitions, file I/O, or TeX primitive escapes).
  static let untrustedCommands: Set<String> = [
    "href", "url", "htmlClass", "htmlId", "htmlStyle", "htmlData",
    "includegraphics",
    "def", "gdef", "edef", "xdef",
    "newcommand", "renewcommand", "providecommand",
    "let", "futurelet",
    "input", "include", "write", "openout", "closeout", "openin", "closein", "read",
    "catcode", "special", "pdfliteral", "directlua",
    "csname", "endcsname", "expandafter", "noexpand",
    "global", "long", "outer", "immediate",
  ]

  static let symbols: [String: TeXSymbolInfo] = [
    // Greek lowercase
    "alpha": .init(text: "α", kind: .identifier(upright: false)),
    "beta": .init(text: "β", kind: .identifier(upright: false)),
    "gamma": .init(text: "γ", kind: .identifier(upright: false)),
    "delta": .init(text: "δ", kind: .identifier(upright: false)),
    "epsilon": .init(text: "ϵ", kind: .identifier(upright: false)),
    "varepsilon": .init(text: "ε", kind: .identifier(upright: false)),
    "zeta": .init(text: "ζ", kind: .identifier(upright: false)),
    "eta": .init(text: "η", kind: .identifier(upright: false)),
    "theta": .init(text: "θ", kind: .identifier(upright: false)),
    "vartheta": .init(text: "ϑ", kind: .identifier(upright: false)),
    "iota": .init(text: "ι", kind: .identifier(upright: false)),
    "kappa": .init(text: "κ", kind: .identifier(upright: false)),
    "varkappa": .init(text: "ϰ", kind: .identifier(upright: false)),
    "lambda": .init(text: "λ", kind: .identifier(upright: false)),
    "mu": .init(text: "μ", kind: .identifier(upright: false)),
    "nu": .init(text: "ν", kind: .identifier(upright: false)),
    "xi": .init(text: "ξ", kind: .identifier(upright: false)),
    "omicron": .init(text: "ο", kind: .identifier(upright: false)),
    "pi": .init(text: "π", kind: .identifier(upright: false)),
    "varpi": .init(text: "ϖ", kind: .identifier(upright: false)),
    "rho": .init(text: "ρ", kind: .identifier(upright: false)),
    "varrho": .init(text: "ϱ", kind: .identifier(upright: false)),
    "sigma": .init(text: "σ", kind: .identifier(upright: false)),
    "varsigma": .init(text: "ς", kind: .identifier(upright: false)),
    "tau": .init(text: "τ", kind: .identifier(upright: false)),
    "upsilon": .init(text: "υ", kind: .identifier(upright: false)),
    "phi": .init(text: "ϕ", kind: .identifier(upright: false)),
    "varphi": .init(text: "φ", kind: .identifier(upright: false)),
    "chi": .init(text: "χ", kind: .identifier(upright: false)),
    "psi": .init(text: "ψ", kind: .identifier(upright: false)),
    "omega": .init(text: "ω", kind: .identifier(upright: false)),

    // Greek uppercase (upright in standard TeX)
    "Alpha": .init(text: "Α", kind: .identifier(upright: true)),
    "Beta": .init(text: "Β", kind: .identifier(upright: true)),
    "Gamma": .init(text: "Γ", kind: .identifier(upright: true)),
    "Delta": .init(text: "Δ", kind: .identifier(upright: true)),
    "Epsilon": .init(text: "Ε", kind: .identifier(upright: true)),
    "Zeta": .init(text: "Ζ", kind: .identifier(upright: true)),
    "Eta": .init(text: "Η", kind: .identifier(upright: true)),
    "Theta": .init(text: "Θ", kind: .identifier(upright: true)),
    "Iota": .init(text: "Ι", kind: .identifier(upright: true)),
    "Kappa": .init(text: "Κ", kind: .identifier(upright: true)),
    "Lambda": .init(text: "Λ", kind: .identifier(upright: true)),
    "Mu": .init(text: "Μ", kind: .identifier(upright: true)),
    "Nu": .init(text: "Ν", kind: .identifier(upright: true)),
    "Xi": .init(text: "Ξ", kind: .identifier(upright: true)),
    "Omicron": .init(text: "Ο", kind: .identifier(upright: true)),
    "Pi": .init(text: "Π", kind: .identifier(upright: true)),
    "Rho": .init(text: "Ρ", kind: .identifier(upright: true)),
    "Sigma": .init(text: "Σ", kind: .identifier(upright: true)),
    "Tau": .init(text: "Τ", kind: .identifier(upright: true)),
    "Upsilon": .init(text: "Υ", kind: .identifier(upright: true)),
    "Phi": .init(text: "Φ", kind: .identifier(upright: true)),
    "Chi": .init(text: "Χ", kind: .identifier(upright: true)),
    "Psi": .init(text: "Ψ", kind: .identifier(upright: true)),
    "Omega": .init(text: "Ω", kind: .identifier(upright: true)),

    // Italic uppercase Greek variants
    "varGamma": .init(text: "𝛤", kind: .identifier(upright: false)),
    "varDelta": .init(text: "𝛥", kind: .identifier(upright: false)),
    "varTheta": .init(text: "𝛩", kind: .identifier(upright: false)),
    "varLambda": .init(text: "𝛬", kind: .identifier(upright: false)),
    "varXi": .init(text: "𝛯", kind: .identifier(upright: false)),
    "varPi": .init(text: "𝛱", kind: .identifier(upright: false)),
    "varSigma": .init(text: "𝛴", kind: .identifier(upright: false)),
    "varUpsilon": .init(text: "𝛶", kind: .identifier(upright: false)),
    "varPhi": .init(text: "𝛷", kind: .identifier(upright: false)),
    "varPsi": .init(text: "𝛹", kind: .identifier(upright: false)),
    "varOmega": .init(text: "𝛺", kind: .identifier(upright: false)),

    // Hebrew
    "aleph": .init(text: "ℵ", kind: .identifier(upright: true)),
    "beth": .init(text: "ℶ", kind: .identifier(upright: true)),
    "gimel": .init(text: "ℷ", kind: .identifier(upright: true)),
    "daleth": .init(text: "ℸ", kind: .identifier(upright: true)),

    // Letterlike
    "infty": .init(text: "∞", kind: .identifier(upright: true)),
    "partial": .init(text: "∂", kind: .operator_),
    "nabla": .init(text: "∇", kind: .operator_),
    "hbar": .init(text: "ℏ", kind: .identifier(upright: false)),
    "hslash": .init(text: "ℏ", kind: .identifier(upright: false)),
    "ell": .init(text: "ℓ", kind: .identifier(upright: false)),
    "wp": .init(text: "℘", kind: .identifier(upright: false)),
    "Re": .init(text: "ℜ", kind: .identifier(upright: true)),
    "Im": .init(text: "ℑ", kind: .identifier(upright: true)),
    "emptyset": .init(text: "∅", kind: .identifier(upright: true)),
    "varnothing": .init(text: "∅", kind: .identifier(upright: true)),
    "imath": .init(text: "ı", kind: .identifier(upright: false)),
    "jmath": .init(text: "ȷ", kind: .identifier(upright: false)),
    "eth": .init(text: "ð", kind: .identifier(upright: false)),
    "mho": .init(text: "℧", kind: .identifier(upright: true)),
    "Finv": .init(text: "Ⅎ", kind: .identifier(upright: true)),
    "Game": .init(text: "⅁", kind: .identifier(upright: true)),
    "complement": .init(text: "∁", kind: .operator_),
    "Bbbk": .init(text: "𝕜", kind: .identifier(upright: true)),

    // Binary operators
    "pm": .init(text: "±", kind: .operator_),
    "mp": .init(text: "∓", kind: .operator_),
    "times": .init(text: "×", kind: .operator_),
    "div": .init(text: "÷", kind: .operator_),
    "cdot": .init(text: "⋅", kind: .operator_),
    "cdotp": .init(text: "⋅", kind: .operator_),
    "centerdot": .init(text: "⋅", kind: .operator_),
    "ast": .init(text: "∗", kind: .operator_),
    "star": .init(text: "⋆", kind: .operator_),
    "circ": .init(text: "∘", kind: .operator_),
    "bullet": .init(text: "∙", kind: .operator_),
    "oplus": .init(text: "⊕", kind: .operator_),
    "ominus": .init(text: "⊖", kind: .operator_),
    "otimes": .init(text: "⊗", kind: .operator_),
    "oslash": .init(text: "⊘", kind: .operator_),
    "odot": .init(text: "⊙", kind: .operator_),
    "amalg": .init(text: "⨿", kind: .operator_),
    "wr": .init(text: "≀", kind: .operator_),
    "uplus": .init(text: "⊎", kind: .operator_),
    "sqcap": .init(text: "⊓", kind: .operator_),
    "sqcup": .init(text: "⊔", kind: .operator_),
    "cup": .init(text: "∪", kind: .operator_),
    "cap": .init(text: "∩", kind: .operator_),
    "setminus": .init(text: "∖", kind: .operator_),
    "smallsetminus": .init(text: "∖", kind: .operator_),
    "bigcirc": .init(text: "◯", kind: .operator_),
    "triangleleft": .init(text: "◁", kind: .operator_),
    "triangleright": .init(text: "▷", kind: .operator_),
    "bigtriangleup": .init(text: "△", kind: .operator_),
    "bigtriangledown": .init(text: "▽", kind: .operator_),
    "ltimes": .init(text: "⋉", kind: .operator_),
    "rtimes": .init(text: "⋊", kind: .operator_),
    "bowtie": .init(text: "⋈", kind: .operator_),
    "intercal": .init(text: "⊺", kind: .operator_),
    "veebar": .init(text: "⊻", kind: .operator_),
    "barwedge": .init(text: "⊼", kind: .operator_),
    "boxplus": .init(text: "⊞", kind: .operator_),
    "boxminus": .init(text: "⊟", kind: .operator_),
    "boxtimes": .init(text: "⊠", kind: .operator_),
    "boxdot": .init(text: "⊡", kind: .operator_),

    // Relational operators
    "leq": .init(text: "≤", kind: .operator_),
    "le": .init(text: "≤", kind: .operator_),
    "geq": .init(text: "≥", kind: .operator_),
    "ge": .init(text: "≥", kind: .operator_),
    "leqslant": .init(text: "⩽", kind: .operator_),
    "geqslant": .init(text: "⩾", kind: .operator_),
    "neq": .init(text: "≠", kind: .operator_),
    "ne": .init(text: "≠", kind: .operator_),
    "equiv": .init(text: "≡", kind: .operator_),
    "nequiv": .init(text: "≢", kind: .operator_),
    "approx": .init(text: "≈", kind: .operator_),
    "cong": .init(text: "≅", kind: .operator_),
    "ncong": .init(text: "≇", kind: .operator_),
    "sim": .init(text: "∼", kind: .operator_),
    "nsim": .init(text: "≁", kind: .operator_),
    "simeq": .init(text: "≃", kind: .operator_),
    "propto": .init(text: "∝", kind: .operator_),
    "ll": .init(text: "≪", kind: .operator_),
    "gg": .init(text: "≫", kind: .operator_),
    "lll": .init(text: "⋘", kind: .operator_),
    "ggg": .init(text: "⋙", kind: .operator_),
    "nless": .init(text: "≮", kind: .operator_),
    "ngtr": .init(text: "≯", kind: .operator_),
    "nleq": .init(text: "≰", kind: .operator_),
    "ngeq": .init(text: "≱", kind: .operator_),
    "prec": .init(text: "≺", kind: .operator_),
    "succ": .init(text: "≻", kind: .operator_),
    "preceq": .init(text: "⪯", kind: .operator_),
    "succeq": .init(text: "⪰", kind: .operator_),
    "subset": .init(text: "⊂", kind: .operator_),
    "supset": .init(text: "⊃", kind: .operator_),
    "subseteq": .init(text: "⊆", kind: .operator_),
    "supseteq": .init(text: "⊇", kind: .operator_),
    "nsubseteq": .init(text: "⊈", kind: .operator_),
    "nsupseteq": .init(text: "⊉", kind: .operator_),
    "subsetneq": .init(text: "⊊", kind: .operator_),
    "supsetneq": .init(text: "⊋", kind: .operator_),
    "sqsubset": .init(text: "⊏", kind: .operator_),
    "sqsupset": .init(text: "⊐", kind: .operator_),
    "sqsubseteq": .init(text: "⊑", kind: .operator_),
    "sqsupseteq": .init(text: "⊒", kind: .operator_),
    "in": .init(text: "∈", kind: .operator_),
    "ni": .init(text: "∋", kind: .operator_),
    "owns": .init(text: "∋", kind: .operator_),
    "notin": .init(text: "∉", kind: .operator_),
    "vdash": .init(text: "⊢", kind: .operator_),
    "dashv": .init(text: "⊣", kind: .operator_),
    "models": .init(text: "⊨", kind: .operator_),
    "vDash": .init(text: "⊨", kind: .operator_),
    "Vdash": .init(text: "⊩", kind: .operator_),
    "nvdash": .init(text: "⊬", kind: .operator_),
    "nvDash": .init(text: "⊭", kind: .operator_),
    "perp": .init(text: "⊥", kind: .operator_),
    "parallel": .init(text: "∥", kind: .operator_),
    "mid": .init(text: "∣", kind: .operator_),
    "nmid": .init(text: "∤", kind: .operator_),
    "asymp": .init(text: "≍", kind: .operator_),
    "doteq": .init(text: "≐", kind: .operator_),
    "triangleq": .init(text: "≜", kind: .operator_),
    "coloneqq": .init(text: "≔", kind: .operator_),
    "eqqcolon": .init(text: "≕", kind: .operator_),
    "smile": .init(text: "⌣", kind: .operator_),
    "frown": .init(text: "⌢", kind: .operator_),
    "between": .init(text: "≬", kind: .operator_),
    "pitchfork": .init(text: "⋔", kind: .operator_),

    // Arrows
    "to": .init(text: "→", kind: .operator_),
    "rightarrow": .init(text: "→", kind: .operator_),
    "gets": .init(text: "←", kind: .operator_),
    "leftarrow": .init(text: "←", kind: .operator_),
    "leftrightarrow": .init(text: "↔", kind: .operator_),
    "Rightarrow": .init(text: "⇒", kind: .operator_),
    "Leftarrow": .init(text: "⇐", kind: .operator_),
    "Leftrightarrow": .init(text: "⇔", kind: .operator_),
    "mapsto": .init(text: "↦", kind: .operator_),
    "longmapsto": .init(text: "⟼", kind: .operator_),
    "longrightarrow": .init(text: "⟶", kind: .operator_),
    "longleftarrow": .init(text: "⟵", kind: .operator_),
    "longleftrightarrow": .init(text: "⟷", kind: .operator_),
    "Longrightarrow": .init(text: "⟹", kind: .operator_),
    "Longleftarrow": .init(text: "⟸", kind: .operator_),
    "Longleftrightarrow": .init(text: "⟺", kind: .operator_),
    "iff": .init(text: "⟺", kind: .operator_),
    "implies": .init(text: "⟹", kind: .operator_),
    "impliedby": .init(text: "⟸", kind: .operator_),
    "hookrightarrow": .init(text: "↪", kind: .operator_),
    "hookleftarrow": .init(text: "↩", kind: .operator_),
    "rightharpoonup": .init(text: "⇀", kind: .operator_),
    "rightharpoondown": .init(text: "⇁", kind: .operator_),
    "leftharpoonup": .init(text: "↼", kind: .operator_),
    "leftharpoondown": .init(text: "↽", kind: .operator_),
    "rightleftharpoons": .init(text: "⇌", kind: .operator_),
    "leftrightharpoons": .init(text: "⇋", kind: .operator_),
    "uparrow": .init(text: "↑", kind: .operator_),
    "downarrow": .init(text: "↓", kind: .operator_),
    "updownarrow": .init(text: "↕", kind: .operator_),
    "Uparrow": .init(text: "⇑", kind: .operator_),
    "Downarrow": .init(text: "⇓", kind: .operator_),
    "Updownarrow": .init(text: "⇕", kind: .operator_),
    "nearrow": .init(text: "↗", kind: .operator_),
    "searrow": .init(text: "↘", kind: .operator_),
    "swarrow": .init(text: "↙", kind: .operator_),
    "nwarrow": .init(text: "↖", kind: .operator_),
    "leadsto": .init(text: "⇝", kind: .operator_),
    "rightsquigarrow": .init(text: "⇝", kind: .operator_),
    "twoheadrightarrow": .init(text: "↠", kind: .operator_),
    "twoheadleftarrow": .init(text: "↞", kind: .operator_),
    "rightarrowtail": .init(text: "↣", kind: .operator_),
    "leftarrowtail": .init(text: "↢", kind: .operator_),
    "nrightarrow": .init(text: "↛", kind: .operator_),
    "nleftarrow": .init(text: "↚", kind: .operator_),
    "nRightarrow": .init(text: "⇏", kind: .operator_),
    "nLeftarrow": .init(text: "⇍", kind: .operator_),
    "nLeftrightarrow": .init(text: "⇎", kind: .operator_),
    "circlearrowleft": .init(text: "↺", kind: .operator_),
    "circlearrowright": .init(text: "↻", kind: .operator_),

    // Logic, geometry, and miscellaneous
    "forall": .init(text: "∀", kind: .operator_),
    "exists": .init(text: "∃", kind: .operator_),
    "nexists": .init(text: "∄", kind: .operator_),
    "neg": .init(text: "¬", kind: .operator_),
    "lnot": .init(text: "¬", kind: .operator_),
    "land": .init(text: "∧", kind: .operator_),
    "wedge": .init(text: "∧", kind: .operator_),
    "lor": .init(text: "∨", kind: .operator_),
    "vee": .init(text: "∨", kind: .operator_),
    "top": .init(text: "⊤", kind: .operator_),
    "bot": .init(text: "⊥", kind: .operator_),
    "angle": .init(text: "∠", kind: .operator_),
    "measuredangle": .init(text: "∡", kind: .operator_),
    "sphericalangle": .init(text: "∢", kind: .operator_),
    "triangle": .init(text: "△", kind: .operator_),
    "square": .init(text: "□", kind: .operator_),
    "Box": .init(text: "□", kind: .operator_),
    "blacksquare": .init(text: "■", kind: .operator_),
    "diamond": .init(text: "⋄", kind: .operator_),
    "Diamond": .init(text: "◇", kind: .operator_),
    "lozenge": .init(text: "◊", kind: .operator_),
    "blacklozenge": .init(text: "◆", kind: .operator_),
    "prime": .init(text: "′", kind: .operator_),
    "backprime": .init(text: "‵", kind: .operator_),
    "dagger": .init(text: "†", kind: .operator_),
    "ddagger": .init(text: "‡", kind: .operator_),
    "dots": .init(text: "…", kind: .operator_),
    "ldots": .init(text: "…", kind: .operator_),
    "cdots": .init(text: "⋯", kind: .operator_),
    "vdots": .init(text: "⋮", kind: .operator_),
    "ddots": .init(text: "⋱", kind: .operator_),
    "colon": .init(text: ":", kind: .operator_),
    "therefore": .init(text: "∴", kind: .operator_),
    "because": .init(text: "∵", kind: .operator_),
    "checkmark": .init(text: "✓", kind: .operator_),
    "clubsuit": .init(text: "♣", kind: .operator_),
    "diamondsuit": .init(text: "♢", kind: .operator_),
    "heartsuit": .init(text: "♡", kind: .operator_),
    "spadesuit": .init(text: "♠", kind: .operator_),
    "flat": .init(text: "♭", kind: .operator_),
    "natural": .init(text: "♮", kind: .operator_),
    "sharp": .init(text: "♯", kind: .operator_),
    "surd": .init(text: "√", kind: .operator_),
    "S": .init(text: "§", kind: .operator_),
    "P": .init(text: "¶", kind: .operator_),
    "copyright": .init(text: "©", kind: .operator_),
    "pounds": .init(text: "£", kind: .operator_),
    "yen": .init(text: "¥", kind: .operator_),
    "degree": .init(text: "°", kind: .operator_),
    "backslash": .init(text: "\\", kind: .operator_),
    "slash": .init(text: "/", kind: .operator_),

    // Escaped punctuation and delimiter symbols
    "{": .init(text: "{", kind: .fence(form: "prefix")),
    "}": .init(text: "}", kind: .fence(form: "postfix")),
    "lbrace": .init(text: "{", kind: .fence(form: "prefix")),
    "rbrace": .init(text: "}", kind: .fence(form: "postfix")),
    "lbrack": .init(text: "[", kind: .fence(form: "prefix")),
    "rbrack": .init(text: "]", kind: .fence(form: "postfix")),
    "%": .init(text: "%", kind: .operator_),
    "$": .init(text: "$", kind: .operator_),
    "&": .init(text: "&", kind: .operator_),
    "#": .init(text: "#", kind: .operator_),
    "_": .init(text: "_", kind: .operator_),
    "|": .init(text: "‖", kind: .fence(form: nil)),
    "vert": .init(text: "|", kind: .fence(form: nil)),
    "Vert": .init(text: "‖", kind: .fence(form: nil)),
    "lvert": .init(text: "|", kind: .fence(form: "prefix")),
    "rvert": .init(text: "|", kind: .fence(form: "postfix")),
    "lVert": .init(text: "‖", kind: .fence(form: "prefix")),
    "rVert": .init(text: "‖", kind: .fence(form: "postfix")),
    "langle": .init(text: "⟨", kind: .fence(form: "prefix")),
    "rangle": .init(text: "⟩", kind: .fence(form: "postfix")),
    "lfloor": .init(text: "⌊", kind: .fence(form: "prefix")),
    "rfloor": .init(text: "⌋", kind: .fence(form: "postfix")),
    "lceil": .init(text: "⌈", kind: .fence(form: "prefix")),
    "rceil": .init(text: "⌉", kind: .fence(form: "postfix")),
    "ulcorner": .init(text: "┌", kind: .fence(form: "prefix")),
    "urcorner": .init(text: "┐", kind: .fence(form: "postfix")),
    "llcorner": .init(text: "└", kind: .fence(form: "prefix")),
    "lrcorner": .init(text: "┘", kind: .fence(form: "postfix")),

    // Big operators
    "sum": .init(text: "∑", kind: .bigOperator(movableLimits: true)),
    "prod": .init(text: "∏", kind: .bigOperator(movableLimits: true)),
    "coprod": .init(text: "∐", kind: .bigOperator(movableLimits: true)),
    "bigcup": .init(text: "⋃", kind: .bigOperator(movableLimits: true)),
    "bigcap": .init(text: "⋂", kind: .bigOperator(movableLimits: true)),
    "bigsqcup": .init(text: "⨆", kind: .bigOperator(movableLimits: true)),
    "bigvee": .init(text: "⋁", kind: .bigOperator(movableLimits: true)),
    "bigwedge": .init(text: "⋀", kind: .bigOperator(movableLimits: true)),
    "bigoplus": .init(text: "⨁", kind: .bigOperator(movableLimits: true)),
    "bigotimes": .init(text: "⨂", kind: .bigOperator(movableLimits: true)),
    "bigodot": .init(text: "⨀", kind: .bigOperator(movableLimits: true)),
    "biguplus": .init(text: "⨄", kind: .bigOperator(movableLimits: true)),
    "int": .init(text: "∫", kind: .bigOperator(movableLimits: false)),
    "intop": .init(text: "∫", kind: .bigOperator(movableLimits: true)),
    "smallint": .init(text: "∫", kind: .bigOperator(movableLimits: false)),
    "iint": .init(text: "∬", kind: .bigOperator(movableLimits: false)),
    "iiint": .init(text: "∭", kind: .bigOperator(movableLimits: false)),
    "iiiint": .init(text: "⨌", kind: .bigOperator(movableLimits: false)),
    "oint": .init(text: "∮", kind: .bigOperator(movableLimits: false)),
    "oiint": .init(text: "∯", kind: .bigOperator(movableLimits: false)),
    "oiiint": .init(text: "∰", kind: .bigOperator(movableLimits: false)),
  ]

  /// Direct Unicode big operators mapped to the same metadata as their TeX commands.
  static let directUnicodeBigOperators: [Unicode.Scalar: TeXSymbolInfo] = [
    "∑": .init(text: "∑", kind: .bigOperator(movableLimits: true)),
    "∏": .init(text: "∏", kind: .bigOperator(movableLimits: true)),
    "∐": .init(text: "∐", kind: .bigOperator(movableLimits: true)),
    "⋃": .init(text: "⋃", kind: .bigOperator(movableLimits: true)),
    "⋂": .init(text: "⋂", kind: .bigOperator(movableLimits: true)),
    "⨆": .init(text: "⨆", kind: .bigOperator(movableLimits: true)),
    "⋁": .init(text: "⋁", kind: .bigOperator(movableLimits: true)),
    "⋀": .init(text: "⋀", kind: .bigOperator(movableLimits: true)),
    "⨁": .init(text: "⨁", kind: .bigOperator(movableLimits: true)),
    "⨂": .init(text: "⨂", kind: .bigOperator(movableLimits: true)),
    "⨀": .init(text: "⨀", kind: .bigOperator(movableLimits: true)),
    "⨄": .init(text: "⨄", kind: .bigOperator(movableLimits: true)),
    "∫": .init(text: "∫", kind: .bigOperator(movableLimits: false)),
    "∬": .init(text: "∬", kind: .bigOperator(movableLimits: false)),
    "∭": .init(text: "∭", kind: .bigOperator(movableLimits: false)),
    "⨌": .init(text: "⨌", kind: .bigOperator(movableLimits: false)),
    "∮": .init(text: "∮", kind: .bigOperator(movableLimits: false)),
    "∯": .init(text: "∯", kind: .bigOperator(movableLimits: false)),
    "∰": .init(text: "∰", kind: .bigOperator(movableLimits: false)),
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Bin`.
  static let binaryOperatorGlyphs: Set<String> = [
    "+", "−", "∗", "±", "∓", "×", "÷", "⋅", "⋆", "∘", "∙",
    "⊕", "⊖", "⊗", "⊘", "⊙", "⨿", "≀", "⊎", "⊓", "⊔",
    "∪", "∩", "∖", "◯", "◁", "▷", "△", "▽", "⋉", "⋊",
    "⋈", "⊺", "⊻", "⊼", "⊞", "⊟", "⊠", "⊡", "∧", "∨",
    "⋄", "†", "‡", "mod",
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Rel`.
  static let relationalOperatorGlyphs: Set<String> = [
    "=", "<", ">", ":",
    "≤", "≥", "⩽", "⩾", "≠", "≡", "≢", "≈", "≅", "≇",
    "∼", "≁", "≃", "∝", "≪", "≫", "⋘", "⋙", "≮", "≯",
    "≰", "≱", "≺", "≻", "⪯", "⪰", "⊂", "⊃", "⊆", "⊇",
    "⊈", "⊉", "⊊", "⊋", "⊏", "⊐", "⊑", "⊒", "∈", "∋",
    "∉", "⊢", "⊣", "⊨", "⊩", "⊬", "⊭", "⊥", "∥", "∣",
    "∤", "≍", "≐", "≜", "≔", "≕", "⌣", "⌢", "≬", "⋔",
    "→", "←", "↔", "⇒", "⇐", "⇔", "↦", "⟼", "⟶", "⟵",
    "⟷", "⟹", "⟸", "⟺", "↪", "↩", "⇀", "⇁", "↼", "↽",
    "⇌", "⇋", "↑", "↓", "↕", "⇑", "⇓", "⇕", "↗", "↘",
    "↙", "↖", "⇝", "↠", "↞", "↣", "↢", "↛", "↚", "⇏",
    "⇍", "⇎", "↺", "↻",
    "≉", "≄", "∌", "⊄", "⊅", "⊀", "⊁", "⋠", "⋡", "∦", "⊮", "↮",
  ]

  /// Operator glyphs whose intrinsic TeX atom class is `Punct`.
  static let punctuationOperatorGlyphs: Set<String> = [
    ",", ";",
  ]

  /// Named functions: maps TeX command name to `(displayText, movableLimits)`.
  static let namedFunctions: [String: (text: String, movableLimits: Bool)] = [
    "sin": ("sin", false),
    "cos": ("cos", false),
    "tan": ("tan", false),
    "cot": ("cot", false),
    "sec": ("sec", false),
    "csc": ("csc", false),
    "arcsin": ("arcsin", false),
    "arccos": ("arccos", false),
    "arctan": ("arctan", false),
    "sinh": ("sinh", false),
    "cosh": ("cosh", false),
    "tanh": ("tanh", false),
    "coth": ("coth", false),
    "exp": ("exp", false),
    "log": ("log", false),
    "ln": ("ln", false),
    "lg": ("lg", false),
    "det": ("det", true),
    "dim": ("dim", false),
    "gcd": ("gcd", true),
    "hom": ("hom", false),
    "inf": ("inf", true),
    "ker": ("ker", false),
    "lim": ("lim", true),
    "liminf": ("lim inf", true),
    "limsup": ("lim sup", true),
    "max": ("max", true),
    "min": ("min", true),
    "Pr": ("Pr", true),
    "sup": ("sup", true),
    "arg": ("arg", false),
    "deg": ("deg", false),
  ]

  static let accents: [String: TeXAccentInfo] = [
    "hat": .init(symbol: "ˆ", stretchy: false, under: false),
    "widehat": .init(symbol: "^", stretchy: true, under: false),
    "check": .init(symbol: "ˇ", stretchy: false, under: false),
    "tilde": .init(symbol: "˜", stretchy: false, under: false),
    "widetilde": .init(symbol: "~", stretchy: true, under: false),
    "acute": .init(symbol: "´", stretchy: false, under: false),
    "grave": .init(symbol: "`", stretchy: false, under: false),
    "dot": .init(symbol: "˙", stretchy: false, under: false),
    "ddot": .init(symbol: "¨", stretchy: false, under: false),
    "dddot": .init(symbol: "⃛", stretchy: false, under: false),
    "breve": .init(symbol: "˘", stretchy: false, under: false),
    "bar": .init(symbol: "¯", stretchy: false, under: false),
    "overline": .init(symbol: "‾", stretchy: true, under: false),
    "underline": .init(symbol: "_", stretchy: true, under: true),
    "vec": .init(symbol: "→", stretchy: false, under: false),
    "overrightarrow": .init(symbol: "→", stretchy: true, under: false),
    "overleftarrow": .init(symbol: "←", stretchy: true, under: false),
    "overbrace": .init(symbol: "⏞", stretchy: true, under: false),
    "underbrace": .init(symbol: "⏟", stretchy: true, under: true),
  ]

  static let spacingCommands: [String: String] = [
    ",": "0.1667em",
    "thinspace": "0.1667em",
    ":": "0.2222em",
    ">": "0.2222em",
    "medspace": "0.2222em",
    ";": "0.2778em",
    "thickspace": "0.2778em",
    "!": "-0.1667em",
    "negthinspace": "-0.1667em",
    "negmedspace": "-0.2222em",
    "negthickspace": "-0.2778em",
    " ": "0.25em",
    "enspace": "0.5em",
    "quad": "1em",
    "qquad": "2em",
  ]

  static let sizeCommands: [String: TeXSizeInfo] = [
    "big": .init(em: "1.2em", form: nil, fence: false),
    "bigl": .init(em: "1.2em", form: "prefix", fence: true),
    "bigr": .init(em: "1.2em", form: "postfix", fence: true),
    "bigm": .init(em: "1.2em", form: "infix", fence: false),
    "Big": .init(em: "1.8em", form: nil, fence: false),
    "Bigl": .init(em: "1.8em", form: "prefix", fence: true),
    "Bigr": .init(em: "1.8em", form: "postfix", fence: true),
    "Bigm": .init(em: "1.8em", form: "infix", fence: false),
    "bigg": .init(em: "2.4em", form: nil, fence: false),
    "biggl": .init(em: "2.4em", form: "prefix", fence: true),
    "biggr": .init(em: "2.4em", form: "postfix", fence: true),
    "biggm": .init(em: "2.4em", form: "infix", fence: false),
    "Bigg": .init(em: "3em", form: nil, fence: false),
    "Biggl": .init(em: "3em", form: "prefix", fence: true),
    "Biggr": .init(em: "3em", form: "postfix", fence: true),
    "Biggm": .init(em: "3em", form: "infix", fence: false),
  ]

  /// Valid delimiter control sequence names mapped to their Unicode glyph.
  static let controlDelimiters: [String: String] = [
    "{": "{",
    "}": "}",
    "lbrace": "{",
    "rbrace": "}",
    "lbrack": "[",
    "rbrack": "]",
    "|": "‖",
    "vert": "|",
    "Vert": "‖",
    "lvert": "|",
    "rvert": "|",
    "lVert": "‖",
    "rVert": "‖",
    "langle": "⟨",
    "rangle": "⟩",
    "lfloor": "⌊",
    "rfloor": "⌋",
    "lceil": "⌈",
    "rceil": "⌉",
    "backslash": "\\",
    "uparrow": "↑",
    "downarrow": "↓",
    "updownarrow": "↕",
    "Uparrow": "⇑",
    "Downarrow": "⇓",
    "Updownarrow": "⇕",
  ]

  /// Valid single-character delimiter symbols.
  static let charDelimiters: [Unicode.Scalar: String] = [
    "(": "(",
    ")": ")",
    "[": "[",
    "]": "]",
    "|": "|",
    "/": "/",
    "<": "⟨",
    ">": "⟩",
  ]

  static let notNegations: [String: String] = [
    "=": "≠",
    "<": "≮",
    ">": "≯",
    "≤": "≰",
    "≥": "≱",
    "≡": "≢",
    "≈": "≉",
    "∼": "≁",
    "≃": "≄",
    "≅": "≇",
    "∈": "∉",
    "∋": "∌",
    "⊂": "⊄",
    "⊃": "⊅",
    "⊆": "⊈",
    "⊇": "⊉",
    "≺": "⊀",
    "≻": "⊁",
    "⪯": "⋠",
    "⪰": "⋡",
    "∣": "∤",
    "∥": "∦",
    "⊢": "⊬",
    "⊨": "⊭",
    "→": "↛",
    "←": "↚",
    "↔": "↮",
    "⇒": "⇏",
    "⇐": "⇍",
    "⇔": "⇎",
    "∃": "∄",
  ]

  /// Strict CSS color allowlist (named colors + `#RGB` / `#RRGGBB` hex only).
  static let namedColors: Set<String> = [
    "aqua", "beige", "black", "blue", "brown", "chocolate", "coral", "crimson",
    "currentcolor", "cyan", "darkblue", "darkgray", "darkgreen", "darkgrey",
    "darkred", "fuchsia", "gold", "gray", "green", "grey", "indigo", "ivory",
    "khaki", "lavender", "lightblue", "lightgray", "lightgreen", "lightgrey",
    "lime", "magenta", "maroon", "navy", "olive", "orange", "orchid", "pink",
    "plum", "purple", "red", "salmon", "sienna", "silver", "tan", "teal",
    "transparent", "turquoise", "violet", "white", "yellow",
  ]

  static func validateColor(_ raw: String) throws -> String {
    let trimmed = trimASCIIWhitespace(raw)
    guard !trimmed.isEmpty, trimmed.utf8.count <= 32 else {
      throw TeXError.invalidColor(raw)
    }
    let lowered = asciiLowercased(trimmed)
    if lowered.hasPrefix("#") {
      let hex = lowered.dropFirst()
      guard hex.count == 3 || hex.count == 6 else {
        throw TeXError.invalidColor(raw)
      }
      for byte in hex.utf8 {
        let isHex = (byte >= 0x30 && byte <= 0x39) || (byte >= 0x61 && byte <= 0x66)
        guard isHex else {
          throw TeXError.invalidColor(raw)
        }
      }
      return lowered
    }
    if namedColors.contains(lowered) {
      return lowered == "currentcolor" ? "currentColor" : lowered
    }
    throw TeXError.invalidColor(raw)
  }

  /// Parses a TeX length (e.g. `1.5em`, `-10pt`, `18mu`), converts to `em`,
  /// rejects non-finite or malformed strings, and clamps symmetrically to `±maxAbsEm`.
  static func parseDimension(
    _ raw: String,
    allowNegative: Bool = true,
    maxAbsEm: Double = 20.0
  ) throws -> Double {
    let trimmed = trimASCIIWhitespace(raw)
    guard !trimmed.isEmpty, trimmed.utf8.count <= 48 else {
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
    let unit = String(decoding: [u0, u1], as: UTF8.self)

    let factor: Double
    switch unit {
    case "em": factor = 1.0
    case "ex": factor = 0.431
    case "pt": factor = 0.1
    case "pc": factor = 1.2
    case "in": factor = 7.227
    case "cm": factor = 7.227 / 2.54
    case "mm": factor = 7.227 / 25.4
    case "px": factor = 0.075
    case "mu": factor = 1.0 / 18.0
    case "bp": factor = 7.227 / 72.0
    case "sp": factor = 0.1 / 65_536.0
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
    let roundedScaled = (value * 10_000.0).rounded()
    if roundedScaled == 0 {
      return "0em"
    }
    let negative = roundedScaled < 0
    let absInt = UInt64(negative ? -roundedScaled : roundedScaled)
    let whole = absInt / 10_000
    var frac = absInt % 10_000

    var out = negative ? "-" : ""
    out += String(whole)
    if frac != 0 {
      var digits = 4
      while frac % 10 == 0 {
        frac /= 10
        digits -= 1
      }
      let fracStr = String(frac)
      out += "."
      if fracStr.count < digits {
        out += String(repeating: "0", count: digits - fracStr.count)
      }
      out += fracStr
    }
    out += "em"
    return out
  }

  /// Maps a Latin, Greek, or digit scalar into the corresponding Unicode
  /// Mathematical Alphanumeric Symbol (or Letterlike Symbol exception) for
  /// MathML Core compliance, since `mathvariant` values other than `normal`
  /// are deprecated in MathML Core.
  static func mapMathFont(_ scalar: Unicode.Scalar, font: TeXMathFont) -> Unicode.Scalar? {
    let v = scalar.value
    switch font {
    case .roman:
      return nil

    case .bold:
      if v >= 0x41 && v <= 0x5A { return Unicode.Scalar(0x1D400 + (v - 0x41)) }
      if v >= 0x61 && v <= 0x7A { return Unicode.Scalar(0x1D41A + (v - 0x61)) }
      if v >= 0x30 && v <= 0x39 { return Unicode.Scalar(0x1D7CE + (v - 0x30)) }
      return mapGreek(v, upper1: 0x1D6A8, thetaSymbol: 0x1D6B9, upper2: 0x1D6BA, nabla: 0x1D6C1, lower: 0x1D6C2)

    case .italic:
      if v >= 0x41 && v <= 0x5A { return Unicode.Scalar(0x1D434 + (v - 0x41)) }
      if v == 0x68 { return Unicode.Scalar(0x210E) } // ℎ
      if v >= 0x61 && v <= 0x7A { return Unicode.Scalar(0x1D44E + (v - 0x61)) }
      return mapGreek(v, upper1: 0x1D6E2, thetaSymbol: 0x1D6F3, upper2: 0x1D6F4, nabla: 0x1D6FB, lower: 0x1D6FC)

    case .boldItalic:
      if v >= 0x41 && v <= 0x5A { return Unicode.Scalar(0x1D468 + (v - 0x41)) }
      if v >= 0x61 && v <= 0x7A { return Unicode.Scalar(0x1D482 + (v - 0x61)) }
      if v >= 0x30 && v <= 0x39 { return Unicode.Scalar(0x1D7CE + (v - 0x30)) }
      return mapGreek(v, upper1: 0x1D71C, thetaSymbol: 0x1D72D, upper2: 0x1D72E, nabla: 0x1D735, lower: 0x1D736)

    case .calligraphic, .script:
      switch v {
      case 0x42: return Unicode.Scalar(0x212C) // ℬ
      case 0x45: return Unicode.Scalar(0x2130) // ℰ
      case 0x46: return Unicode.Scalar(0x2131) // ℱ
      case 0x48: return Unicode.Scalar(0x210B) // ℋ
      case 0x49: return Unicode.Scalar(0x2110) // ℐ
      case 0x4C: return Unicode.Scalar(0x2112) // ℒ
      case 0x4D: return Unicode.Scalar(0x2133) // ℳ
      case 0x52: return Unicode.Scalar(0x211B) // ℛ
      case 0x65: return Unicode.Scalar(0x212F) // ℯ
      case 0x67: return Unicode.Scalar(0x210A) // ℊ
      case 0x6F: return Unicode.Scalar(0x2134) // ℴ
      case 0x41...0x5A: return Unicode.Scalar(0x1D49C + (v - 0x41))
      case 0x61...0x7A: return Unicode.Scalar(0x1D4B6 + (v - 0x61))
      default: return nil
      }

    case .fraktur:
      switch v {
      case 0x43: return Unicode.Scalar(0x212D) // ℭ
      case 0x48: return Unicode.Scalar(0x210C) // ℌ
      case 0x49: return Unicode.Scalar(0x2111) // ℑ
      case 0x52: return Unicode.Scalar(0x211C) // ℜ
      case 0x5A: return Unicode.Scalar(0x2128) // ℨ
      case 0x41...0x5A: return Unicode.Scalar(0x1D504 + (v - 0x41))
      case 0x61...0x7A: return Unicode.Scalar(0x1D51E + (v - 0x61))
      default: return nil
      }

    case .doubleStruck:
      switch v {
      case 0x43: return Unicode.Scalar(0x2102) // ℂ
      case 0x48: return Unicode.Scalar(0x210D) // ℍ
      case 0x4E: return Unicode.Scalar(0x2115) // ℕ
      case 0x50: return Unicode.Scalar(0x2119) // ℙ
      case 0x51: return Unicode.Scalar(0x211A) // ℚ
      case 0x52: return Unicode.Scalar(0x211D) // ℝ
      case 0x5A: return Unicode.Scalar(0x2124) // ℤ
      case 0x41...0x5A: return Unicode.Scalar(0x1D538 + (v - 0x41))
      case 0x61...0x7A: return Unicode.Scalar(0x1D552 + (v - 0x61))
      case 0x30...0x39: return Unicode.Scalar(0x1D7D8 + (v - 0x30))
      default: return nil
      }

    case .sansSerif:
      if v >= 0x41 && v <= 0x5A { return Unicode.Scalar(0x1D5A0 + (v - 0x41)) }
      if v >= 0x61 && v <= 0x7A { return Unicode.Scalar(0x1D5BA + (v - 0x61)) }
      if v >= 0x30 && v <= 0x39 { return Unicode.Scalar(0x1D7E2 + (v - 0x30)) }
      return nil

    case .monospace:
      if v >= 0x41 && v <= 0x5A { return Unicode.Scalar(0x1D670 + (v - 0x41)) }
      if v >= 0x61 && v <= 0x7A { return Unicode.Scalar(0x1D68A + (v - 0x61)) }
      if v >= 0x30 && v <= 0x39 { return Unicode.Scalar(0x1D7F6 + (v - 0x30)) }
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
  ) -> Unicode.Scalar? {
    switch v {
    case 0x0391...0x03A1: return Unicode.Scalar(upper1 + (v - 0x0391))
    case 0x03F4: return Unicode.Scalar(thetaSymbol)
    case 0x03A3...0x03A9: return Unicode.Scalar(upper2 + (v - 0x03A3))
    case 0x2207: return Unicode.Scalar(nabla)
    case 0x03B1...0x03C9: return Unicode.Scalar(lower + (v - 0x03B1))
    case 0x2202: return Unicode.Scalar(lower + 25) // ∂
    case 0x03F5: return Unicode.Scalar(lower + 26) // ϵ
    case 0x03D1: return Unicode.Scalar(lower + 27) // ϑ
    case 0x03F0: return Unicode.Scalar(lower + 28) // ϰ
    case 0x03D5: return Unicode.Scalar(lower + 29) // ϕ
    case 0x03F1: return Unicode.Scalar(lower + 30) // ϱ
    case 0x03D6: return Unicode.Scalar(lower + 31) // ϖ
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
