internal struct TeXMathMLEmitter {
  struct Context {
    var displayStyle: Bool
    var scriptLevel: Int
    var mathFont: TeXMathFont?
  }

  private enum StyleWrapperKind {
    case color(String)
    case mathStyle(TeXMathStyle)
  }

  private enum SeqEvent {
    case openStyle(StyleWrapperKind)
    case closeStyle
    case item(node: TeXNode, context: Context, styleDepth: Int)
  }

  private struct StyleFrame {
    var childCount: Int
    var itemSlots: [(eventIdx: Int, pos: Int)]
  }

  static func emit(
    _ root: TeXNode,
    source: String,
    displayMode: Bool,
    includeSourceAnnotation: Bool
  ) -> String {
    let ctx = Context(displayStyle: displayMode, scriptLevel: 0, mathFont: nil)
    var out = TeXByteBuffer(capacity: source.utf8.count * 4 + 128)
    out.append("<math xmlns=\"http://www.w3.org/1998/Math/MathML\" display=\"")
    out.append(displayMode ? "block" : "inline")
    out.append("\">")
    if includeSourceAnnotation {
      out.append("<semantics><mrow>")
      emitChildren(root, context: ctx, into: &out)
      out.append("</mrow><annotation encoding=\"application/x-tex\">")
      out.appendEscapedXML(source)
      out.append("</annotation></semantics>")
    } else {
      emitChildren(root, context: ctx, into: &out)
    }
    out.append("</math>")
    return out.build()
  }

  // MARK: - Child vs Single-Element Emission

  /// Emits nodes directly into an inferred-`<mrow>` container (`<math>`, `<mrow>`, `<msqrt>`, `<mtd>`, `<mstyle>`, `<mphantom>`).
  private static func emitChildren(
    _ node: TeXNode,
    context: Context,
    into out: inout TeXByteBuffer
  ) {
    switch node {
    case .empty:
      return
    case .row(let children):
      emitSequence(children, context: context, into: &out)
    case .color, .mathStyle:
      emitSequence([node], context: context, into: &out)
    case .group(let inner):
      switch inner {
      case .empty:
        return
      case .row(let children):
        emitSequence(children, context: context, into: &out)
      default:
        emitSingle(node, context: context, into: &out)
      }
    case .mathFont(let font, let inner):
      var nextCtx = context
      nextCtx.mathFont = font
      emitChildren(inner, context: nextCtx, into: &out)
    default:
      emitSingle(node, context: context, into: &out)
    }
  }

  private static func contextForMathStyle(_ style: TeXMathStyle, from base: Context) -> Context {
    var nextCtx = base
    switch style {
    case .display:
      nextCtx.displayStyle = true
      nextCtx.scriptLevel = 0
    case .text:
      nextCtx.displayStyle = false
      nextCtx.scriptLevel = 0
    case .script:
      nextCtx.displayStyle = false
      nextCtx.scriptLevel = 1
    case .scriptScript:
      nextCtx.displayStyle = false
      nextCtx.scriptLevel = 2
    }
    return nextCtx
  }

  private static func appendStyleOpenTag(_ kind: StyleWrapperKind, into out: inout TeXByteBuffer) {
    switch kind {
    case .color(let color):
      out.append("<mstyle style=\"color:")
      out.appendEscapedXML(color)
      out.append("\">")
    case .mathStyle(let style):
      switch style {
      case .display:
        out.append("<mstyle displaystyle=\"true\" scriptlevel=\"0\">")
      case .text:
        out.append("<mstyle displaystyle=\"false\" scriptlevel=\"0\">")
      case .script:
        out.append("<mstyle displaystyle=\"false\" scriptlevel=\"1\">")
      case .scriptScript:
        out.append("<mstyle displaystyle=\"false\" scriptlevel=\"2\">")
      }
    }
  }

  private static func flattenSingleIntoEvents(
    _ node: TeXNode,
    context: Context,
    styleDepth: Int,
    into events: inout [SeqEvent],
    hasStyleWrapper: inout Bool
  ) {
    switch node {
    case .empty:
      return
    case .row(let nested):
      flattenEvents(
        nested, context: context, styleDepth: styleDepth,
        into: &events, hasStyleWrapper: &hasStyleWrapper)
    case .color(let color, let inner):
      hasStyleWrapper = true
      events.append(.openStyle(.color(color)))
      flattenSingleIntoEvents(
        inner, context: context, styleDepth: styleDepth + 1,
        into: &events, hasStyleWrapper: &hasStyleWrapper)
      events.append(.closeStyle)
    case .mathStyle(let style, let inner):
      hasStyleWrapper = true
      let nextCtx = contextForMathStyle(style, from: context)
      events.append(.openStyle(.mathStyle(style)))
      flattenSingleIntoEvents(
        inner, context: nextCtx, styleDepth: styleDepth + 1,
        into: &events, hasStyleWrapper: &hasStyleWrapper)
      events.append(.closeStyle)
    default:
      events.append(.item(node: node, context: context, styleDepth: styleDepth))
    }
  }

  private static func flattenEvents(
    _ children: [TeXNode],
    context: Context,
    styleDepth: Int,
    into events: inout [SeqEvent],
    hasStyleWrapper: inout Bool
  ) {
    for child in children {
      flattenSingleIntoEvents(
        child, context: context, styleDepth: styleDepth,
        into: &events, hasStyleWrapper: &hasStyleWrapper)
    }
  }

  private static func coalesceRomanIdentifierEvents(_ events: [SeqEvent]) -> [SeqEvent] {
    var result: [SeqEvent] = []
    result.reserveCapacity(events.count)
    var i = 0
    while i < events.count {
      if case .item(let node, let itemCtx, let depth) = events[i],
        itemCtx.mathFont == .roman,
        case .identifier(let firstText, _) = node
      {
        var buf = TeXByteBuffer(capacity: firstText.utf8.count + 8)
        buf.append(firstText)
        var j = i + 1
        while j < events.count {
          if case .item(let nextNode, let nextCtx, let nextDepth) = events[j],
            nextDepth == depth,
            nextCtx.mathFont == .roman,
            case .identifier(let nextText, _) = nextNode
          {
            buf.append(nextText)
            j += 1
          } else {
            break
          }
        }
        result.append(
          .item(node: .identifier(buf.build(), upright: true), context: itemCtx, styleDepth: depth))
        i = j
      } else {
        result.append(events[i])
        i += 1
      }
    }
    return result
  }

