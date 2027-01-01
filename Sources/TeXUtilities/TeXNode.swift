internal enum TeXMathStyle: Equatable, Sendable {
  case display
  case text
  case script
  case scriptScript
}

internal enum TeXLimitsMode: Equatable, Sendable {
  case `default`
  case limits
  case noLimits
}

internal enum TeXInfixKind: Equatable, Sendable {
  case over
  case atop
  case choose
  case brace
  case brack
}

internal enum TeXFractionStyle: Equatable, Sendable {
  case normal
  case display
  case text
  case continued(TeXColumnAlign)
}

internal enum TeXAtomClass: String, Equatable, Sendable {
  case ord = "mathord"
  case op = "mathop"
  case bin = "mathbin"
  case rel = "mathrel"
  case open = "mathopen"
  case close = "mathclose"
  case punct = "mathpunct"
  case inner = "mathinner"
}

internal enum TeXCancelKind: Equatable, Sendable {
  case up
  case down
  case cross
}

internal enum TeXPhantomKind: Equatable, Sendable {
  case both
  case horizontal
  case vertical
}

internal enum TeXColumnAlign: String, Equatable, Sendable {
  case left = "left"
  case center = "center"
  case right = "right"
}

internal enum TeXLineStyle: String, Equatable, Sendable {
  case none = "none"
  case solid = "solid"
  case dashed = "dashed"
}

internal enum TeXRowTag: Equatable, Sendable {
  case none
  case auto
  case explicit(String, parenthesized: Bool)
  case suppressed
}

internal struct TeXTableRow: Equatable, Sendable {
  var cells: [TeXNode]
  var spacingAfterEm: Double?
  var tag: TeXRowTag
  var hlineAfter: TeXLineStyle
}

internal enum TeXEnvironmentKind: Equatable, Sendable {
  case matrix(open: String?, close: String?, small: Bool)
  case cases(display: Bool, right: Bool)
  case aligned(numbered: Bool)
  case gathered(numbered: Bool)
  case equation(numbered: Bool)
  case array(
    alignments: [TeXColumnAlign],
    columnLines: [TeXLineStyle],
    leftBorder: TeXLineStyle,
    rightBorder: TeXLineStyle,
    topBorder: TeXLineStyle,
    bottomBorder: TeXLineStyle
  )
  case subarray(alignment: TeXColumnAlign)
}

internal struct TeXDelimitedSegment: Equatable, Sendable {
  let middle: String?
  let content: [TeXNode]
}

internal indirect enum TeXNode: Equatable, Sendable {
  case empty
  case row([TeXNode])
  case group(TeXNode)
  case identifier(String, upright: Bool)
  case number(String)
  case operator_(
    String,
    stretchy: Bool?,
    fence: Bool?,
    form: String?,
    largeOp: Bool,
    movableLimits: Bool?,
    minSize: String?,
    maxSize: String?,
    symmetric: Bool?
  )
  case namedFunction(String, movableLimits: Bool)
  case text(String, style: TeXTextStyle)
  case space(widthEm: String)
  case strut
  case fraction(
    numerator: TeXNode,
    denominator: TeXNode,
    lineThickness: String?,
    style: TeXFractionStyle,
    open: String?,
    close: String?
  )
  case sqrt(radicand: TeXNode, index: TeXNode?)
  case scripts(base: TeXNode, sub: TeXNode?, sup: TeXNode?, limits: TeXLimitsMode)
  case accent(base: TeXNode, symbol: String, stretchy: Bool, under: Bool)
  case overUnder(base: TeXNode, over: TeXNode?, under: TeXNode?)
  case delimited(open: String, segments: [TeXDelimitedSegment], close: String)
  case mathFont(TeXMathFont, TeXNode)
  case mathStyle(TeXMathStyle, TeXNode)
  case color(String, TeXNode)
  case phantom(TeXPhantomKind, TeXNode)
  case boxed(TeXNode)
  case cancel(TeXCancelKind, TeXNode)
  case raiseBox(voffsetEm: String, TeXNode)
  case rule(raiseEm: Double?, widthEm: Double, heightEm: Double)
  case substack([TeXTableRow])
  case table(kind: TeXEnvironmentKind, rows: [TeXTableRow])
  case taggedEquation(content: TeXNode, tag: String, parenthesized: Bool)
  case pmod(TeXNode)
  case mod
  case mathClass(TeXAtomClass, TeXNode)

  static func makeRow(_ nodes: [TeXNode]) -> TeXNode {
    if nodes.isEmpty { return .empty }
    if nodes.count == 1 { return nodes[0] }
    return .row(nodes)
  }

  /// Whether this node is an operator-class atom that accepts `\limits` / `\nolimits`.
  var isOperatorAtom: Bool {
    switch self {
    case .operator_(_, _, _, _, let largeOp, _, _, _, _):
      return largeOp
    case .namedFunction:
      return true
    case .mathClass(let cls, _):
      return cls == .op
    case .mathFont(_, let inner):
      return inner.isOperatorAtom
    default:
      return false
    }
  }

  /// Whether this node naturally supports above/below limits in display style.
  var hasMovableLimits: Bool {
    switch self {
    case .operator_(_, _, _, _, let largeOp, let movableLimits, _, _, _):
      return largeOp && (movableLimits == true)
    case .namedFunction(_, let movableLimits):
      return movableLimits
    case .mathClass(let cls, _):
      return cls == .op
    case .mathFont(_, let inner):
      return inner.hasMovableLimits
    default:
      return false
    }
  }

  var isOverOrUnderBrace: Bool {
    if case .accent(_, let symbol, _, _) = self {
      return symbol == "⏞" || symbol == "⏟"
    }
    return false
  }
}
