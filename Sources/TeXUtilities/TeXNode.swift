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

internal enum TeXOperatorForm: Equatable, Sendable {
  case prefix
  case infix
  case postfix

  var rawName: String {
    switch self {
    case .prefix: return "prefix"
    case .infix: return "infix"
    case .postfix: return "postfix"
    }
  }
}

internal enum TeXAtomClass: Equatable, Sendable {
  case ord
  case op
  case bin
  case rel
  case open
  case close
  case punct
  case inner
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

internal enum TeXColumnAlign: Equatable, Sendable {
  case left
  case center
  case right

  var rawName: String {
    switch self {
    case .left: return "left"
    case .center: return "center"
    case .right: return "right"
    }
  }
}

internal enum TeXLineStyle: Equatable, Sendable {
  case none
  case solid
  case dashed

  var rawName: String {
    switch self {
    case .none: return "none"
    case .solid: return "solid"
    case .dashed: return "dashed"
    }
  }
}

internal enum TeXRowTag: Equatable, Sendable {
  case none
  case auto
  case explicit(String, parenthesized: Bool)
  case suppressed

  var isNone: Bool {
    if case .none = self { return true }
    return false
  }

  static func == (lhs: TeXRowTag, rhs: TeXRowTag) -> Bool {
    switch (lhs, rhs) {
    case (.none, .none), (.auto, .auto), (.suppressed, .suppressed):
      return true
    case (.explicit(let a, let pa), .explicit(let b, let pb)):
      return pa == pb && utf8Equals(a, b)
    default:
      return false
    }
  }
}

internal struct TeXTableRow: Equatable, Sendable {
  var cells: [TeXNode]
  var spacingAfterEm: Double?
  var tag: TeXRowTag
  var hlineAfter: TeXLineStyle

  static func == (lhs: TeXTableRow, rhs: TeXTableRow) -> Bool {
    lhs.cells == rhs.cells
      && lhs.spacingAfterEm == rhs.spacingAfterEm
      && lhs.tag == rhs.tag
      && lhs.hlineAfter == rhs.hlineAfter
  }
}

internal enum TeXEnvironmentKind: Equatable, Sendable {
  case matrix(open: String?, close: String?, small: Bool)
  case cases(display: Bool, right: Bool)
  case aligned(numbered: Bool, blockEquation: Bool)
  case gathered(numbered: Bool, blockEquation: Bool)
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

  static func == (lhs: TeXEnvironmentKind, rhs: TeXEnvironmentKind) -> Bool {
    switch (lhs, rhs) {
    case (.matrix(let oa, let ca, let sa), .matrix(let ob, let cb, let sb)):
      return sa == sb && utf8OptionalEquals(oa, ob) && utf8OptionalEquals(ca, cb)
    case (.cases(let da, let ra), .cases(let db, let rb)):
      return da == db && ra == rb
    case (.aligned(let na, let ba), .aligned(let nb, let bb)):
      return na == nb && ba == bb
    case (.gathered(let na, let ba), .gathered(let nb, let bb)):
      return na == nb && ba == bb
    case (.equation(let na), .equation(let nb)):
      return na == nb
    case (
      .array(let aa, let cla, let la, let ra, let ta, let ba),
      .array(let ab, let clb, let lb, let rb, let tb, let bb)
    ):
      return aa == ab && cla == clb && la == lb && ra == rb && ta == tb && ba == bb
    case (.subarray(let aa), .subarray(let ab)):
      return aa == ab
    default:
      return false
    }
  }
}

internal struct TeXDelimitedSegment: Equatable, Sendable {
  let middle: String?
  let content: [TeXNode]

  static func == (lhs: TeXDelimitedSegment, rhs: TeXDelimitedSegment) -> Bool {
    utf8OptionalEquals(lhs.middle, rhs.middle) && lhs.content == rhs.content
  }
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
    form: TeXOperatorForm?,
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