  /// Emits a flat child list, coalescing adjacent roman identifiers inside `\mathrm{...}`,
  /// threading TeX atom classes transparently across `\color` and `\displaystyle`/`\textstyle`/
  /// `\scriptstyle`/`\scriptscriptstyle` switches, and emitting TeX inter-atom spacing when
  /// explicit math atom classes or style-boundary binary operators are present.
  private static func emitSequence(
    _ children: [TeXNode],
    context: Context,
    into out: inout TeXByteBuffer
  ) {
    var rawEvents: [SeqEvent] = []
    rawEvents.reserveCapacity(children.count)
    var hasStyleWrapper = false
    flattenEvents(
      children, context: context, styleDepth: 0,
      into: &rawEvents, hasStyleWrapper: &hasStyleWrapper)
    if rawEvents.isEmpty { return }

    let events =
      context.mathFont == .roman ? coalesceRomanIdentifierEvents(rawEvents) : rawEvents

    var hasExplicitClass = false
    for event in events {
      if case .item(let node, _, _) = event, isExplicitMathClass(node) {
        hasExplicitClass = true
        break
      }
    }

    if !hasExplicitClass && !hasStyleWrapper {
      for event in events {
        if case .item(let node, let itemCtx, _) = event {
          emitSingle(node, context: itemCtx, into: &out)
        }
      }
      return
    }

    var atomEventIndices: [Int] = []
    var initialClasses: [TeXAtomClass] = []
    var explicitFlags: [Bool] = []
    atomEventIndices.reserveCapacity(events.count)
    initialClasses.reserveCapacity(events.count)
    explicitFlags.reserveCapacity(events.count)

    for idx in 0..<events.count {
      if case .item(let node, _, _) = events[idx], let cls = atomClass(of: node) {
        atomEventIndices.append(idx)
        initialClasses.append(cls)
        explicitFlags.append(isExplicitMathClass(node))
      }
    }

    var resolvedClasses = initialClasses
    // TeX binary-operator reclassification (left context):
    // a Bin preceded by nothing or by Bin, Op, Rel, Open, or Punct becomes Ord.
    for k in 0..<resolvedClasses.count {
      if resolvedClasses[k] == .bin {
        let prev: TeXAtomClass? = k > 0 ? resolvedClasses[k - 1] : nil
        if prev == nil || prev == .bin || prev == .op || prev == .rel
          || prev == .open || prev == .punct
        {
          resolvedClasses[k] = .ord
        }
      }
    }
    // TeX binary-operator reclassification (right context):
    // a Bin followed by nothing or by Rel, Close, or Punct becomes Ord.
    for k in 0..<resolvedClasses.count {
      if resolvedClasses[k] == .bin {
        let next: TeXAtomClass? = (k + 1 < resolvedClasses.count) ? resolvedClasses[k + 1] : nil
        if next == nil || next == .rel || next == .close || next == .punct {
          resolvedClasses[k] = .ord
        }
      }
    }

    var suppressLspace = Array(repeating: false, count: events.count)
    var suppressRspace = Array(repeating: false, count: events.count)
    var spaceAfterEvent: [String?] = Array(repeating: nil, count: events.count)

    for k in 0..<atomEventIndices.count {
      let idx = atomEventIndices[k]
      let reclassified = resolvedClasses[k] != initialClasses[k]
      let styleDepth: Int
      if case .item(_, _, let d) = events[idx] {
        styleDepth = d
      } else {
        styleDepth = 0
      }
      if explicitFlags[k] || (reclassified && (hasExplicitClass || styleDepth > 0)) {
        suppressLspace[idx] = true
        suppressRspace[idx] = true
      }
    }

    if atomEventIndices.count > 1 {
      for k in 0..<(atomEventIndices.count - 1) {
        let leftIdx = atomEventIndices[k]
        let rightIdx = atomEventIndices[k + 1]
        let leftReclassified = resolvedClasses[k] != initialClasses[k]
        let rightReclassified = resolvedClasses[k + 1] != initialClasses[k + 1]

        let leftInStyle: Bool
        if case .item(_, _, let ld) = events[leftIdx] {
          leftInStyle = ld > 0
        } else {
          leftInStyle = false
        }
        let rightInStyle: Bool
        let rightScriptLevel: Int
        if case .item(_, let rCtx, let rd) = events[rightIdx] {
          rightInStyle = rd > 0
          rightScriptLevel = rCtx.scriptLevel
        } else {
          rightInStyle = false
          rightScriptLevel = context.scriptLevel
        }

        let manageGap =
          explicitFlags[k]
          || explicitFlags[k + 1]
          || (leftReclassified && (hasExplicitClass || leftInStyle))
          || (rightReclassified && (hasExplicitClass || rightInStyle))
        if manageGap {
          suppressRspace[leftIdx] = true
          suppressLspace[rightIdx] = true
          if let space = interAtomSpacing(
            left: resolvedClasses[k],
            right: resolvedClasses[k + 1],
            inScriptStyle: rightScriptLevel > 0
          ) {
            var insertIdx = leftIdx
            while insertIdx + 1 < rightIdx {
              if case .closeStyle = events[insertIdx + 1] {
                insertIdx += 1
              } else {
                break
              }
            }
            spaceAfterEvent[insertIdx] = space
          }
        }
      }
    }

    // Track each item's direct-child position inside its immediately enclosing `<mstyle>` so
    // binary operators sitting at the start or end of a multi-child `<mstyle>` explicitly emit
    // `form="infix"` instead of collapsing to MathML Core's prefix/postfix `0em` form.
    var directChildPos = Array(repeating: 0, count: events.count)
    var directChildCount = Array(repeating: 0, count: events.count)
    if hasStyleWrapper {
      var stack: [StyleFrame] = []
      for idx in 0..<events.count {
        switch events[idx] {
        case .openStyle:
          if !stack.isEmpty {
            stack[stack.count - 1].childCount += 1
          }
          stack.append(StyleFrame(childCount: 0, itemSlots: []))
        case .item(_, _, let depth):
          if depth > 0 && !stack.isEmpty {
            let pos = stack[stack.count - 1].childCount
            stack[stack.count - 1].childCount += 1
            stack[stack.count - 1].itemSlots.append((idx, pos))
          }
        case .closeStyle:
          if let frame = stack.popLast() {
            for slot in frame.itemSlots {
              directChildPos[slot.eventIdx] = slot.pos
              directChildCount[slot.eventIdx] = frame.childCount
            }
          }
        }
        if case .some = spaceAfterEvent[idx], !stack.isEmpty {
          stack[stack.count - 1].childCount += 1
        }
      }
    }

    var forceInfixForm = Array(repeating: false, count: events.count)
    if hasStyleWrapper {
      for k in 0..<atomEventIndices.count {
        let idx = atomEventIndices[k]
        if resolvedClasses[k] == .bin
          && !(suppressLspace[idx] && suppressRspace[idx])
          && directChildCount[idx] > 1
          && (directChildPos[idx] == 0 || directChildPos[idx] == directChildCount[idx] - 1)
        {
          forceInfixForm[idx] = true
        }
      }
    }

    for idx in 0..<events.count {
      switch events[idx] {
      case .openStyle(let kind):
        appendStyleOpenTag(kind, into: &out)
      case .closeStyle:
        out.append("</mstyle>")
      case .item(let node, let itemCtx, _):
        emitSingle(
          node,
          context: itemCtx,
          suppressLspace: suppressLspace[idx],
          suppressRspace: suppressRspace[idx],
          forceInfixForm: forceInfixForm[idx],
          into: &out
        )
      }
      if let space = spaceAfterEvent[idx] {
        out.append("<mspace width=\"")
        out.append(space)
        out.append("\"/>")
      }
    }
  }

