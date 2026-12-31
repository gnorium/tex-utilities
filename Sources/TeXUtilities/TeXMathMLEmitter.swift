internal struct TeXMathMLEmitter {
  struct Context {
    var displayStyle: Bool
    var mathFont: TeXMathFont?
  }

  static func emit(
    _ root: TeXNode,
    source: String,
    displayMode: Bool,
    includeSourceAnnotation: Bool
  ) -> String {
    let ctx = Context(displayStyle: displayMode, mathFont: nil)
    let displayAttr = displayMode ? "block" : "inline"
    var out = "<math xmlns=\"http://www.w3.org/1998/Math/MathML\" display=\"\(displayAttr)\">"
    if includeSourceAnnotation {
      out += "<semantics><mrow>"
      emitChildren(root, context: ctx, into: &out)
      out += "</mrow><annotation encoding=\"application/x-tex\">"
      out += TeXRenderer.escapeXML(source)
      out += "</annotation></semantics>"
    } else {
      emitChildren(root, context: ctx, into: &out)
    }
    out += "</math>"
    return out
  }

  // MARK: - Child vs Single-Element Emission

  /// Emits nodes directly into an inferred-`<mrow>` container (`<math>`, `<mrow>`, `<msqrt>`, `<mtd>`, `<mstyle>`, `<mphantom>`).
  private static func emitChildren(_ node: TeXNode, context: Context, into out: inout String) {
    switch node {
    case .empty:
      return
    case .row(let children):
      emitSequence(children, context: context, into: &out)
    case .mathFont(let font, let inner):
      var nextCtx = context
      nextCtx.mathFont = font
      emitChildren(inner, context: nextCtx, into: &out)
    default:
      emitSingle(node, context: context, into: &out)
    }
  }

  /// Emits a flat child list, coalescing adjacent roman identifiers inside `\mathrm{...}` for crisp typography.
  private static func emitSequence(_ children: [TeXNode], context: Context, into out: inout String) {
    if context.mathFont == .roman {
      var i = 0
      while i < children.count {
        if case .identifier(let firstText, _) = children[i] {
          var combined = firstText
          var j = i + 1
          while j < children.count, case .identifier(let nextText, _) = children[j] {
            combined += nextText
            j += 1
          }
          if combined.unicodeScalars.count == 1 {
            out += "<mi mathvariant=\"normal\">" + TeXRenderer.escapeXML(combined) + "</mi>"
          } else {
            out += "<mi>" + TeXRenderer.escapeXML(combined) + "</mi>"
          }
          i = j
          continue
        }
        emitSingle(children[i], context: context, into: &out)
        i += 1
      }
      return
    }

    for child in children {
      if case .row(let nested) = child {
        emitSequence(nested, context: context, into: &out)
      } else if case .empty = child {
        continue
      } else {
        emitSingle(child, context: context, into: &out)
      }
    }
  }

  /// Always emits EXACTLY ONE Presentation MathML element (required by `<mfrac>`, `<mroot>`, `<msub>`, `<msup>`, `<msubsup>`, `<munder>`, `<mover>`, `<munderover>`).
  private static func emitSingle(_ node: TeXNode, context: Context, into out: inout String) {
    switch node {
    case .empty:
      out += "<mrow></mrow>"

    case .row(let children):
      let nonEmpty = children.filter { $0 != .empty }
      if nonEmpty.isEmpty {
        out += "<mrow></mrow>"
      } else if nonEmpty.count == 1 {
        emitSingle(nonEmpty[0], context: context, into: &out)
      } else if context.mathFont == .roman, allIdentifiers(nonEmpty) {
        var combined = ""
        for item in nonEmpty {
          if case .identifier(let s, _) = item { combined += s }
        }
        if combined.unicodeScalars.count == 1 {
          out += "<mi mathvariant=\"normal\">" + TeXRenderer.escapeXML(combined) + "</mi>"
        } else {
          out += "<mi>" + TeXRenderer.escapeXML(combined) + "</mi>"
        }
      } else {
        out += "<mrow>"
        emitSequence(nonEmpty, context: context, into: &out)
        out += "</mrow>"
      }

    case .identifier(let text, let upright):
      emitIdentifier(text, upright: upright, context: context, into: &out)

    case .number(let digits):
      emitNumber(digits, context: context, into: &out)

    case .operator_(
      let text, let stretchy, let fence, let form,
      let largeOp, let movableLimits, let minSize, let maxSize, let symmetric
    ):
      emitOperator(
        text, stretchy: stretchy, fence: fence, form: form,
        largeOp: largeOp, movableLimits: movableLimits,
        minSize: minSize, maxSize: maxSize, symmetric: symmetric,
        context: context, into: &out)

    case .namedFunction(let text, _):
      let escaped = TeXRenderer.escapeXML(text)
      if text.unicodeScalars.count == 1 {
        out += "<mi mathvariant=\"normal\">\(escaped)</mi>"
      } else {
        out += "<mi>\(escaped)</mi>"
      }

    case .text(let text, let style):
      emitText(text, style: style, into: &out)

    case .space(let widthEm):
      out += "<mspace width=\"\(TeXRenderer.escapeXML(widthEm))\"/>"

    case .strut:
      out += "<mpadded width=\"0px\" height=\"0.86em\" depth=\"0.25em\"></mpadded>"

    case .fraction(let num, let den, let lineThickness, let style, let open, let close):
      emitFraction(
        numerator: num, denominator: den,
        lineThickness: lineThickness, style: style,
        open: open, close: close, context: context, into: &out)

    case .sqrt(let radicand, let index):
      if let index {
        out += "<mroot>"
        emitSingle(radicand, context: context, into: &out)
        emitSingle(index, context: Context(displayStyle: false, mathFont: context.mathFont), into: &out)
        out += "</mroot>"
      } else {
        out += "<msqrt>"
        emitChildren(radicand, context: context, into: &out)
        out += "</msqrt>"
      }

    case .scripts(let base, let sub, let sup, let limits):
      emitScripts(base: base, sub: sub, sup: sup, limits: limits, context: context, into: &out)

    case .accent(let base, let symbol, let stretchy, let under):
      let stretchAttr = stretchy ? "true" : "false"
      if under {
        out += "<munder accentunder=\"true\">"
        emitSingle(base, context: context, into: &out)
        out += "<mo stretchy=\"\(stretchAttr)\">\(TeXRenderer.escapeXML(symbol))</mo></munder>"
      } else {
        out += "<mover accent=\"true\">"
        emitSingle(base, context: context, into: &out)
        out += "<mo stretchy=\"\(stretchAttr)\">\(TeXRenderer.escapeXML(symbol))</mo></mover>"
      }

    case .overUnder(let base, let over, let under):
      let scriptCtx = Context(displayStyle: false, mathFont: context.mathFont)
      switch (under, over) {
      case (let u?, let o?):
        out += "<munderover>"
        emitSingle(base, context: context, into: &out)
        emitSingle(u, context: scriptCtx, into: &out)
        emitSingle(o, context: scriptCtx, into: &out)
        out += "</munderover>"
      case (let u?, nil):
        out += "<munder>"
        emitSingle(base, context: context, into: &out)
        emitSingle(u, context: scriptCtx, into: &out)
        out += "</munder>"
      case (nil, let o?):
        out += "<mover>"
        emitSingle(base, context: context, into: &out)
        emitSingle(o, context: scriptCtx, into: &out)
        out += "</mover>"
      case (nil, nil):
        emitSingle(base, context: context, into: &out)
      }

    case .delimited(let open, let segments, let close):
      out += "<mrow>"
      if !open.isEmpty {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">\(TeXRenderer.escapeXML(open))</mo>"
      }
      for segment in segments {
        if let mid = segment.middle, !mid.isEmpty {
          out += "<mo stretchy=\"true\" fence=\"true\" form=\"infix\">\(TeXRenderer.escapeXML(mid))</mo>"
        }
        emitSequence(segment.content, context: context, into: &out)
      }
      if !close.isEmpty {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">\(TeXRenderer.escapeXML(close))</mo>"
      }
      out += "</mrow>"

    case .mathFont(let font, let inner):
      var nextCtx = context
      nextCtx.mathFont = font
      emitSingle(inner, context: nextCtx, into: &out)

    case .mathStyle(let style, let inner):
      var nextCtx = context
      let attrs: String
      switch style {
      case .display:
        nextCtx.displayStyle = true
        attrs = "displaystyle=\"true\" scriptlevel=\"0\""
      case .text:
        nextCtx.displayStyle = false
        attrs = "displaystyle=\"false\" scriptlevel=\"0\""
      case .script:
        nextCtx.displayStyle = false
        attrs = "displaystyle=\"false\" scriptlevel=\"1\""
      case .scriptScript:
        nextCtx.displayStyle = false
        attrs = "displaystyle=\"false\" scriptlevel=\"2\""
      }
      out += "<mstyle \(attrs)>"
      emitChildren(inner, context: nextCtx, into: &out)
      out += "</mstyle>"

    case .color(let color, let inner):
      out += "<mstyle style=\"color:\(TeXRenderer.escapeXML(color))\">"
      emitChildren(inner, context: context, into: &out)
      out += "</mstyle>"

    case .phantom(let kind, let inner):
      switch kind {
      case .both:
        out += "<mphantom>"
        emitChildren(inner, context: context, into: &out)
        out += "</mphantom>"
      case .horizontal:
        out += "<mpadded height=\"0px\" depth=\"0px\"><mphantom>"
        emitChildren(inner, context: context, into: &out)
        out += "</mphantom></mpadded>"
      case .vertical:
        out += "<mpadded width=\"0px\"><mphantom>"
        emitChildren(inner, context: context, into: &out)
        out += "</mphantom></mpadded>"
      }

    case .boxed(let inner):
      out += "<mrow class=\"tex-boxed\" style=\"border:1px solid currentColor;padding:0.15em 0.25em\">"
      emitChildren(inner, context: context, into: &out)
      out += "</mrow>"

    case .cancel(let kind, let inner):
      let bg: String
      switch kind {
      case .up:
        bg = "linear-gradient(to top right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
      case .down:
        bg = "linear-gradient(to bottom right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
      case .cross:
        bg = "linear-gradient(to top right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px)),linear-gradient(to bottom right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
      }
      out += "<mrow class=\"tex-cancel\" style=\"background-image:\(bg)\">"
      emitChildren(inner, context: context, into: &out)
      out += "</mrow>"

    case .raiseBox(let voffsetEm, let inner):
      out += "<mpadded voffset=\"\(TeXRenderer.escapeXML(voffsetEm))\">"
      emitChildren(inner, context: context, into: &out)
      out += "</mpadded>"

    case .rule(let raiseEm, let widthEm, let heightEm):
      let wStr = TeXSymbols.formatEm(widthEm)
      let hStr = TeXSymbols.formatEm(heightEm)
      let ruleEl = "<mspace width=\"\(wStr)\" height=\"\(hStr)\" style=\"background-color:currentColor\"/>"
      if let raiseEm, raiseEm != 0 {
        let top = max(0.0, raiseEm + heightEm)
        let depth = max(0.0, -raiseEm)
        var attrs = "height=\"\(TeXSymbols.formatEm(top))\""
        if depth > 0 {
          attrs += " depth=\"\(TeXSymbols.formatEm(depth))\""
        }
        attrs += " voffset=\"\(TeXSymbols.formatEm(raiseEm))\""
        out += "<mpadded \(attrs)>\(ruleEl)</mpadded>"
      } else {
        out += ruleEl
      }

    case .substack(let rows):
      let subCtx = Context(displayStyle: false, mathFont: context.mathFont)
      out += "<mstyle scriptlevel=\"1\"><mtable rowspacing=\"0.1em\">"
      for row in rows {
        out += "<mtr><mtd>"
        emitChildren(row, context: subCtx, into: &out)
        out += "</mtd></mtr>"
      }
      out += "</mtable></mstyle>"

    case .table(let kind, let rows):
      emitTable(kind: kind, rows: rows, context: context, into: &out)

    case .taggedEquation(let content, let tag, let parenthesized):
      let displayTag = parenthesized ? "(\(tag))" : tag
      out += "<mtable class=\"tex-tagged-equation\" columnalign=\"center right\"><mtr><mtd>"
      emitChildren(content, context: context, into: &out)
      out += "</mtd><mtd class=\"tex-eqn-tag\"><mtext>\(TeXRenderer.escapeXML(displayTag))</mtext></mtd></mtr></mtable>"

    case .pmod(let arg):
      out += "<mrow><mspace width=\"0.5em\"/><mo stretchy=\"false\">(</mo><mi>mod</mi><mspace width=\"0.3333em\"/>"
      emitChildren(arg, context: context, into: &out)
      out += "<mo stretchy=\"false\">)</mo></mrow>"

    case .mod:
      out += "<mrow><mspace width=\"0.6667em\"/><mi>mod</mi><mspace width=\"0.3333em\"/></mrow>"

    case .mathClass(_, let inner):
      emitSingle(inner, context: context, into: &out)
    }
  }

  // MARK: - Token Emitters

  private static func allIdentifiers(_ nodes: [TeXNode]) -> Bool {
    for node in nodes {
      guard case .identifier = node else { return false }
    }
    return true
  }

  private static func emitIdentifier(
    _ text: String,
    upright: Bool,
    context: Context,
    into out: inout String
  ) {
    if let font = context.mathFont {
      if font == .roman {
        if text.unicodeScalars.count == 1 {
          out += "<mi mathvariant=\"normal\">\(TeXRenderer.escapeXML(text))</mi>"
        } else {
          out += "<mi>\(TeXRenderer.escapeXML(text))</mi>"
        }
        return
      }
      let mapped = applyMathFont(text, font: font)
      if mapped != text {
        out += "<mi>\(TeXRenderer.escapeXML(mapped))</mi>"
        return
      }
      if font == .bold || font == .boldItalic {
        out += "<mi style=\"font-weight:bold\">\(TeXRenderer.escapeXML(text))</mi>"
        return
      }
    }

    if upright && text.unicodeScalars.count == 1 {
      out += "<mi mathvariant=\"normal\">\(TeXRenderer.escapeXML(text))</mi>"
    } else {
      out += "<mi>\(TeXRenderer.escapeXML(text))</mi>"
    }
  }

  private static func emitNumber(_ digits: String, context: Context, into out: inout String) {
    if let font = context.mathFont, font != .roman, font != .italic {
      let mapped = applyMathFont(digits, font: font)
      out += "<mn>\(TeXRenderer.escapeXML(mapped))</mn>"
      return
    }
    out += "<mn>\(TeXRenderer.escapeXML(digits))</mn>"
  }

  private static func emitOperator(
    _ text: String,
    stretchy: Bool?,
    fence: Bool?,
    form: String?,
    largeOp: Bool,
    movableLimits: Bool?,
    minSize: String?,
    maxSize: String?,
    symmetric: Bool?,
    context: Context,
    into out: inout String
  ) {
    var displayText = text
    var extraStyle: String? = nil
    if let font = context.mathFont {
      let mapped = applyMathFont(text, font: font)
      if mapped != text {
        displayText = mapped
      } else if font == .bold || font == .boldItalic {
        extraStyle = "font-weight:bold"
      }
    }

    out += "<mo"
    if let stretchy {
      out += " stretchy=\"\(stretchy ? "true" : "false")\""
    }
    if let fence {
      out += " fence=\"\(fence ? "true" : "false")\""
    }
    if let form {
      out += " form=\"\(form)\""
    }
    if largeOp {
      out += " largeop=\"true\""
    }
    if let movableLimits {
      out += " movablelimits=\"\(movableLimits ? "true" : "false")\""
    }
    if let minSize {
      out += " minsize=\"\(TeXRenderer.escapeXML(minSize))\""
    }
    if let maxSize {
      out += " maxsize=\"\(TeXRenderer.escapeXML(maxSize))\""
    }
    if let symmetric {
      out += " symmetric=\"\(symmetric ? "true" : "false")\""
    }
    if let extraStyle {
      out += " style=\"\(extraStyle)\""
    }
    out += ">\(TeXRenderer.escapeXML(displayText))</mo>"
  }

  private static func emitText(_ text: String, style: TeXTextStyle, into out: inout String) {
    // Convert leading and trailing ASCII spaces to U+00A0 so browsers do not collapse
    // boundary spaces in `<mtext>`.
    var adjusted = text
    if adjusted.hasPrefix(" ") {
      adjusted = "\u{00A0}" + String(adjusted.dropFirst())
    }
    if adjusted.hasSuffix(" ") {
      adjusted = String(adjusted.dropLast()) + "\u{00A0}"
    }
    let styleAttr: String
    switch style {
    case .normal: styleAttr = ""
    case .roman: styleAttr = " style=\"font-family:serif\""
    case .bold: styleAttr = " style=\"font-weight:bold\""
    case .italic: styleAttr = " style=\"font-style:italic\""
    case .monospace: styleAttr = " style=\"font-family:monospace\""
    case .sansSerif: styleAttr = " style=\"font-family:sans-serif\""
    }
    out += "<mtext\(styleAttr)>\(TeXRenderer.escapeXML(adjusted))</mtext>"
  }

  private static func applyMathFont(_ text: String, font: TeXMathFont) -> String {
    var result = ""
    result.unicodeScalars.reserveCapacity(text.unicodeScalars.count)
    for scalar in text.unicodeScalars {
      if let mapped = TeXSymbols.mapMathFont(scalar, font: font) {
        result.unicodeScalars.append(mapped)
      } else {
        result.unicodeScalars.append(scalar)
      }
    }
    return result
  }

  // MARK: - Fractions & Scripts

  private static func emitFraction(
    numerator: TeXNode,
    denominator: TeXNode,
    lineThickness: String?,
    style: TeXFractionStyle,
    open: String?,
    close: String?,
    context: Context,
    into out: inout String
  ) {
    let innerCtx: Context
    switch style {
    case .display, .continued:
      innerCtx = Context(displayStyle: true, mathFont: context.mathFont)
    case .text:
      innerCtx = Context(displayStyle: false, mathFont: context.mathFont)
    case .normal:
      innerCtx = Context(displayStyle: false, mathFont: context.mathFont)
    }

    if style == .display {
      out += "<mstyle displaystyle=\"true\" scriptlevel=\"0\">"
    } else if style == .text {
      out += "<mstyle displaystyle=\"false\" scriptlevel=\"0\">"
    }

    let hasFences = (open != nil || close != nil)
    if hasFences {
      out += "<mrow>"
      if let open {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">\(TeXRenderer.escapeXML(open))</mo>"
      }
    }

    out += "<mfrac"
    if let lineThickness {
      out += " linethickness=\"\(TeXRenderer.escapeXML(lineThickness))\""
    }
    out += ">"

    if style == .continued {
      out += "<mstyle displaystyle=\"true\" scriptlevel=\"0\">"
      emitChildren(numerator, context: innerCtx, into: &out)
      out += "</mstyle><mstyle displaystyle=\"true\" scriptlevel=\"0\">"
      emitChildren(denominator, context: innerCtx, into: &out)
      out += "</mstyle>"
    } else {
      emitSingle(numerator, context: innerCtx, into: &out)
      emitSingle(denominator, context: innerCtx, into: &out)
    }

    out += "</mfrac>"

    if hasFences {
      if let close {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">\(TeXRenderer.escapeXML(close))</mo>"
      }
      out += "</mrow>"
    }

    if style == .display || style == .text {
      out += "</mstyle>"
    }
  }

  private static func emitScripts(
    base: TeXNode,
    sub: TeXNode?,
    sup: TeXNode?,
    limits: TeXLimitsMode,
    context: Context,
    into out: inout String
  ) {
    let useUnderOver: Bool
    switch limits {
    case .limits:
      useUnderOver = true
    case .noLimits:
      useUnderOver = false
    case .default:
      useUnderOver = context.displayStyle && base.hasMovableLimits
    }

    // Override `movablelimits` on big operators when `\limits` or `\nolimits` was explicit.
    let adjustedBase: TeXNode
    if case .operator_(
      let text, let stretchy, let fence, let form,
      let largeOp, _, let minSize, let maxSize, let symmetric
    ) = base, largeOp {
      let ml: Bool?
      switch limits {
      case .limits: ml = false
      case .noLimits: ml = false
      case .default: ml = base.hasMovableLimits
      }
      adjustedBase = .operator_(
        text, stretchy: stretchy, fence: fence, form: form,
        largeOp: largeOp, movableLimits: ml,
        minSize: minSize, maxSize: maxSize, symmetric: symmetric)
    } else {
      adjustedBase = base
    }

    let scriptCtx = Context(displayStyle: false, mathFont: context.mathFont)

    switch (sub, sup) {
    case (let s?, let p?):
      let tag = useUnderOver ? "munderover" : "msubsup"
      out += "<\(tag)>"
      emitSingle(adjustedBase, context: context, into: &out)
      emitSingle(s, context: scriptCtx, into: &out)
      emitSingle(p, context: scriptCtx, into: &out)
      out += "</\(tag)>"
    case (let s?, nil):
      let tag = useUnderOver ? "munder" : "msub"
      out += "<\(tag)>"
      emitSingle(adjustedBase, context: context, into: &out)
      emitSingle(s, context: scriptCtx, into: &out)
      out += "</\(tag)>"
    case (nil, let p?):
      let tag = useUnderOver ? "mover" : "msup"
      out += "<\(tag)>"
      emitSingle(adjustedBase, context: context, into: &out)
      emitSingle(p, context: scriptCtx, into: &out)
      out += "</\(tag)>"
    case (nil, nil):
      emitSingle(adjustedBase, context: context, into: &out)
    }
  }

  // MARK: - Tables & Environments

  private static func emitTable(
    kind: TeXEnvironmentKind,
    rows: [TeXTableRow],
    context: Context,
    into out: inout String
  ) {
    switch kind {
    case .matrix(let open, let close, let small):
      let cellCtx = Context(displayStyle: false, mathFont: context.mathFont)
      if open != nil || close != nil {
        out += "<mrow>"
      }
      if let open {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">\(TeXRenderer.escapeXML(open))</mo>"
      }
      if small {
        out += "<mstyle scriptlevel=\"1\">"
      }
      out += small ? "<mtable rowspacing=\"0.1em\">" : "<mtable>"
      let colCount = rows.map(\.cells.count).max() ?? 0
      for row in rows {
        out += "<mtr>"
        for c in 0..<colCount {
          out += "<mtd>"
          if c < row.cells.count {
            emitChildren(row.cells[c], context: cellCtx, into: &out)
          }
          out += "</mtd>"
        }
        out += "</mtr>"
      }
      out += "</mtable>"
      if small {
        out += "</mstyle>"
      }
      if let close {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">\(TeXRenderer.escapeXML(close))</mo>"
      }
      if open != nil || close != nil {
        out += "</mrow>"
      }

    case .cases(let display, let right):
      let cellCtx = Context(displayStyle: display, mathFont: context.mathFont)
      out += "<mrow>"
      if !right {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">{</mo>"
      }
      if display {
        out += "<mstyle displaystyle=\"true\" scriptlevel=\"0\">"
      }
      let colCount = max(1, rows.map(\.cells.count).max() ?? 1)
      let colAlignAttr = Array(repeating: "left", count: colCount).joined(separator: " ")
      out += "<mtable columnalign=\"\(colAlignAttr)\">"
      for row in rows {
        out += "<mtr>"
        for c in 0..<colCount {
          out += "<mtd style=\"text-align:left\">"
          if c < row.cells.count {
            emitChildren(row.cells[c], context: cellCtx, into: &out)
          }
          out += "</mtd>"
        }
        out += "</mtr>"
      }
      out += "</mtable>"
      if display {
        out += "</mstyle>"
      }
      if right {
        out += "<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">}</mo>"
      }
      out += "</mrow>"

    case .aligned(let numbered):
      emitNumberedOrAlignedTable(
        rows: rows, numbered: numbered, alternatingAlign: true, context: context, into: &out)

    case .gathered(let numbered):
      emitNumberedOrAlignedTable(
        rows: rows, numbered: numbered, alternatingAlign: false, context: context, into: &out)

    case .equation(let numbered):
      let cellCtx = Context(displayStyle: true, mathFont: context.mathFont)
      let row = rows.first ?? TeXTableRow(cells: [.empty], spacingAfterEm: nil, tag: .none, hlineAfter: .none)
      let content = row.cells.first ?? .empty
      let resolvedTag: (text: String, isAuto: Bool)?
      switch row.tag {
      case .explicit(let label, let paren):
        resolvedTag = (paren ? "(\(label))" : label, false)
      case .suppressed:
        resolvedTag = nil
      case .none, .auto:
        resolvedTag = numbered ? ("(1)", true) : nil
      }
      if let tag = resolvedTag {
        let cls = tag.isAuto ? "tex-eqn-num" : "tex-eqn-tag"
        out += "<mtable class=\"tex-tagged-equation\" columnalign=\"center right\"><mtr><mtd>"
        emitChildren(content, context: cellCtx, into: &out)
        out += "</mtd><mtd class=\"\(cls)\"><mtext>\(TeXRenderer.escapeXML(tag.text))</mtext></mtd></mtr></mtable>"
      } else {
        out += "<mstyle displaystyle=\"true\" scriptlevel=\"0\">"
        emitChildren(content, context: cellCtx, into: &out)
        out += "</mstyle>"
      }

    case .array(let alignments, let columnLines, let leftBorder, let rightBorder, let topBorder, let bottomBorder):
      emitArrayTable(
        rows: rows,
        alignments: alignments,
        columnLines: columnLines,
        leftBorder: leftBorder,
        rightBorder: rightBorder,
        topBorder: topBorder,
        bottomBorder: bottomBorder,
        context: context,
        into: &out)

    case .subarray(let alignment):
      let cellCtx = Context(displayStyle: false, mathFont: context.mathFont)
      out += "<mstyle scriptlevel=\"1\"><mtable columnalign=\"\(alignment.rawValue)\" rowspacing=\"0.1em\">"
      for row in rows {
        out += "<mtr><mtd style=\"text-align:\(alignment.rawValue)\">"
        if let cell = row.cells.first {
          emitChildren(cell, context: cellCtx, into: &out)
        }
        out += "</mtd></mtr>"
      }
      out += "</mtable></mstyle>"
    }
  }

  private static func emitNumberedOrAlignedTable(
    rows: [TeXTableRow],
    numbered: Bool,
    alternatingAlign: Bool,
    context: Context,
    into out: inout String
  ) {
    let cellCtx = Context(displayStyle: true, mathFont: context.mathFont)
    var autoNumber = 0
    var resolvedTags: [(text: String, isAuto: Bool)?] = []
    resolvedTags.reserveCapacity(rows.count)
    for row in rows {
      switch row.tag {
      case .explicit(let label, let paren):
        resolvedTags.append((paren ? "(\(label))" : label, false))
      case .suppressed:
        resolvedTags.append(nil)
      case .none, .auto:
        if numbered {
          autoNumber += 1
          resolvedTags.append(("(\(autoNumber))", true))
        } else {
          resolvedTags.append(nil)
        }
      }
    }

    let hasAnyTag = resolvedTags.contains { $0 != nil }
    let dataCols = max(1, rows.map(\.cells.count).max() ?? 1)

    var colAligns: [String] = []
    colAligns.reserveCapacity(dataCols + (hasAnyTag ? 1 : 0))
    for c in 0..<dataCols {
      if alternatingAlign {
        colAligns.append(c % 2 == 0 ? "right" : "left")
      } else {
        colAligns.append("center")
      }
    }
    if hasAnyTag {
      colAligns.append("right")
    }

    out += "<mtable columnalign=\"\(colAligns.joined(separator: " "))\""
    if let rowSpacing = buildRowSpacing(rows: rows, baseEm: 0.25) {
      out += " rowspacing=\"\(rowSpacing)\""
    }
    out += ">"

    for (rIdx, row) in rows.enumerated() {
      out += "<mtr>"
      for c in 0..<dataCols {
        let align = colAligns[c]
        out += "<mtd style=\"text-align:\(align)\">"
        if c < row.cells.count {
          emitChildren(row.cells[c], context: cellCtx, into: &out)
        }
        out += "</mtd>"
      }
      if hasAnyTag {
        if let tag = resolvedTags[rIdx] {
          let cls = tag.isAuto ? "tex-eqn-num" : "tex-eqn-tag"
          out += "<mtd class=\"\(cls)\" style=\"text-align:right\"><mtext>\(TeXRenderer.escapeXML(tag.text))</mtext></mtd>"
        } else {
          out += "<mtd></mtd>"
        }
      }
      out += "</mtr>"
    }

    out += "</mtable>"
  }

  private static func emitArrayTable(
    rows: [TeXTableRow],
    alignments: [TeXColumnAlign],
    columnLines: [TeXLineStyle],
    leftBorder: TeXLineStyle,
    rightBorder: TeXLineStyle,
    topBorder: TeXLineStyle,
    bottomBorder: TeXLineStyle,
    context: Context,
    into out: inout String
  ) {
    let cellCtx = Context(displayStyle: false, mathFont: context.mathFont)
    let colCount = alignments.count
    let colAlignAttr = alignments.map(\.rawValue).joined(separator: " ")

    var tableStyles: [String] = []
    if leftBorder != .none {
      tableStyles.append("border-left:1px \(leftBorder.rawValue) currentColor")
    }
    if rightBorder != .none {
      tableStyles.append("border-right:1px \(rightBorder.rawValue) currentColor")
    }
    if topBorder != .none {
      tableStyles.append("border-top:1px \(topBorder.rawValue) currentColor")
    }
    if bottomBorder != .none {
      tableStyles.append("border-bottom:1px \(bottomBorder.rawValue) currentColor")
    }

    out += "<mtable columnalign=\"\(colAlignAttr)\""

    if columnLines.contains(where: { $0 != .none }) {
      let colLinesAttr = columnLines.map(\.rawValue).joined(separator: " ")
      out += " columnlines=\"\(colLinesAttr)\""
    }

    if rows.count > 1 {
      let interiorRowLines = rows.dropLast().map(\.hlineAfter)
      if interiorRowLines.contains(where: { $0 != .none }) {
        let rowLinesAttr = interiorRowLines.map(\.rawValue).joined(separator: " ")
        out += " rowlines=\"\(rowLinesAttr)\""
      }
    }

    if let rowSpacing = buildRowSpacing(rows: rows, baseEm: 0.16) {
      out += " rowspacing=\"\(rowSpacing)\""
    }

    if !tableStyles.isEmpty {
      out += " style=\"\(tableStyles.joined(separator: ";"))\""
    }
    out += ">"

    for (rIdx, row) in rows.enumerated() {
      out += "<mtr>"
      let hasRowLineBelow = (rIdx + 1 < rows.count) && (row.hlineAfter != .none)
      for c in 0..<colCount {
        var cellStyles: [String] = ["text-align:\(alignments[c].rawValue)"]
        if c < columnLines.count && columnLines[c] != .none {
          cellStyles.append("border-right:1px \(columnLines[c].rawValue) currentColor")
        }
        if hasRowLineBelow {
          cellStyles.append("border-bottom:1px \(row.hlineAfter.rawValue) currentColor")
        }
        out += "<mtd style=\"\(cellStyles.joined(separator: ";"))\">"
        if c < row.cells.count {
          emitChildren(row.cells[c], context: cellCtx, into: &out)
        }
        out += "</mtd>"
      }
      out += "</mtr>"
    }

    out += "</mtable>"
  }

  private static func buildRowSpacing(rows: [TeXTableRow], baseEm: Double) -> String? {
    guard rows.count > 1 else { return nil }
    let interior = rows.dropLast()
    guard interior.contains(where: { $0.spacingAfterEm != nil }) else {
      return nil
    }
    var parts: [String] = []
    parts.reserveCapacity(interior.count)
    for row in interior {
      let gap = baseEm + (row.spacingAfterEm ?? 0.0)
      let clamped = min(max(gap, -20.0), 20.0 + baseEm)
      parts.append(TeXSymbols.formatEm(clamped))
    }
    return parts.joined(separator: " ")
  }
}