  static func == (lhs: TeXNode, rhs: TeXNode) -> Bool {
    switch (lhs, rhs) {
    case (.empty, .empty), (.strut, .strut), (.mod, .mod):
      return true
    case (.row(let a), .row(let b)):
      return a == b
    case (.group(let a), .group(let b)):
      return a == b
    case (.identifier(let ta, let ua), .identifier(let tb, let ub)):
      return ua == ub && utf8Equals(ta, tb)
    case (.number(let a), .number(let b)):
      return utf8Equals(a, b)
    case (
      .operator_(let ta, let sa, let fa, let foa, let loa, let mla, let mina, let maxa, let syma),
      .operator_(let tb, let sb, let fb, let fob, let lob, let mlb, let minb, let maxb, let symb)
    ):
      return sa == sb && fa == fb && foa == fob && loa == lob && mla == mlb && syma == symb
        && utf8Equals(ta, tb)
        && utf8OptionalEquals(mina, minb)
        && utf8OptionalEquals(maxa, maxb)
    case (.namedFunction(let ta, let ma), .namedFunction(let tb, let mb)):
      return ma == mb && utf8Equals(ta, tb)
    case (.text(let ta, let sa), .text(let tb, let sb)):
      return sa == sb && utf8Equals(ta, tb)
    case (.space(let a), .space(let b)):
      return utf8Equals(a, b)
    case (
      .fraction(let na, let da, let lta, let sa, let oa, let ca),
      .fraction(let nb, let db, let ltb, let sb, let ob, let cb)
    ):
      return sa == sb && na == nb && da == db
        && utf8OptionalEquals(lta, ltb)
        && utf8OptionalEquals(oa, ob)
        && utf8OptionalEquals(ca, cb)
    case (.sqrt(let ra, let ia), .sqrt(let rb, let ib)):
      return ra == rb && ia == ib
    case (.scripts(let ba, let sa, let pa, let la), .scripts(let bb, let sb, let pb, let lb)):
      return la == lb && ba == bb && sa == sb && pa == pb
    case (.accent(let ba, let sa, let sta, let ua), .accent(let bb, let sb, let stb, let ub)):
      return sta == stb && ua == ub && ba == bb && utf8Equals(sa, sb)
    case (.overUnder(let ba, let oa, let ua), .overUnder(let bb, let ob, let ub)):
      return ba == bb && oa == ob && ua == ub
    case (.delimited(let oa, let sa, let ca), .delimited(let ob, let sb, let cb)):
      return utf8Equals(oa, ob) && utf8Equals(ca, cb) && sa == sb
    case (.mathFont(let fa, let ia), .mathFont(let fb, let ib)):
      return fa == fb && ia == ib
    case (.mathStyle(let sa, let ia), .mathStyle(let sb, let ib)):
      return sa == sb && ia == ib
    case (.color(let ca, let ia), .color(let cb, let ib)):
      return utf8Equals(ca, cb) && ia == ib
    case (.phantom(let ka, let ia), .phantom(let kb, let ib)):
      return ka == kb && ia == ib
    case (.boxed(let a), .boxed(let b)):
      return a == b
    case (.cancel(let ka, let ia), .cancel(let kb, let ib)):
      return ka == kb && ia == ib
    case (.raiseBox(let va, let ia), .raiseBox(let vb, let ib)):
      return utf8Equals(va, vb) && ia == ib
    case (.rule(let ra, let wa, let ha), .rule(let rb, let wb, let hb)):
      return ra == rb && wa == wb && ha == hb
    case (.substack(let a), .substack(let b)):
      return a == b
    case (.table(let ka, let ra), .table(let kb, let rb)):
      return ka == kb && ra == rb
    case (.taggedEquation(let ca, let ta, let pa), .taggedEquation(let cb, let tb, let pb)):
      return pa == pb && utf8Equals(ta, tb) && ca == cb
    case (.pmod(let a), .pmod(let b)):
      return a == b
    case (.mathClass(let ca, let ia), .mathClass(let cb, let ib)):
      return ca == cb && ia == ib
    default:
      return false
    }
  }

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
      return utf8Equals(symbol, "⏞") || utf8Equals(symbol, "⏟")
    }
    return false
  }
}