  /// Always emits EXACTLY ONE Presentation MathML element (required by `<mfrac>`, `<mroot>`, `<msub>`, `<msup>`, `<msubsup>`, `<munder>`, `<mover>`, `<munderover>`).
  private static func emitSingle(
    _ node: TeXNode,
    context: Context,
    suppressLspace: Bool = false,
    suppressRspace: Bool = false,
    forceInfixForm: Bool = false,
    into out: inout TeXByteBuffer
  ) {
    switch node {
    case .empty:
      out.append("<mrow></mrow>")

    case .row(let children):
      var nonEmpty: [TeXNode] = []
      nonEmpty.reserveCapacity(children.count)
      for child in children {
        if case .empty = child {
          continue
        }
        nonEmpty.append(child)
      }
      if nonEmpty.isEmpty {
        out.append("<mrow></mrow>")
      } else if nonEmpty.count == 1 {
        emitSingle(
          nonEmpty[0],
          context: context,
          suppressLspace: suppressLspace,
          suppressRspace: suppressRspace,
          forceInfixForm: forceInfixForm,
          into: &out
        )
      } else if context.mathFont == .roman, allIdentifiers(nonEmpty) {
        var combined = TeXByteBuffer()
        for item in nonEmpty {
          if case .identifier(let s, _) = item { combined.append(s) }
        }
        let text = combined.build()
        if utf8ScalarCount(text) == 1 {
          out.append("<mi mathvariant=\"normal\">")
          out.appendEscapedXML(text)
          out.append("</mi>")
        } else {
          out.append("<mi>")
          out.appendEscapedXML(text)
          out.append("</mi>")
        }
      } else {
        out.append("<mrow>")
        emitSequence(nonEmpty, context: context, into: &out)
        out.append("</mrow>")
      }

    case .group(let inner):
      if case .operator_(_, _, let fence, _, let largeOp, _, _, _, _) = inner,
        fence != true && !largeOp
      {
        emitSingle(inner, context: context, suppressLspace: true, suppressRspace: true, into: &out)
      } else {
        emitSingle(
          inner,
          context: context,
          suppressLspace: suppressLspace,
          suppressRspace: suppressRspace,
          forceInfixForm: forceInfixForm,
          into: &out
        )
      }

    case .identifier(let text, let upright):
      emitIdentifier(text, upright: upright, context: context, into: &out)

    case .number(let digits):
      emitNumber(digits, context: context, into: &out)

    case .operator_(
      let text, let stretchy, let fence, let form,
      let largeOp, let movableLimits, let minSize, let maxSize, let symmetric
    ):
      let effectiveForm: TeXOperatorForm?
      if let form {
        effectiveForm = form
      } else if forceInfixForm {
        effectiveForm = .infix
      } else {
        effectiveForm = nil
      }
      emitOperator(
        text, stretchy: stretchy, fence: fence, form: effectiveForm,
        largeOp: largeOp, movableLimits: movableLimits,
        minSize: minSize, maxSize: maxSize, symmetric: symmetric,
        lspace: suppressLspace ? "0em" : nil,
        rspace: suppressRspace ? "0em" : nil,
        context: context, into: &out)

    case .namedFunction(let text, _):
      if utf8ScalarCount(text) == 1 {
        out.append("<mi mathvariant=\"normal\">")
        out.appendEscapedXML(text)
        out.append("</mi>")
      } else {
        out.append("<mi>")
        out.appendEscapedXML(text)
        out.append("</mi>")
      }

    case .text(let text, let style):
      emitText(text, style: style, into: &out)

    case .space(let widthEm):
      out.append("<mspace width=\"")
      out.appendEscapedXML(widthEm)
      out.append("\"/>")

    case .strut:
      out.append("<mpadded width=\"0px\" height=\"0.86em\" depth=\"0.25em\"></mpadded>")

    case .fraction(let num, let den, let lineThickness, let style, let open, let close):
      emitFraction(
        numerator: num, denominator: den,
        lineThickness: lineThickness, style: style,
        open: open, close: close, context: context, into: &out)

    case .sqrt(let radicand, let index):
      if let index {
        out.append("<mroot>")
        emitSingle(radicand, context: context, into: &out)
        emitSingle(
          index,
          context: Context(
            displayStyle: false,
            scriptLevel: max(context.scriptLevel, 2),
            mathFont: context.mathFont),
          into: &out
        )
        out.append("</mroot>")
      } else {
        out.append("<msqrt>")
        emitChildren(radicand, context: context, into: &out)
        out.append("</msqrt>")
      }

    case .scripts(let base, let sub, let sup, let limits):
      emitScripts(
        base: base, sub: sub, sup: sup, limits: limits,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        context: context, into: &out)

    case .accent(let base, let symbol, let stretchy, let under):
      if under {
        out.append("<munder accentunder=\"true\">")
        emitSingle(base, context: context, into: &out)
        out.append("<mo stretchy=\"")
        out.append(stretchy ? "true" : "false")
        out.append("\">")
        out.appendEscapedXML(symbol)
        out.append("</mo></munder>")
      } else {
        out.append("<mover accent=\"true\">")
        emitSingle(base, context: context, into: &out)
        out.append("<mo stretchy=\"")
        out.append(stretchy ? "true" : "false")
        out.append("\">")
        out.appendEscapedXML(symbol)
        out.append("</mo></mover>")
      }

    case .overUnder(let base, let over, let under):
      let scriptCtx = Context(
        displayStyle: false,
        scriptLevel: min(context.scriptLevel + 1, 2),
        mathFont: context.mathFont
      )
      switch (under, over) {
      case (let u?, let o?):
        out.append("<munderover>")
        emitSingle(
          base, context: context,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          into: &out)
        emitSingle(u, context: scriptCtx, into: &out)
        emitSingle(o, context: scriptCtx, into: &out)
        out.append("</munderover>")
      case (let u?, nil):
        out.append("<munder>")
        emitSingle(
          base, context: context,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          into: &out)
        emitSingle(u, context: scriptCtx, into: &out)
        out.append("</munder>")
      case (nil, let o?):
        out.append("<mover>")
        emitSingle(
          base, context: context,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          into: &out)
        emitSingle(o, context: scriptCtx, into: &out)
        out.append("</mover>")
      case (nil, nil):
        emitSingle(
          base, context: context,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          into: &out)
      }

    case .delimited(let open, let segments, let close):
      out.append("<mrow>")
      if !utf8IsEmpty(open) {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">")
        out.appendEscapedXML(open)
        out.append("</mo>")
      }
      for segment in segments {
        if let mid = segment.middle, !utf8IsEmpty(mid) {
          out.append("<mo stretchy=\"true\" fence=\"true\" form=\"infix\">")
          out.appendEscapedXML(mid)
          out.append("</mo>")
        }
        emitSequence(segment.content, context: context, into: &out)
      }
      if !utf8IsEmpty(close) {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">")
        out.appendEscapedXML(close)
        out.append("</mo>")
      }
      out.append("</mrow>")

    case .mathFont(let font, let inner):
      var nextCtx = context
      nextCtx.mathFont = font
      emitSingle(
        inner, context: nextCtx,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        into: &out)

    case .mathStyle(let style, let inner):
      let nextCtx = contextForMathStyle(style, from: context)
      appendStyleOpenTag(.mathStyle(style), into: &out)
      if suppressLspace || suppressRspace || forceInfixForm {
        emitSingle(
          inner, context: nextCtx,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          forceInfixForm: forceInfixForm,
          into: &out)
      } else {
        emitChildren(inner, context: nextCtx, into: &out)
      }
      out.append("</mstyle>")

    case .color(let color, let inner):
      appendStyleOpenTag(.color(color), into: &out)
      if suppressLspace || suppressRspace || forceInfixForm {
        emitSingle(
          inner, context: context,
          suppressLspace: suppressLspace, suppressRspace: suppressRspace,
          forceInfixForm: forceInfixForm,
          into: &out)
      } else {
        emitChildren(inner, context: context, into: &out)
      }
      out.append("</mstyle>")

    case .phantom(let kind, let inner):
      switch kind {
      case .both:
        out.append("<mphantom>")
        emitChildren(inner, context: context, into: &out)
        out.append("</mphantom>")
      case .horizontal:
        out.append("<mpadded height=\"0px\" depth=\"0px\"><mphantom>")
        emitChildren(inner, context: context, into: &out)
        out.append("</mphantom></mpadded>")
      case .vertical:
        out.append("<mpadded width=\"0px\"><mphantom>")
        emitChildren(inner, context: context, into: &out)
        out.append("</mphantom></mpadded>")
      }

    case .boxed(let inner):
      out.append(
        "<mrow class=\"tex-boxed\" style=\"border:1px solid currentColor;padding:0.15em 0.25em\">")
      emitChildren(inner, context: context, into: &out)
      out.append("</mrow>")

    case .cancel(let kind, let inner):
      out.append("<mrow class=\"tex-cancel\" style=\"background-image:")
      switch kind {
      case .up:
        out.append(
          "linear-gradient(to top right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
        )
      case .down:
        out.append(
          "linear-gradient(to bottom right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
        )
      case .cross:
        out.append(
          "linear-gradient(to top right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px)),linear-gradient(to bottom right,transparent calc(50% - 0.75px),currentColor 50%,transparent calc(50% + 0.75px))"
        )
      }
      out.append("\">")
      emitChildren(inner, context: context, into: &out)
      out.append("</mrow>")

    case .raiseBox(let voffsetEm, let inner):
      out.append("<mpadded voffset=\"")
      out.appendEscapedXML(voffsetEm)
      out.append("\">")
      emitChildren(inner, context: context, into: &out)
      out.append("</mpadded>")

    case .rule(let raiseEm, let widthEm, let heightEm):
      let wStr = TeXSymbols.formatEm(widthEm)
      let hStr = TeXSymbols.formatEm(heightEm)
      if let raiseEm, raiseEm != 0 {
        let top = max(0.0, raiseEm + heightEm)
        let depth = max(0.0, -raiseEm)
        out.append("<mpadded height=\"")
        out.append(TeXSymbols.formatEm(top))
        out.append("\"")
        if depth > 0 {
          out.append(" depth=\"")
          out.append(TeXSymbols.formatEm(depth))
          out.append("\"")
        }
        out.append(" voffset=\"")
        out.append(TeXSymbols.formatEm(raiseEm))
        out.append("\"><mspace width=\"")
        out.append(wStr)
        out.append("\" height=\"")
        out.append(hStr)
        out.append("\" style=\"background-color:currentColor\"/></mpadded>")
      } else {
        out.append("<mspace width=\"")
        out.append(wStr)
        out.append("\" height=\"")
        out.append(hStr)
        out.append("\" style=\"background-color:currentColor\"/>")
      }

    case .substack(let rows):
      let subCtx = Context(
        displayStyle: false,
        scriptLevel: max(context.scriptLevel, 1),
        mathFont: context.mathFont
      )
      out.append("<mstyle scriptlevel=\"1\">")
      emitGridTable(
        rows: rows,
        colCount: 1,
        columnAlignAttr: nil,
        cellStyle: nil,
        baseRowSpacingEm: 0.1,
        defaultRowSpacing: "0.1em",
        cellContext: subCtx,
        into: &out
      )
      out.append("</mstyle>")

    case .table(let kind, let rows):
      emitTable(kind: kind, rows: rows, context: context, into: &out)

    case .taggedEquation(let content, let tag, let parenthesized):
      out.append("<mtable class=\"tex-tagged-equation\" columnalign=\"center right\"><mtr>")
      if context.displayStyle {
        out.append("<mtd displaystyle=\"true\" scriptlevel=\"0\">")
      } else {
        out.append("<mtd>")
      }
      emitChildren(content, context: context, into: &out)
      out.append("</mtd><mtd class=\"tex-eqn-tag\"><mtext>")
      if parenthesized {
        out.append("(")
        out.appendEscapedXML(tag)
        out.append(")")
      } else {
        out.appendEscapedXML(tag)
      }
      out.append("</mtext></mtd></mtr></mtable>")

    case .pmod(let arg):
      out.append("<mrow><mspace width=\"0.5em\"/><mo stretchy=\"false\">(</mo><mi>mod</mi><mspace width=\"0.3333em\"/>")
      emitChildren(arg, context: context, into: &out)
      out.append("<mo stretchy=\"false\">)</mo></mrow>")

    case .mod:
      out.append("<mrow><mspace width=\"0.6667em\"/><mi>mod</mi><mspace width=\"0.3333em\"/></mrow>")

    case .mathClass(_, let inner):
      emitSingle(inner, context: context, suppressLspace: true, suppressRspace: true, into: &out)
    }
  }

  // MARK: - Atom Classification & Inter-Atom Spacing

  private enum TeXAtomSpacing {
    case none
    case thin
    case thinNonScript
    case mediumNonScript
    case thickNonScript
  }

  private static func isExplicitMathClass(_ node: TeXNode) -> Bool {
    switch node {
    case .mathClass:
      return true
    case .scripts(let base, _, _, _):
      return isExplicitMathClass(base)
    case .overUnder(let base, _, _):
      return isExplicitMathClass(base)
    case .mathFont(_, let inner), .color(_, let inner), .mathStyle(_, let inner):
      return isExplicitMathClass(inner)
    case .row(let children):
      for child in children {
        if isExplicitMathClass(child) {
          return true
        }
      }
      return false
    default:
      return false
    }
  }

  private static func atomClass(of node: TeXNode) -> TeXAtomClass? {
    switch node {
    case .empty, .space, .strut:
      return nil
    case .mathClass(let cls, _):
      return cls
    case .scripts(let base, _, _, _):
      return atomClass(of: base) ?? .ord
    case .overUnder(let base, _, _):
      return atomClass(of: base) ?? .ord
    case .mathFont(_, let inner), .color(_, let inner), .mathStyle(_, let inner):
      return atomClass(of: inner) ?? .ord
    case .group, .identifier, .number, .text, .fraction, .sqrt, .accent,
      .phantom, .boxed, .cancel, .raiseBox, .rule, .substack, .table,
      .taggedEquation, .pmod, .mod, .row:
      return .ord
    case .delimited:
      return .inner
    case .namedFunction:
      return .op
    case .operator_(let text, _, let fence, let form, let largeOp, _, _, _, _):
      if largeOp {
        return .op
      }
      if fence == true {
        if form == .prefix { return .open }
        if form == .postfix { return .close }
        return .ord
      }
      if form == .infix {
        return .rel
      }
      if TeXSymbols.isPunctuationOperatorGlyph(text) {
        return .punct
      }
      if TeXSymbols.isBinaryOperatorGlyph(text) {
        return .bin
      }
      if TeXSymbols.isRelationalOperatorGlyph(text)
        || utf8LastScalarValue(text) == 0x0338
      {
        return .rel
      }
      return .ord
    }
  }

  /// Standard TeX inter-atom spacing table (The TeXbook, Ch. 18, p. 170).
  private static func interAtomSpacing(
    left: TeXAtomClass,
    right: TeXAtomClass,
    inScriptStyle: Bool
  ) -> String? {
    let entry: TeXAtomSpacing
    switch (left, right) {
    case (.ord, .op), (.op, .ord), (.op, .op), (.close, .op), (.inner, .op):
      entry = .thin
    case (.ord, .inner), (.op, .inner), (.close, .inner),
      (.punct, .ord), (.punct, .op), (.punct, .rel), (.punct, .open),
      (.punct, .close), (.punct, .punct), (.punct, .inner),
      (.inner, .ord), (.inner, .open), (.inner, .punct), (.inner, .inner):
      entry = .thinNonScript
    case (.ord, .bin), (.close, .bin), (.inner, .bin),
      (.bin, .ord), (.bin, .op), (.bin, .open), (.bin, .inner):
      entry = .mediumNonScript
    case (.ord, .rel), (.op, .rel), (.close, .rel), (.inner, .rel),
      (.rel, .ord), (.rel, .op), (.rel, .open), (.rel, .inner):
      entry = .thickNonScript
    default:
      entry = .none
    }

    switch entry {
    case .none:
      return nil
    case .thin:
      return "0.1667em"
    case .thinNonScript:
      return inScriptStyle ? nil : "0.1667em"
    case .mediumNonScript:
      return inScriptStyle ? nil : "0.2222em"
    case .thickNonScript:
      return inScriptStyle ? nil : "0.2778em"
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
    into out: inout TeXByteBuffer
  ) {
    if let font = context.mathFont {
      if font == .roman {
        if utf8ScalarCount(text) == 1 {
          out.append("<mi mathvariant=\"normal\">")
          out.appendEscapedXML(text)
          out.append("</mi>")
        } else {
          out.append("<mi>")
          out.appendEscapedXML(text)
          out.append("</mi>")
        }
        return
      }
      let mapped = applyMathFont(text, font: font)
      if !utf8Equals(mapped, text) {
        out.append("<mi>")
        out.appendEscapedXML(mapped)
        out.append("</mi>")
        return
      }
      if font == .bold || font == .boldItalic {
        out.append("<mi style=\"font-weight:bold\">")
        out.appendEscapedXML(text)
        out.append("</mi>")
        return
      }
    }

    if upright && utf8ScalarCount(text) == 1 {
      out.append("<mi mathvariant=\"normal\">")
      out.appendEscapedXML(text)
      out.append("</mi>")
    } else {
      out.append("<mi>")
      out.appendEscapedXML(text)
      out.append("</mi>")
    }
  }

  private static func emitNumber(_ digits: String, context: Context, into out: inout TeXByteBuffer) {
    if let font = context.mathFont, font != .roman, font != .italic {
      let mapped = applyMathFont(digits, font: font)
      out.append("<mn>")
      out.appendEscapedXML(mapped)
      out.append("</mn>")
      return
    }
    out.append("<mn>")
    out.appendEscapedXML(digits)
    out.append("</mn>")
  }

  private static func emitOperator(
    _ text: String,
    stretchy: Bool?,
    fence: Bool?,
    form: TeXOperatorForm?,
    largeOp: Bool,
    movableLimits: Bool?,
    minSize: String?,
    maxSize: String?,
    symmetric: Bool?,
    lspace: String? = nil,
    rspace: String? = nil,
    context: Context,
    into out: inout TeXByteBuffer
  ) {
    var displayText = text
    var boldStyle = false
    if let font = context.mathFont {
      let mapped = applyMathFont(text, font: font)
      if !utf8Equals(mapped, text) {
        displayText = mapped
      } else if font == .bold || font == .boldItalic {
        boldStyle = true
      }
    }

    out.append("<mo")
    if let stretchy {
      out.append(" stretchy=\"")
      out.append(stretchy ? "true" : "false")
      out.append("\"")
    }
    if let fence {
      out.append(" fence=\"")
      out.append(fence ? "true" : "false")
      out.append("\"")
    }
    if let form {
      out.append(" form=\"")
      out.append(form.rawName)
      out.append("\"")
    }
    if largeOp {
      out.append(" largeop=\"true\"")
    }
    if let movableLimits {
      out.append(" movablelimits=\"")
      out.append(movableLimits ? "true" : "false")
      out.append("\"")
    }
    if let minSize {
      out.append(" minsize=\"")
      out.appendEscapedXML(minSize)
      out.append("\"")
    }
    if let maxSize {
      out.append(" maxsize=\"")
      out.appendEscapedXML(maxSize)
      out.append("\"")
    }
    if let symmetric {
      out.append(" symmetric=\"")
      out.append(symmetric ? "true" : "false")
      out.append("\"")
    }
    if let lspace {
      out.append(" lspace=\"")
      out.append(lspace)
      out.append("\"")
    }
    if let rspace {
      out.append(" rspace=\"")
      out.append(rspace)
      out.append("\"")
    }
    if boldStyle {
      out.append(" style=\"font-weight:bold\"")
    }
    out.append(">")
    out.appendEscapedXML(displayText)
    out.append("</mo>")
  }

  private static func emitText(
    _ text: String,
    style: TeXTextStyle,
    into out: inout TeXByteBuffer
  ) {
    out.append("<mtext")
    switch style {
    case .normal: break
    case .roman: out.append(" style=\"font-family:serif\"")
    case .bold: out.append(" style=\"font-weight:bold\"")
    case .italic: out.append(" style=\"font-style:italic\"")
    case .monospace: out.append(" style=\"font-family:monospace\"")
    case .sansSerif: out.append(" style=\"font-family:sans-serif\"")
    }
    out.append(">")

    // Convert leading and trailing ASCII spaces to U+00A0 so browsers do not collapse
    // boundary spaces in `<mtext>`.
    let bytes = Array(text.utf8)
    if !bytes.isEmpty {
      let hasLeadingSpace = bytes[0] == 0x20
      let hasTrailingSpace = bytes.count > 1 && bytes[bytes.count - 1] == 0x20
      if hasLeadingSpace || hasTrailingSpace {
        let start = hasLeadingSpace ? 1 : 0
        let end = hasTrailingSpace ? bytes.count - 1 : bytes.count
        if hasLeadingSpace {
          out.append("\u{00A0}")
        }
        if start < end {
          out.appendEscapedXML(String(decoding: bytes[start..<end], as: UTF8.self))
        }
        if hasTrailingSpace {
          out.append("\u{00A0}")
        }
      } else {
        out.appendEscapedXML(text)
      }
    }
    out.append("</mtext>")
  }

  private static func applyMathFont(_ text: String, font: TeXMathFont) -> String {
    let bytes = Array(text.utf8)
    var out = TeXByteBuffer(capacity: bytes.count + 8)
    var pos = 0
    while pos < bytes.count {
      let decoded = utf8DecodeScalar(in: bytes, at: pos)
      pos = decoded.nextIndex
      if let mapped = TeXSymbols.mapMathFont(decoded.value, font: font) {
        out.appendScalar(mapped)
      } else {
        out.appendScalar(decoded.value)
      }
    }
    return out.build()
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
    into out: inout TeXByteBuffer
  ) {
    let isDisplayFraction: Bool
    let isTextFraction: Bool
    let numeratorAlign: TeXColumnAlign?
    switch style {
    case .display:
      isDisplayFraction = true
      isTextFraction = false
      numeratorAlign = nil
    case .continued(let align):
      isDisplayFraction = true
      isTextFraction = false
      numeratorAlign = align == .center ? nil : align
    case .text:
      isDisplayFraction = false
      isTextFraction = true
      numeratorAlign = nil
    case .normal:
      isDisplayFraction = false
      isTextFraction = false
      numeratorAlign = nil
    }

    let innerScriptLevel: Int
    if isDisplayFraction {
      innerScriptLevel = 0
    } else if isTextFraction {
      innerScriptLevel = 1
    } else {
      innerScriptLevel = context.displayStyle ? 0 : min(context.scriptLevel + 1, 2)
    }
    let innerCtx = Context(
      displayStyle: false,
      scriptLevel: innerScriptLevel,
      mathFont: context.mathFont
    )

    if isDisplayFraction {
      out.append("<mstyle displaystyle=\"true\" scriptlevel=\"0\">")
    } else if isTextFraction {
      out.append("<mstyle displaystyle=\"false\" scriptlevel=\"0\">")
    }

    let hasFences: Bool
    switch (open, close) {
    case (.none, .none): hasFences = false
    default: hasFences = true
    }
    if hasFences {
      out.append("<mrow>")
      if let open {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">")
        out.appendEscapedXML(open)
        out.append("</mo>")
      }
    }

    out.append("<mfrac")
    if let lineThickness {
      out.append(" linethickness=\"")
      out.appendEscapedXML(lineThickness)
      out.append("\"")
    }
    if let numeratorAlign {
      out.append(" numalign=\"")
      out.append(numeratorAlign.rawName)
      out.append("\"")
    }
    out.append(">")

    if let numeratorAlign {
      out.append("<mrow style=\"text-align:")
      out.append(numeratorAlign.rawName)
      out.append("\">")
      emitChildren(numerator, context: innerCtx, into: &out)
      out.append("</mrow>")
    } else {
      emitSingle(numerator, context: innerCtx, into: &out)
    }
    emitSingle(denominator, context: innerCtx, into: &out)

    out.append("</mfrac>")

    if hasFences {
      if let close {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">")
        out.appendEscapedXML(close)
        out.append("</mo>")
      }
      out.append("</mrow>")
    }

    if isDisplayFraction || isTextFraction {
      out.append("</mstyle>")
    }
  }

  private static func overrideMovableLimits(_ node: TeXNode, to value: Bool) -> TeXNode {
    switch node {
    case .operator_(
      let text, let stretchy, let fence, let form,
      let largeOp, _, let minSize, let maxSize, let symmetric
    ) where largeOp:
      return .operator_(
        text, stretchy: stretchy, fence: fence, form: form,
        largeOp: largeOp, movableLimits: value,
        minSize: minSize, maxSize: maxSize, symmetric: symmetric)
    case .mathClass(let cls, let inner) where cls == .op:
      return .mathClass(cls, overrideMovableLimits(inner, to: value))
    case .mathFont(let font, let inner):
      return .mathFont(font, overrideMovableLimits(inner, to: value))
    default:
      return node
    }
  }

  private static func emitScripts(
    base: TeXNode,
    sub: TeXNode?,
    sup: TeXNode?,
    limits: TeXLimitsMode,
    suppressLspace: Bool = false,
    suppressRspace: Bool = false,
    forceInfixForm: Bool = false,
    context: Context,
    into out: inout TeXByteBuffer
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
    switch limits {
    case .limits, .noLimits:
      adjustedBase = overrideMovableLimits(base, to: false)
    case .default:
      adjustedBase = base
    }

    let scriptCtx = Context(
      displayStyle: false,
      scriptLevel: min(context.scriptLevel + 1, 2),
      mathFont: context.mathFont
    )

    switch (sub, sup) {
    case (let s?, let p?):
      let openTag = useUnderOver ? "<munderover>" : "<msubsup>"
      let closeTag = useUnderOver ? "</munderover>" : "</msubsup>"
      out.append(openTag)
      emitSingle(
        adjustedBase, context: context,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        into: &out)
      emitSingle(s, context: scriptCtx, into: &out)
      emitSingle(p, context: scriptCtx, into: &out)
      out.append(closeTag)
    case (let s?, nil):
      let openTag = useUnderOver ? "<munder>" : "<msub>"
      let closeTag = useUnderOver ? "</munder>" : "</msub>"
      out.append(openTag)
      emitSingle(
        adjustedBase, context: context,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        into: &out)
      emitSingle(s, context: scriptCtx, into: &out)
      out.append(closeTag)
    case (nil, let p?):
      let openTag = useUnderOver ? "<mover>" : "<msup>"
      let closeTag = useUnderOver ? "</mover>" : "</msup>"
      out.append(openTag)
      emitSingle(
        adjustedBase, context: context,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        into: &out)
      emitSingle(p, context: scriptCtx, into: &out)
      out.append(closeTag)
    case (nil, nil):
      emitSingle(
        adjustedBase, context: context,
        suppressLspace: suppressLspace, suppressRspace: suppressRspace,
        forceInfixForm: forceInfixForm,
        into: &out)
    }
  }

  // MARK: - Tables & Environments

  private static func maxCellCount(in rows: [TeXTableRow]) -> Int {
    var best = 0
    for row in rows {
      if row.cells.count > best {
        best = row.cells.count
      }
    }
    return best
  }

  private static func emitGridTable(
    rows: [TeXTableRow],
    colCount: Int,
    columnAlignAttr: String?,
    cellStyle: String?,
    baseRowSpacingEm: Double,
    defaultRowSpacing: String?,
    cellContext: Context,
    into out: inout TeXByteBuffer
  ) {
    out.append("<mtable")
    if let columnAlignAttr {
      out.append(" columnalign=\"")
      out.append(columnAlignAttr)
      out.append("\"")
    }
    if let rowSpacing = resolveRowSpacing(
      rows: rows, baseEm: baseRowSpacingEm, defaultValue: defaultRowSpacing)
    {
      out.append(" rowspacing=\"")
      out.append(rowSpacing)
      out.append("\"")
    }
    out.append(">")

    var mtdOpen = TeXByteBuffer(capacity: 64)
    mtdOpen.append("<mtd")
    if cellContext.displayStyle {
      mtdOpen.append(" displaystyle=\"true\" scriptlevel=\"0\"")
    }
    if let cellStyle {
      mtdOpen.append(" style=\"")
      mtdOpen.append(cellStyle)
      mtdOpen.append("\"")
    }
    mtdOpen.append(">")
    let mtdOpenBytes = mtdOpen.bytes

    for row in rows {
      out.append("<mtr>")
      var c = 0
      while c < colCount {
        out.bytes.append(contentsOf: mtdOpenBytes)
        if c < row.cells.count {
          emitChildren(row.cells[c], context: cellContext, into: &out)
        }
        out.append("</mtd>")
        c += 1
      }
      out.append("</mtr>")
    }
    out.append("</mtable>")
  }

  private static func emitTable(
    kind: TeXEnvironmentKind,
    rows: [TeXTableRow],
    context: Context,
    into out: inout TeXByteBuffer
  ) {
    switch kind {
    case .matrix(let open, let close, let small):
      let cellCtx = Context(
        displayStyle: false,
        scriptLevel: small ? 1 : 0,
        mathFont: context.mathFont
      )
      let hasFences: Bool
      switch (open, close) {
      case (.none, .none): hasFences = false
      default: hasFences = true
      }
      if hasFences {
        out.append("<mrow>")
      }
      if let open {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">")
        out.appendEscapedXML(open)
        out.append("</mo>")
      }
      if small {
        out.append("<mstyle scriptlevel=\"1\">")
      }
      let colCount = maxCellCount(in: rows)
      emitGridTable(
        rows: rows,
        colCount: colCount,
        columnAlignAttr: nil,
        cellStyle: nil,
        baseRowSpacingEm: small ? 0.1 : 0.16,
        defaultRowSpacing: small ? "0.1em" : nil,
        cellContext: cellCtx,
        into: &out
      )
      if small {
        out.append("</mstyle>")
      }
      if let close {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">")
        out.appendEscapedXML(close)
        out.append("</mo>")
      }
      if hasFences {
        out.append("</mrow>")
      }

    case .cases(let display, let right):
      let cellCtx = Context(displayStyle: display, scriptLevel: 0, mathFont: context.mathFont)
      out.append("<mrow>")
      if !right {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"prefix\">{</mo>")
      }
      let colCount = max(1, maxCellCount(in: rows))
      let colAlignAttr = utf8Join(Array(repeating: "left", count: colCount), separator: " ")
      emitGridTable(
        rows: rows,
        colCount: colCount,
        columnAlignAttr: colAlignAttr,
        cellStyle: "text-align:left",
        baseRowSpacingEm: 0.16,
        defaultRowSpacing: nil,
        cellContext: cellCtx,
        into: &out
      )
      if right {
        out.append("<mo stretchy=\"true\" fence=\"true\" form=\"postfix\">}</mo>")
      }
      out.append("</mrow>")

    case .aligned(let numbered, _):
      emitNumberedOrAlignedTable(
        rows: rows, numbered: numbered, alternatingAlign: true, context: context, into: &out)

    case .gathered(let numbered, _):
      emitNumberedOrAlignedTable(
        rows: rows, numbered: numbered, alternatingAlign: false, context: context, into: &out)

    case .equation(let numbered):
      let cellCtx = Context(displayStyle: true, scriptLevel: 0, mathFont: context.mathFont)
      let row =
        rows.first
        ?? TeXTableRow(cells: [.empty], spacingAfterEm: nil, tag: .none, hlineAfter: .none)
      let content = row.cells.first ?? .empty
      let resolvedTag: (text: String, isAuto: Bool)?
      switch row.tag {
      case .explicit(let label, let paren):
        resolvedTag = (paren ? utf8Concat("(", label, ")") : label, false)
      case .suppressed:
        resolvedTag = nil
      case .none, .auto:
        resolvedTag = numbered ? ("(1)", true) : nil
      }
      if let tag = resolvedTag {
        out.append(
          "<mtable class=\"tex-tagged-equation\" columnalign=\"center right\"><mtr><mtd displaystyle=\"true\" scriptlevel=\"0\">"
        )
        emitChildren(content, context: cellCtx, into: &out)
        out.append("</mtd><mtd class=\"")
        out.append(tag.isAuto ? "tex-eqn-num" : "tex-eqn-tag")
        out.append("\"><mtext>")
        out.appendEscapedXML(tag.text)
        out.append("</mtext></mtd></mtr></mtable>")
      } else {
        out.append("<mstyle displaystyle=\"true\" scriptlevel=\"0\">")
        emitChildren(content, context: cellCtx, into: &out)
        out.append("</mstyle>")
      }

    case .array(
      let alignments, let columnLines, let leftBorder, let rightBorder, let topBorder,
      let bottomBorder
    ):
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
      let cellCtx = Context(
        displayStyle: false,
        scriptLevel: max(context.scriptLevel, 1),
        mathFont: context.mathFont
      )
      out.append("<mstyle scriptlevel=\"1\">")
      emitGridTable(
        rows: rows,
        colCount: 1,
        columnAlignAttr: alignment.rawName,
        cellStyle: utf8Concat("text-align:", alignment.rawName),
        baseRowSpacingEm: 0.1,
        defaultRowSpacing: "0.1em",
        cellContext: cellCtx,
        into: &out
      )
      out.append("</mstyle>")
    }
  }

  private static func emitNumberedOrAlignedTable(
    rows: [TeXTableRow],
    numbered: Bool,
    alternatingAlign: Bool,
    context: Context,
    into out: inout TeXByteBuffer
  ) {
    let cellCtx = Context(displayStyle: true, scriptLevel: 0, mathFont: context.mathFont)
    var autoNumber = 0
    var resolvedTags: [(text: String, isAuto: Bool)?] = []
    resolvedTags.reserveCapacity(rows.count)
    var hasAnyTag = false
    for row in rows {
      switch row.tag {
      case .explicit(let label, let paren):
        resolvedTags.append((paren ? utf8Concat("(", label, ")") : label, false))
        hasAnyTag = true
      case .suppressed:
        resolvedTags.append(nil)
      case .none, .auto:
        if numbered {
          autoNumber += 1
          resolvedTags.append((utf8Concat("(", utf8IntToString(autoNumber), ")"), true))
          hasAnyTag = true
        } else {
          resolvedTags.append(nil)
        }
      }
    }

    let dataCols = max(1, maxCellCount(in: rows))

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

    out.append("<mtable columnalign=\"")
    out.append(utf8Join(colAligns, separator: " "))
    out.append("\"")
    if let rowSpacing = resolveRowSpacing(rows: rows, baseEm: 0.25) {
      out.append(" rowspacing=\"")
      out.append(rowSpacing)
      out.append("\"")
    }
    out.append(">")

    for rIdx in 0..<rows.count {
      let row = rows[rIdx]
      out.append("<mtr>")
      for c in 0..<dataCols {
        out.append("<mtd displaystyle=\"true\" scriptlevel=\"0\" style=\"text-align:")
        out.append(colAligns[c])
        out.append("\">")
        if c < row.cells.count {
          emitChildren(row.cells[c], context: cellCtx, into: &out)
        }
        out.append("</mtd>")
      }
      if hasAnyTag {
        if let tag = resolvedTags[rIdx] {
          out.append("<mtd class=\"")
          out.append(tag.isAuto ? "tex-eqn-num" : "tex-eqn-tag")
          out.append("\" style=\"text-align:right\"><mtext>")
          out.appendEscapedXML(tag.text)
          out.append("</mtext></mtd>")
        } else {
          out.append("<mtd></mtd>")
        }
      }
      out.append("</mtr>")
    }

    out.append("</mtable>")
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
    into out: inout TeXByteBuffer
  ) {
    let cellCtx = Context(displayStyle: false, scriptLevel: 0, mathFont: context.mathFont)
    let colCount = alignments.count

    var colAlignParts: [String] = []
    colAlignParts.reserveCapacity(colCount)
    for align in alignments {
      colAlignParts.append(align.rawName)
    }

    var tableStyles: [String] = []
    if leftBorder != .none {
      tableStyles.append(utf8Concat("border-left:1px ", leftBorder.rawName, " currentColor"))
    }
    if rightBorder != .none {
      tableStyles.append(utf8Concat("border-right:1px ", rightBorder.rawName, " currentColor"))
    }
    if topBorder != .none {
      tableStyles.append(utf8Concat("border-top:1px ", topBorder.rawName, " currentColor"))
    }
    if bottomBorder != .none {
      tableStyles.append(utf8Concat("border-bottom:1px ", bottomBorder.rawName, " currentColor"))
    }

    out.append("<mtable columnalign=\"")
    out.append(utf8Join(colAlignParts, separator: " "))
    out.append("\"")

    var hasColumnLine = false
    for line in columnLines {
      if line != .none {
        hasColumnLine = true
        break
      }
    }
    if hasColumnLine {
      var colLineParts: [String] = []
      colLineParts.reserveCapacity(columnLines.count)
      for line in columnLines {
        colLineParts.append(line.rawName)
      }
      out.append(" columnlines=\"")
      out.append(utf8Join(colLineParts, separator: " "))
      out.append("\"")
    }

    if rows.count > 1 {
      var hasRowLine = false
      for i in 0..<(rows.count - 1) {
        if rows[i].hlineAfter != .none {
          hasRowLine = true
          break
        }
      }
      if hasRowLine {
        var rowLineParts: [String] = []
        rowLineParts.reserveCapacity(rows.count - 1)
        for i in 0..<(rows.count - 1) {
          rowLineParts.append(rows[i].hlineAfter.rawName)
        }
        out.append(" rowlines=\"")
        out.append(utf8Join(rowLineParts, separator: " "))
        out.append("\"")
      }
    }

    if let rowSpacing = resolveRowSpacing(rows: rows, baseEm: 0.16) {
      out.append(" rowspacing=\"")
      out.append(rowSpacing)
      out.append("\"")
    }

    if !tableStyles.isEmpty {
      out.append(" style=\"")
      out.append(utf8Join(tableStyles, separator: ";"))
      out.append("\"")
    }
    out.append(">")

    for rIdx in 0..<rows.count {
      let row = rows[rIdx]
      out.append("<mtr>")
      let hasRowLineBelow = (rIdx + 1 < rows.count) && (row.hlineAfter != .none)
      for c in 0..<colCount {
        out.append("<mtd style=\"text-align:")
        out.append(alignments[c].rawName)
        if c < columnLines.count && columnLines[c] != .none {
          out.append(";border-right:1px ")
          out.append(columnLines[c].rawName)
          out.append(" currentColor")
        }
        if hasRowLineBelow {
          out.append(";border-bottom:1px ")
          out.append(row.hlineAfter.rawName)
          out.append(" currentColor")
        }
        out.append("\">")
        if c < row.cells.count {
          emitChildren(row.cells[c], context: cellCtx, into: &out)
        }
        out.append("</mtd>")
      }
      out.append("</mtr>")
    }

    out.append("</mtable>")
  }

  private static func resolveRowSpacing(
    rows: [TeXTableRow],
    baseEm: Double,
    defaultValue: String? = nil
  ) -> String? {
    buildRowSpacing(rows: rows, baseEm: baseEm) ?? defaultValue
  }

  private static func buildRowSpacing(rows: [TeXTableRow], baseEm: Double) -> String? {
    guard rows.count > 1 else { return nil }
    var hasExplicitSpacing = false
    for i in 0..<(rows.count - 1) {
      if rows[i].spacingAfterEm != nil {
        hasExplicitSpacing = true
        break
      }
    }
    guard hasExplicitSpacing else {
      return nil
    }
    var parts: [String] = []
    parts.reserveCapacity(rows.count - 1)
    for i in 0..<(rows.count - 1) {
      let gap = baseEm + (rows[i].spacingAfterEm ?? 0.0)
      let clamped = min(max(gap, -20.0), 20.0 + baseEm)
      parts.append(TeXSymbols.formatEm(clamped))
    }
    return utf8Join(parts, separator: " ")
  }
}
