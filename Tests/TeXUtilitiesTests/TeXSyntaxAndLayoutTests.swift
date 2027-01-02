import TeXUtilities
import XCTest

final class TeXSyntaxAndLayoutTests: XCTestCase {
  func testEquationRejectsHorizontalRulesAndMisplacedArrayRules() throws {
    let invalidRuleInputs = [
      #"\begin{equation}a\hline b\end{equation}"#,
      #"\begin{equation}\hline a\end{equation}"#,
      #"\begin{equation*}a\hline b\end{equation*}"#,
      #"\begin{equation*}a\hline\end{equation*}"#,
      #"\begin{array}{c}a\hline b\end{array}"#,
      #"\begin{array}{cc}a&\hline b\end{array}"#,
      #"\begin{array}{c}a\hline\end{array}"#,
      #"\begin{array}{c}{}\hline b\end{array}"#,
    ]
    for source in invalidRuleInputs {
      XCTAssertThrowsError(try TeXRenderer.render(source, displayMode: true), "Expected error for \(source)") { err in
        XCTAssertEqual(err as? TeXError, .unexpectedToken("\\hline"), "Wrong error for \(source): \(err)")
      }
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\begin{equation}a\\b\end{equation}"#, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .unexpectedToken("\\\\"))
    }
    XCTAssertThrowsError(try TeXRenderer.render(#"\begin{equation}a&b\end{equation}"#, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .unexpectedToken("&"))
    }

    let validArray = try TeXRenderer.render(
      #"\begin{array}{c}\hline a\\\hline b\\\hline\end{array}"#,
      displayMode: true
    )
    XCTAssertTrue(validArray.contains(#"rowlines="solid""#))
    XCTAssertTrue(validArray.contains("border-top:1px solid currentColor"))
    XCTAssertTrue(validArray.contains("border-bottom:1px solid currentColor"))
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: validArray), 2)
  }

  func testUnbracedTextArgumentsRejectStructuralTokens() throws {
    let missingArgCases: [(String, String)] = [
      (#"\text}"#, "\\text"),
      (#"\begin{matrix}a&\text&b\end{matrix}"#, "\\text"),
      (#"\textbf}"#, "\\textbf"),
      (#"\text^2"#, "\\text"),
      (#"\text_1"#, "\\text"),
      (#"\text'"#, "\\text"),
    ]
    for (source, command) in missingArgCases {
      XCTAssertThrowsError(try TeXRenderer.render(source), "Expected error for \(source)") { err in
        XCTAssertEqual(err as? TeXError, .missingArgument(command), "Wrong error for \(source): \(err)")
      }
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\text$"#)) { err in
      XCTAssertEqual(err as? TeXError, .unexpectedToken("$"))
    }

    let escaped = try TeXRenderer.render(#"\text\} + \text\{ + \text\& + \text\$ + \text\_ + \text~ + \text a + \text\alpha"#)
    XCTAssertTrue(escaped.contains("<mtext>}</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>{</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>&amp;</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>$</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>_</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>\u{00A0}</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>a</mtext>"))
    XCTAssertTrue(escaped.contains("<mtext>α</mtext>"))

    let nestedUnbraced = try TeXRenderer.render(#"\textbf\textit{hi}"#)
    XCTAssertTrue(nestedUnbraced.contains(#"<mtext style="font-style:italic">hi</mtext>"#))
  }

  func testContinuedFractionOptionalAlignment() throws {
    let left = try TeXRenderer.render(#"\cfrac[l]{a}{b}"#)
    XCTAssertEqual(
      left,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mstyle displaystyle="true" scriptlevel="0"><mfrac numalign="left"><mrow style="text-align:left"><mi>a</mi></mrow><mi>b</mi></mfrac></mstyle></math>"#
    )

    let right = try TeXRenderer.render(#"\cfrac[r]{a}{b}"#)
    XCTAssertEqual(
      right,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mstyle displaystyle="true" scriptlevel="0"><mfrac numalign="right"><mrow style="text-align:right"><mi>a</mi></mrow><mi>b</mi></mfrac></mstyle></math>"#
    )

    let centeredExplicit = try TeXRenderer.render(#"\cfrac[c]{a}{b}"#)
    let centeredDefault = try TeXRenderer.render(#"\cfrac{a}{b}"#)
    XCTAssertEqual(centeredExplicit, centeredDefault)
    XCTAssertEqual(
      centeredDefault,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mstyle displaystyle="true" scriptlevel="0"><mfrac><mi>a</mi><mi>b</mi></mfrac></mstyle></math>"#
    )

    let trimmedMulti = try TeXRenderer.render(#"\cfrac[ l ]{a+1}{b+2}"#)
    XCTAssertTrue(trimmedMulti.contains(#"<mfrac numalign="left"><mrow style="text-align:left"><mi>a</mi><mo>+</mo><mn>1</mn></mrow><mrow><mi>b</mi><mo>+</mo><mn>2</mn></mrow></mfrac>"#))

    for invalid in [#"\cfrac[x]{a}{b}"#, #"\cfrac[]{a}{b}"#, #"\cfrac[lr]{a}{b}"#] {
      XCTAssertThrowsError(try TeXRenderer.render(invalid), "Expected error for \(invalid)") { err in
        guard case TeXError.unexpectedToken = err else {
          XCTFail("Expected unexpectedToken for \(invalid), got \(err)")
          return
        }
      }
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\cfrac[l{a}{b}"#)) { err in
      XCTAssertEqual(err as? TeXError, .unclosedGroup)
    }
  }

  func testDisplayFractionAndBinomialChildMathStyle() throws {
    let dfracLimit = try TeXRenderer.render(#"\dfrac{\lim_n x}{1}"#)
    let displayFracLimit = try TeXRenderer.render(#"\displaystyle\frac{\lim_n x}{1}"#)
    XCTAssertEqual(dfracLimit, displayFracLimit)
    XCTAssertTrue(dfracLimit.contains("<msub><mi>lim</mi><mi>n</mi></msub>"))
    XCTAssertFalse(dfracLimit.contains("<munder>"))

    let cfracLimit = try TeXRenderer.render(#"\cfrac{\lim_n x}{1}"#)
    XCTAssertEqual(cfracLimit, displayFracLimit)
    XCTAssertTrue(cfracLimit.contains("<msub><mi>lim</mi><mi>n</mi></msub>"))
    XCTAssertFalse(cfracLimit.contains("<munder>"))

    let dfracOverride = try TeXRenderer.render(#"\dfrac{\displaystyle\lim_n x}{1}"#)
    XCTAssertTrue(dfracOverride.contains("<munder><mi>lim</mi><mi>n</mi></munder>"))

    let cfracOverride = try TeXRenderer.render(#"\cfrac{\displaystyle\lim_n x}{1}"#)
    XCTAssertTrue(cfracOverride.contains("<munder><mi>lim</mi><mi>n</mi></munder>"))

    let dbinomSum = try TeXRenderer.render(#"\dbinom{\sum_{i=1}^n i}{k}"#)
    let displayBinomSum = try TeXRenderer.render(#"\displaystyle\binom{\sum_{i=1}^n i}{k}"#)
    XCTAssertEqual(dbinomSum, displayBinomSum)
    XCTAssertTrue(dbinomSum.contains("<msubsup>"))
    XCTAssertFalse(dbinomSum.contains("<munderover>"))

    let dbinomOverride = try TeXRenderer.render(#"\dbinom{\displaystyle\sum_{i=1}^n i}{k}"#)
    XCTAssertTrue(dbinomOverride.contains("<munderover>"))
  }

  func testExplicitMathAtomClassesAndInterAtomSpacing() throws {
    let rel = try TeXRenderer.render(#"a\mathrel{x}b"#)
    let plain = try TeXRenderer.render(#"axb"#)
    XCTAssertNotEqual(rel, plain)
    XCTAssertEqual(
      rel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2778em"/><mi>x</mi><mspace width="0.2778em"/><mi>b</mi></math>"#
    )

    let bin = try TeXRenderer.render(#"a\mathbin{x}b"#)
    XCTAssertEqual(
      bin,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2222em"/><mi>x</mi><mspace width="0.2222em"/><mi>b</mi></math>"#
    )

    let ordPlus = try TeXRenderer.render(#"a\mathord{+}b"#)
    XCTAssertEqual(
      ordPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mo lspace="0em" rspace="0em">+</mo><mi>b</mi></math>"#
    )

    let op = try TeXRenderer.render(#"a\mathop{x}b"#)
    XCTAssertEqual(
      op,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.1667em"/><mi>x</mi><mspace width="0.1667em"/><mi>b</mi></math>"#
    )

    let punct = try TeXRenderer.render(#"a\mathpunct{x}b"#)
    XCTAssertEqual(
      punct,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mi>x</mi><mspace width="0.1667em"/><mi>b</mi></math>"#
    )

    let inner = try TeXRenderer.render(#"a\mathinner{x}b"#)
    XCTAssertEqual(
      inner,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.1667em"/><mi>x</mi><mspace width="0.1667em"/><mi>b</mi></math>"#
    )

    // Binary-operator reclassification rules.
    let leadingBin = try TeXRenderer.render(#"\mathbin{x}b"#)
    XCTAssertFalse(leadingBin.contains("<mspace"))

    let trailingBin = try TeXRenderer.render(#"a\mathbin{x}"#)
    XCTAssertFalse(trailingBin.contains("<mspace"))

    let binAfterOpen = try TeXRenderer.render(#"a\mathopen{x}\mathbin{y}b"#)
    XCTAssertFalse(binAfterOpen.contains("<mspace"))

    let binAfterClose = try TeXRenderer.render(#"a\mathclose{x}\mathbin{y}b"#)
    XCTAssertEqual(
      binAfterClose,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mi>x</mi><mspace width="0.2222em"/><mi>y</mi><mspace width="0.2222em"/><mi>b</mi></math>"#
    )

    let binBeforeClose = try TeXRenderer.render(#"a\mathbin{y}\mathclose{x}"#)
    XCTAssertFalse(binBeforeClose.contains("<mspace"))

    let binAfterRel = try TeXRenderer.render(#"a\mathrel{x}\mathbin{y}b"#)
    XCTAssertEqual(
      binAfterRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2778em"/><mi>x</mi><mspace width="0.2778em"/><mi>y</mi><mi>b</mi></math>"#
    )

    let nativeBinBeforeRel = try TeXRenderer.render(#"a+\mathrel{x}b"#)
    XCTAssertEqual(
      nativeBinBeforeRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mo lspace="0em" rspace="0em">+</mo><mspace width="0.2778em"/><mi>x</mi><mspace width="0.2778em"/><mi>b</mi></math>"#
    )

    let consecutiveRel = try TeXRenderer.render(#"a\mathrel{x}\mathrel{y}b"#)
    XCTAssertEqual(
      consecutiveRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2778em"/><mi>x</mi><mi>y</mi><mspace width="0.2778em"/><mi>b</mi></math>"#
    )

    // Script-style suppression: Rel/Bin/Punct/Inner drop space in script styles, while Ord-Op keeps 3mu.
    let relInSubscript = try TeXRenderer.render(#"z_{a\mathrel{x}b}"#)
    XCTAssertFalse(relInSubscript.contains("<mspace"))

    let binInScriptStyle = try TeXRenderer.render(#"\scriptstyle a\mathbin{x}b"#)
    XCTAssertFalse(binInScriptStyle.contains("<mspace"))

    let punctInScriptScript = try TeXRenderer.render(#"\scriptscriptstyle a\mathpunct{x}b"#)
    XCTAssertFalse(punctInScriptScript.contains("<mspace"))

    let innerInSubscript = try TeXRenderer.render(#"z_{a\mathinner{x}b}"#)
    XCTAssertFalse(innerInSubscript.contains("<mspace"))

    let opInSubscript = try TeXRenderer.render(#"z_{a\mathop{x}b}"#)
    XCTAssertTrue(opInSubscript.contains(#"<mi>a</mi><mspace width="0.1667em"/><mi>x</mi><mspace width="0.1667em"/><mi>b</mi>"#))

    let relInInlineFrac = try TeXRenderer.render(#"\frac{a\mathrel{x}b}{1}"#, displayMode: false)
    XCTAssertFalse(relInInlineFrac.contains("<mspace"))

    let relInDisplayFrac = try TeXRenderer.render(#"\frac{a\mathrel{x}b}{1}"#, displayMode: true)
    XCTAssertTrue(relInDisplayFrac.contains(#"<mspace width="0.2778em"/>"#))

    let relInDfracInline = try TeXRenderer.render(#"\dfrac{a\mathrel{x}b}{1}"#, displayMode: false)
    XCTAssertTrue(relInDfracInline.contains(#"<mspace width="0.2778em"/>"#))
  }

  func testRectangularTableCellLimitIncludesPaddingAndNumbering() throws {
    let colSpec256 = String(repeating: "c", count: 256)
    let array200Rows = #"\begin{array}{\#(colSpec256)}"#
      + Array(repeating: "a", count: 200).joined(separator: #"\\"#)
      + #"\end{array}"#
    XCTAssertThrowsError(try TeXRenderer.render(array200Rows, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    let array195Rows = #"\begin{array}{\#(colSpec256)}"#
      + Array(repeating: "a", count: 195).joined(separator: #"\\"#)
      + #"\end{array}"#
    XCTAssertNoThrow(try TeXRenderer.render(array195Rows, displayMode: true))

    let array196Rows = #"\begin{array}{\#(colSpec256)}"#
      + Array(repeating: "a", count: 196).joined(separator: #"\\"#)
      + #"\end{array}"#
    XCTAssertThrowsError(try TeXRenderer.render(array196Rows, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    // Ragged matrix: 1 wide row of 250 columns + 200 single-cell rows = 201 * 250 = 50,250 cells.
    let wideRow250 = String(repeating: "&", count: 249) + "a"
    let raggedMatrixOver = #"\begin{matrix}"# + wideRow250 + #"\\"#
      + Array(repeating: "a", count: 200).joined(separator: #"\\"#)
      + #"\end{matrix}"#
    XCTAssertThrowsError(try TeXRenderer.render(raggedMatrixOver, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    let raggedMatrixAtLimit = #"\begin{matrix}"# + wideRow250 + #"\\"#
      + Array(repeating: "a", count: 199).joined(separator: #"\\"#)
      + #"\end{matrix}"#
    XCTAssertNoThrow(try TeXRenderer.render(raggedMatrixAtLimit, displayMode: true))

    // Numbering column adds +1 to effective column width: 250 data cols * 200 rows = 50,000,
    // while 251 effective cols * 200 rows = 50,200 exceeds the 50,000 cell bound.
    let alignStarAtLimit = #"\begin{align*}"# + wideRow250 + #"\\"#
      + Array(repeating: "a", count: 199).joined(separator: #"\\"#)
      + #"\end{align*}"#
    XCTAssertNoThrow(try TeXRenderer.render(alignStarAtLimit, displayMode: true))

    let alignNumberedOver = #"\begin{align}"# + wideRow250 + #"\\"#
      + Array(repeating: "a", count: 199).joined(separator: #"\\"#)
      + #"\end{align}"#
    XCTAssertThrowsError(try TeXRenderer.render(alignNumberedOver, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    let alignStarTaggedOver = #"\begin{align*}"# + wideRow250 + #"\tag{1}\\"#
      + Array(repeating: "a", count: 199).joined(separator: #"\\"#)
      + #"\end{align*}"#
    XCTAssertThrowsError(try TeXRenderer.render(alignStarTaggedOver, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    let alignAllSuppressedAtLimit = #"\begin{align}"# + wideRow250 + #"\notag\\"#
      + Array(repeating: #"a\notag"#, count: 199).joined(separator: #"\\"#)
      + #"\end{align}"#
    XCTAssertNoThrow(try TeXRenderer.render(alignAllSuppressedAtLimit, displayMode: true))
  }

  func testRowSpacingAcrossMatricesCasesSubarraysAndSubstack() throws {
    let matrixPlain = try TeXRenderer.render(#"\begin{matrix}a\\b\end{matrix}"#, displayMode: true)
    let matrixSpaced = try TeXRenderer.render(#"\begin{matrix}a\\[2em]b\end{matrix}"#, displayMode: true)
    XCTAssertNotEqual(matrixPlain, matrixSpaced)
    XCTAssertTrue(matrixSpaced.contains(#"<mtable rowspacing="2.16em">"#))

    let matrixNegative = try TeXRenderer.render(#"\begin{matrix}a\\[-0.5em]b\end{matrix}"#, displayMode: true)
    XCTAssertTrue(matrixNegative.contains(#"<mtable rowspacing="-0.34em">"#))

    let smallMatrixSpaced = try TeXRenderer.render(#"\begin{smallmatrix}a\\[1em]b\\c\end{smallmatrix}"#)
    XCTAssertTrue(smallMatrixSpaced.contains(#"<mtable rowspacing="1.1em 0.1em">"#))

    let casesSpaced = try TeXRenderer.render(#"\begin{cases}a\\[1em]b\end{cases}"#, displayMode: true)
    XCTAssertTrue(casesSpaced.contains(#"rowspacing="1.16em""#))

    let subarraySpaced = try TeXRenderer.render(#"\begin{subarray}{l}a\\[1em]b\end{subarray}"#, displayMode: true)
    XCTAssertTrue(subarraySpaced.contains(#"<mtable columnalign="left" rowspacing="1.1em">"#))

    let substackPlain = try TeXRenderer.render(#"\substack{a\\b}"#)
    let substackSpaced = try TeXRenderer.render(#"\substack{a\\[2em]b}"#)
    XCTAssertNotEqual(substackPlain, substackSpaced)
    XCTAssertTrue(substackPlain.contains(#"<mtable rowspacing="0.1em">"#))
    XCTAssertTrue(substackSpaced.contains(#"<mtable rowspacing="2.1em">"#))

    let substackNegativeMulti = try TeXRenderer.render(#"\substack{a\\[-0.5em]b\\c}"#)
    XCTAssertTrue(substackNegativeMulti.contains(#"<mtable rowspacing="-0.4em 0.1em">"#))
  }

  func testExplicitlyEmptyFinalRowsPreservedWhileTrailingBreaksSuppressed() throws {
    let matrixExplicitEmpty = try TeXRenderer.render(#"\begin{matrix}a\\{}\end{matrix}"#, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: matrixExplicitEmpty), 2)

    let matrixTrailingBreak = try TeXRenderer.render(#"\begin{matrix}a\\\end{matrix}"#, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: matrixTrailingBreak), 1)

    let matrixTrailingBreakSpace = try TeXRenderer.render(#"\begin{matrix}a\\ \end{matrix}"#, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: matrixTrailingBreakSpace), 1)

    let substackExplicitEmpty = try TeXRenderer.render(#"\substack{a\\{}}"#)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: substackExplicitEmpty), 2)

    let substackTrailingBreak = try TeXRenderer.render(#"\substack{a\\}"#)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: substackTrailingBreak), 1)

    let arrayRuleThenExplicitEmpty = try TeXRenderer.render(
      #"\begin{array}{c}a\\\hline{}\end{array}"#,
      displayMode: true
    )
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: arrayRuleThenExplicitEmpty), 2)
    XCTAssertTrue(arrayRuleThenExplicitEmpty.contains(#"rowlines="solid""#))

    let arrayTrailingRule = try TeXRenderer.render(
      #"\begin{array}{c}a\\\hline\end{array}"#,
      displayMode: true
    )
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: arrayTrailingRule), 1)
    XCTAssertTrue(arrayTrailingRule.contains("border-bottom:1px solid currentColor"))
  }

  func testEquationTagsRejectDuplicatesAndNonTagContexts() throws {
    let invalidTagInputs = [
      #"x\tag{a}\tag{b}"#,
      #"x\tag{a}\tag*{b}"#,
      #"x\tag{a}\notag"#,
      #"x\notag\tag{a}"#,
      #"\begin{align}a\tag{1}&=b\tag{2}\end{align}"#,
      #"\begin{align}a\tag{1}&=\displaystyle b\tag{2}\end{align}"#,
      #"\begin{equation}a\tag{1}\color{red}b\tag{2}\end{equation}"#,
      #"{x\tag{a}}"#,
      #"{x\tag*{a}}"#,
      #"{x\notag}"#,
      #"{\displaystyle x\tag{a}}"#,
      #"\frac{x\tag{1}}{2}"#,
      #"\left(x\tag{1}\right)"#,
      #"\text{$x\tag{1}$}"#,
      #"\sqrt[n\tag{1}]{x}"#,
      #"\substack{a\tag{1}}"#,
      #"\begin{matrix}a\tag{1}\end{matrix}"#,
      #"\begin{cases}a\tag{1}\end{cases}"#,
      #"\begin{array}{c}a\tag{1}\end{array}"#,
      #"\begin{subarray}{c}a\tag{1}\end{subarray}"#,
    ]
    for source in invalidTagInputs {
      XCTAssertThrowsError(try TeXRenderer.render(source, displayMode: true), "Expected error for \(source)") { err in
        guard case TeXError.unexpectedToken = err else {
          XCTFail("Expected unexpectedToken for \(source), got \(err)")
          return
        }
      }
    }

    let singleTopLevel = try TeXRenderer.render(#"x\tag{a}"#, displayMode: true)
    XCTAssertTrue(singleTopLevel.contains("<mtext>(a)</mtext>"))

    let styledEquationTag = try TeXRenderer.render(
      #"\begin{equation}\displaystyle E=mc^2\tag{42}\end{equation}"#,
      displayMode: true
    )
    XCTAssertTrue(styledEquationTag.contains("<mtext>(42)</mtext>"))

    let multiRowAlign = try TeXRenderer.render(
      #"\begin{align}a\tag{1}&=1\\b&=2\tag{2}\end{align}"#,
      displayMode: true
    )
    XCTAssertTrue(multiRowAlign.contains("<mtext>(1)</mtext>"))
    XCTAssertTrue(multiRowAlign.contains("<mtext>(2)</mtext>"))
  }

  func testPrimeAfterSuperscriptRejectedWhilePrimeFirstPreserved() throws {
    for invalid in ["x^2'", "x^2_0'", "x'^2'", "x^{}'"] {
      XCTAssertThrowsError(try TeXRenderer.render(invalid), "Expected double-superscript error for \(invalid)") { err in
        XCTAssertEqual(err as? TeXError, .unexpectedToken("'"))
      }
    }

    let primeFirst = try TeXRenderer.render("x'^2")
    XCTAssertEqual(
      primeFirst,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><msup><mi>x</mi><mrow><mo>′</mo><mn>2</mn></mrow></msup></math>"#
    )

    let doublePrimeThenSup = try TeXRenderer.render("x''^2")
    XCTAssertTrue(doublePrimeThenSup.contains("<msup><mi>x</mi><mrow><mo>″</mo><mn>2</mn></mrow></msup>"))

    let subThenPrimeThenSup = try TeXRenderer.render("x_0'^2")
    XCTAssertTrue(subThenPrimeThenSup.contains("<msubsup><mi>x</mi><mn>0</mn><mrow><mo>′</mo><mn>2</mn></mrow></msubsup>"))

    let groupedSupThenPrime = try TeXRenderer.render("{x^2}'")
    XCTAssertTrue(groupedSupThenPrime.contains("<msup><msup><mi>x</mi><mn>2</mn></msup><mo>′</mo></msup>"))
  }

  func testLimitModifiersRequireOperatorClassBase() throws {
    let invalidLimits = [
      #"x\limits_1"#,
      #"x\limits"#,
      #"x\nolimits"#,
      #"1\limits_2"#,
      #"+\limits_1"#,
      #"=\nolimits_0"#,
      #"{\sum}\limits_1"#,
      #"\mathord{\sum}\limits_1"#,
      #"\sum_1\limits"#,
    ]
    for source in invalidLimits {
      XCTAssertThrowsError(try TeXRenderer.render(source, displayMode: true), "Expected error for \(source)") { err in
        guard case TeXError.unexpectedToken = err else {
          XCTFail("Expected unexpectedToken for \(source), got \(err)")
          return
        }
      }
    }

    let intLimits = try TeXRenderer.render(#"\int\limits_0^1 f(x)\,dx"#, displayMode: true)
    XCTAssertTrue(intLimits.contains("<munderover>"))

    let sinLimits = try TeXRenderer.render(#"\sin\limits_0 x"#, displayMode: false)
    XCTAssertTrue(sinLimits.contains("<munder><mi>sin</mi><mn>0</mn></munder>"))

    let limNoLimits = try TeXRenderer.render(#"\lim\nolimits_n x_n"#, displayMode: true)
    XCTAssertTrue(limNoLimits.contains("<msub><mi>lim</mi><mi>n</mi></msub>"))

    let opNameLimits = try TeXRenderer.render(#"\operatorname{foo}\limits_0"#, displayMode: false)
    XCTAssertTrue(opNameLimits.contains("<munder><mi>foo</mi><mn>0</mn></munder>"))

    let mathOpLimits = try TeXRenderer.render(#"\mathop{x}\limits_1"#, displayMode: false)
    XCTAssertTrue(mathOpLimits.contains("<munder><mi>x</mi><mn>1</mn></munder>"))

    let mathOpNoLimits = try TeXRenderer.render(#"\mathop{x}\nolimits_1"#, displayMode: true)
    XCTAssertTrue(mathOpNoLimits.contains("<msub><mi>x</mi><mn>1</mn></msub>"))
  }

  func testDirectUnicodeBigOperatorsPreserveLimitsMetadata() throws {
    let unicodeSumDisplay = try TeXRenderer.render("∑_{i=1}^n i", displayMode: true)
    let commandSumDisplay = try TeXRenderer.render(#"\sum_{i=1}^n i"#, displayMode: true)
    XCTAssertEqual(unicodeSumDisplay, commandSumDisplay)
    XCTAssertTrue(unicodeSumDisplay.contains("<munderover>"))

    let unicodeSumInline = try TeXRenderer.render("∑_{i=1}^n i", displayMode: false)
    let commandSumInline = try TeXRenderer.render(#"\sum_{i=1}^n i"#, displayMode: false)
    XCTAssertEqual(unicodeSumInline, commandSumInline)
    XCTAssertTrue(unicodeSumInline.contains("<msubsup>"))

    for op in ["∏", "∐", "⋃", "⋂", "⨁"] {
      let rendered = try TeXRenderer.render("\(op)_{i=1}^n", displayMode: true)
      XCTAssertTrue(rendered.contains("<munderover>"), "Expected munderover for \(op): \(rendered)")
    }

    let unicodeIntDisplay = try TeXRenderer.render("∫_0^1 x", displayMode: true)
    let commandIntDisplay = try TeXRenderer.render(#"\int_0^1 x"#, displayMode: true)
    XCTAssertEqual(unicodeIntDisplay, commandIntDisplay)
    XCTAssertTrue(unicodeIntDisplay.contains("<msubsup>"))

    let unicodeIntLimits = try TeXRenderer.render(#"∫\limits_0^1 x"#, displayMode: true)
    XCTAssertTrue(unicodeIntLimits.contains("<munderover>"))
  }

  func testBracedOperatorsBecomeOrdinaryAtoms() throws {
    let bracedSum = try TeXRenderer.render(#"{\sum}_i"#, displayMode: true)
    XCTAssertTrue(bracedSum.contains("<msub>"))
    XCTAssertFalse(bracedSum.contains("<munder>"))

    let bracedSumBoth = try TeXRenderer.render(#"{\sum}_{i=1}^n"#, displayMode: true)
    XCTAssertTrue(bracedSumBoth.contains("<msubsup>"))
    XCTAssertFalse(bracedSumBoth.contains("<munderover>"))

    let bracedLim = try TeXRenderer.render(#"{\lim}_n"#, displayMode: true)
    XCTAssertTrue(bracedLim.contains("<msub><mi>lim</mi><mi>n</mi></msub>"))
    XCTAssertFalse(bracedLim.contains("<munder>"))

    let bracedMathOp = try TeXRenderer.render(#"{\mathop{x}}_1"#, displayMode: true)
    XCTAssertTrue(bracedMathOp.contains("<msub><mi>x</mi><mn>1</mn></msub>"))
    XCTAssertFalse(bracedMathOp.contains("<munder>"))

    // Mandatory argument grouping preserves operator behavior unlike explicit braced groups.
    let mathOpSum = try TeXRenderer.render(#"\mathop{\sum}_i"#, displayMode: true)
    XCTAssertTrue(mathOpSum.contains("<munder>"))

    let bracedRel = try TeXRenderer.render(#"a{\mathrel{x}}b"#)
    XCTAssertFalse(bracedRel.contains("<mspace"))

    let bracedPlus = try TeXRenderer.render(#"a{+}b"#)
    XCTAssertTrue(bracedPlus.contains(#"<mo lspace="0em" rspace="0em">+</mo>"#))
  }

  func testNestingDepthConsistentAcrossMathTextAndPlainRawArguments() throws {
    let open64 = String(repeating: "{", count: 64)
    let close64 = String(repeating: "}", count: 64)
    let open65 = String(repeating: "{", count: 65)
    let close65 = String(repeating: "}", count: 65)

    // 64 nested brace pairs succeed across math, \text, \operatorname, and \tag.
    XCTAssertNoThrow(try TeXRenderer.render(open64 + "x" + close64))
    XCTAssertNoThrow(try TeXRenderer.render(#"\text"# + open64 + "x" + close64))
    let opAt64 = try TeXRenderer.render(#"\operatorname"# + open64 + "op" + close64)
    XCTAssertTrue(opAt64.contains("<mi>op</mi>"))
    let tagAt64 = try TeXRenderer.render(#"x\tag"# + open64 + "1" + close64)
    XCTAssertTrue(tagAt64.contains("<mtext>(1)</mtext>"))

    // 65 nested brace pairs throw nestingTooDeep across all four.
    for tooDeep in [
      open65 + "x" + close65,
      #"\text"# + open65 + "x" + close65,
      #"\operatorname"# + open65 + "op" + close65,
      #"x\tag"# + open65 + "1" + close65,
    ] {
      XCTAssertThrowsError(try TeXRenderer.render(tooDeep)) { err in
        XCTAssertEqual(err as? TeXError, .nestingTooDeep)
      }
    }

    // Raw braced text (\hspace) inside 63 outer braces (total depth 64) succeeds;
    // inside 64 outer braces (total depth 65) throws nestingTooDeep.
    let open63 = String(repeating: "{", count: 63)
    let close63 = String(repeating: "}", count: 63)
    XCTAssertNoThrow(try TeXRenderer.render(open63 + #"\hspace{1em}"# + close63))
    XCTAssertThrowsError(try TeXRenderer.render(open64 + #"\hspace{1em}"# + close64)) { err in
      XCTAssertEqual(err as? TeXError, .nestingTooDeep)
    }
  }

  func testDisplayStyleTableCellsOverrideMathMLCoreCompactDefault() throws {
    let numberedEq = try TeXRenderer.render(
      #"\begin{equation}\frac{a}{b}\end{equation}"#,
      displayMode: true
    )
    XCTAssertTrue(
      numberedEq.contains(
        #"<mtd displaystyle="true" scriptlevel="0"><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd><mtd class="tex-eqn-num"><mtext>(1)</mtext></mtd>"#
      )
    )

    let taggedEq = try TeXRenderer.render(
      #"\begin{equation}\frac{a}{b}\tag{42}\end{equation}"#,
      displayMode: true
    )
    XCTAssertTrue(
      taggedEq.contains(
        #"<mtd displaystyle="true" scriptlevel="0"><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd><mtd class="tex-eqn-tag"><mtext>(42)</mtext></mtd>"#
      )
    )

    let alignStar = try TeXRenderer.render(
      #"\begin{align*}\frac{a}{b} &= \sum_{i=1}^n i \\ c &= d\end{align*}"#,
      displayMode: true
    )
    XCTAssertTrue(
      alignStar.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:right"><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd>"#
      )
    )
    XCTAssertTrue(
      alignStar.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:left"><mo>=</mo><munderover>"#
      )
    )
    XCTAssertEqual(countOccurrences(of: #"displaystyle="true" scriptlevel="0""#, in: alignStar), 4)

    let align = try TeXRenderer.render(
      #"\begin{align}\frac{a}{b} &= 1 \tag{7} \\ c &= 2 \\ d &= 3 \notag\end{align}"#,
      displayMode: true
    )
    XCTAssertEqual(countOccurrences(of: #"displaystyle="true" scriptlevel="0""#, in: align), 6)
    XCTAssertTrue(align.contains(#"<mtd class="tex-eqn-tag" style="text-align:right"><mtext>(7)</mtext></mtd>"#))
    XCTAssertTrue(align.contains(#"<mtd class="tex-eqn-num" style="text-align:right"><mtext>(1)</mtext></mtd>"#))
    XCTAssertTrue(align.contains("<mtd></mtd></mtr>"))

    let gatherStar = try TeXRenderer.render(
      #"\begin{gather*}\frac{a}{b} \\ \sum_{i=1}^n i\end{gather*}"#,
      displayMode: true
    )
    XCTAssertTrue(
      gatherStar.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:center"><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd>"#
      )
    )
    XCTAssertEqual(countOccurrences(of: #"displaystyle="true" scriptlevel="0""#, in: gatherStar), 2)

    let aligned = try TeXRenderer.render(#"\begin{aligned}x &= \frac{1}{2}\end{aligned}"#, displayMode: false)
    XCTAssertTrue(aligned.contains(#"<mtd displaystyle="true" scriptlevel="0" style="text-align:right">"#))
    XCTAssertTrue(aligned.contains(#"<mtd displaystyle="true" scriptlevel="0" style="text-align:left">"#))

    let split = try TeXRenderer.render(#"\begin{split}x &= \frac{1}{2}\end{split}"#, displayMode: true)
    XCTAssertTrue(split.contains(#"<mtd displaystyle="true" scriptlevel="0" style="text-align:right">"#))
    XCTAssertTrue(split.contains(#"<mtd displaystyle="true" scriptlevel="0" style="text-align:left">"#))

    let gathered = try TeXRenderer.render(#"\begin{gathered}\frac{1}{2}\end{gathered}"#, displayMode: false)
    XCTAssertTrue(
      gathered.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:center"><mfrac><mn>1</mn><mn>2</mn></mfrac></mtd>"#
      )
    )

    let dcases = try TeXRenderer.render(
      #"\begin{dcases}\frac{1}{2} & x > 0 \\ \sum_{i=1}^n i & x \leq 0\end{dcases}"#,
      displayMode: true
    )
    XCTAssertFalse(dcases.contains("<mstyle"))
    XCTAssertTrue(dcases.contains(#"form="prefix">{</mo><mtable columnalign="left left">"#))
    XCTAssertTrue(
      dcases.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:left"><mfrac><mn>1</mn><mn>2</mn></mfrac></mtd>"#
      )
    )
    XCTAssertTrue(
      dcases.contains(
        #"<mtd displaystyle="true" scriptlevel="0" style="text-align:left"><munderover>"#
      )
    )
    XCTAssertEqual(countOccurrences(of: #"displaystyle="true" scriptlevel="0""#, in: dcases), 4)

    let cases = try TeXRenderer.render(#"\begin{cases}\frac{1}{2} & x > 0\end{cases}"#, displayMode: true)
    XCTAssertFalse(cases.contains(#"displaystyle="true""#))
    XCTAssertTrue(cases.contains(#"<mtd style="text-align:left"><mfrac><mn>1</mn><mn>2</mn></mfrac></mtd>"#))

    let rcases = try TeXRenderer.render(#"\begin{rcases}\frac{1}{2} & x > 0\end{rcases}"#, displayMode: true)
    XCTAssertFalse(rcases.contains(#"displaystyle="true""#))

    let pmatrix = try TeXRenderer.render(#"\begin{pmatrix}\frac{1}{2} & 0\end{pmatrix}"#, displayMode: true)
    XCTAssertFalse(pmatrix.contains(#"displaystyle="true""#))

    let array = try TeXRenderer.render(#"\begin{array}{c}\frac{1}{2}\end{array}"#, displayMode: true)
    XCTAssertFalse(array.contains(#"displaystyle="true""#))

    let displayTagged = try TeXRenderer.render(#"\frac{a}{b}\tag{1}"#, displayMode: true)
    XCTAssertTrue(
      displayTagged.contains(
        #"<mtd displaystyle="true" scriptlevel="0"><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd><mtd class="tex-eqn-tag"><mtext>(1)</mtext></mtd>"#
      )
    )

    let inlineTagged = try TeXRenderer.render(#"\frac{a}{b}\tag{1}"#, displayMode: false)
    XCTAssertTrue(
      inlineTagged.contains(
        #"<mtr><mtd><mfrac><mi>a</mi><mi>b</mi></mfrac></mtd><mtd class="tex-eqn-tag"><mtext>(1)</mtext></mtd></mtr>"#
      )
    )
    XCTAssertFalse(inlineTagged.contains(#"displaystyle="true""#))
  }

  func testLargeAlignedAndGatheredTablesTrackTagColumnInLinearTime() throws {
    let gatherStarSource =
      #"\begin{gather*}"#
      + Array(repeating: "x", count: 2_500).joined(separator: #"\\"#)
      + #"\end{gather*}"#
    let gatherStar = try TeXRenderer.render(gatherStarSource, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: gatherStar), 2_500)
    XCTAssertFalse(gatherStar.contains("tex-eqn-tag"))
    XCTAssertFalse(gatherStar.contains("tex-eqn-num"))

    let alignStarSource =
      #"\begin{align*}"#
      + Array(repeating: "a&=1", count: 1_500).joined(separator: #"\\"#)
      + #"\end{align*}"#
    let alignStar = try TeXRenderer.render(alignStarSource, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: alignStar), 1_500)
    XCTAssertEqual(countOccurrences(of: "<mtd ", in: alignStar), 3_000)
    XCTAssertFalse(alignStar.contains("tex-eqn-tag"))

    let alignStarTaggedLastSource =
      #"\begin{align*}"#
      + Array(repeating: "a&=1", count: 1_499).joined(separator: #"\\"#)
      + #"\\a&=1\tag{end}\end{align*}"#
    let alignStarTaggedLast = try TeXRenderer.render(alignStarTaggedLastSource, displayMode: true)
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: alignStarTaggedLast), 1_500)
    XCTAssertEqual(countOccurrences(of: "<mtd></mtd></mtr>", in: alignStarTaggedLast), 1_499)
    XCTAssertTrue(
      alignStarTaggedLast.contains(
        #"<mtd class="tex-eqn-tag" style="text-align:right"><mtext>(end)</mtext></mtd></mtr>"#
      )
    )

    // Verify running tag-column tracking triggers the rectangular cell limit even when
    // the only tagged or unsuppressed row is the final row before `\end{...}`.
    let wideRow250 = String(repeating: "&", count: 249) + "a"
    let alignStarTaggedFinalOver =
      #"\begin{align*}"# + wideRow250 + #"\\"#
      + Array(repeating: "a", count: 198).joined(separator: #"\\"#)
      + #"\\a\tag{1}\end{align*}"#
    XCTAssertThrowsError(try TeXRenderer.render(alignStarTaggedFinalOver, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    let alignUnsuppressedFinalOver =
      #"\begin{align}"# + wideRow250 + #"\notag\\"#
      + Array(repeating: #"a\notag"#, count: 198).joined(separator: #"\\"#)
      + #"\\a\end{align}"#
    XCTAssertThrowsError(try TeXRenderer.render(alignUnsuppressedFinalOver, displayMode: true)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }
  }

  func testUnicodeLettersCombiningMarksAndDirectMathIdentifiers() throws {
    // NFD Latin combining marks attach to their base letter instead of splitting into `<mo>`.
    let nfdAcute = try TeXRenderer.render("e\u{0301}")
    XCTAssertEqual(
      nfdAcute,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>e\#("\u{0301}")</mi></math>"#
    )
    XCTAssertFalse(nfdAcute.contains("<mo>"))

    let nfdSup = try TeXRenderer.render("x^e\u{0301}")
    XCTAssertEqual(
      nfdSup,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><msup><mi>x</mi><mi>e\#("\u{0301}")</mi></msup></math>"#
    )

    let nfdStacked = try TeXRenderer.render("e\u{0302}\u{0323}")
    XCTAssertTrue(nfdStacked.contains("<mi>e\u{0302}\u{0323}</mi>"))
    XCTAssertFalse(nfdStacked.contains("<mo>"))

    // Indic (Mc/Mn), Arabic (Mn), and Hebrew (Mn) combining marks stay attached to their base.
    for cluster in ["क\u{093E}", "क\u{094D}", "ب\u{064E}", "א\u{05B8}"] {
      let rendered = try TeXRenderer.render(cluster)
      XCTAssertTrue(rendered.contains("<mi>\(cluster)</mi>"), "Expected <mi> for \(cluster): \(rendered)")
      XCTAssertFalse(rendered.contains("<mo>"), "Unexpected stranded <mo> for \(cluster): \(rendered)")
    }

    // Non-ASCII letters emit `<mi>`.
    let nonASCIILetters = try TeXRenderer.render("é + ñ + Д + क")
    for letter in ["<mi>é</mi>", "<mi>ñ</mi>", "<mi>Д</mi>", "<mi>क</mi>"] {
      XCTAssertTrue(nonASCIILetters.contains(letter), "Missing \(letter) in \(nonASCIILetters)")
    }

    // Direct Unicode math letterlike identifiers emit `<mi>` and match their TeX commands.
    for (direct, command) in [
      ("∞", #"\infty"#),
      ("∅", #"\emptyset"#),
      ("ℵ", #"\aleph"#),
      ("ℝ", #"\mathbb{R}"#),
      ("ℂ", #"\mathbb{C}"#),
      ("ℤ", #"\mathbb{Z}"#),
      ("ℕ", #"\mathbb{N}"#),
      ("ℏ", #"\hbar"#),
      ("ℓ", #"\ell"#),
      ("∂", #"\partial"#),
      ("∇", #"\nabla"#),
      ("Γ", #"\Gamma"#),
    ] {
      let directRendered = try TeXRenderer.render(direct)
      let commandRendered = try TeXRenderer.render(command)
      XCTAssertEqual(directRendered, commandRendered, "Mismatch for \(direct) vs \(command)")
      XCTAssertTrue(directRendered.contains("<mi"), "Expected <mi> for \(direct): \(directRendered)")
      XCTAssertFalse(directRendered.contains("<mo"), "Unexpected <mo> for \(direct): \(directRendered)")
    }

    // Include U+03F4 (`ϴ`) as upright uppercase Greek identifier and exclude unassigned U+03A2.
    let thetaSymbol = try TeXRenderer.render("\u{03F4}")
    XCTAssertEqual(
      thetaSymbol,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi mathvariant="normal">ϴ</mi></math>"#
    )

    let unassignedGreekSlot = try TeXRenderer.render("\u{03A2}")
    XCTAssertTrue(unassignedGreekSlot.contains("<mo>\u{03A2}</mo>"))
    XCTAssertFalse(unassignedGreekSlot.contains("<mi"))

    // Genuine Unicode math operators and punctuation remain `<mo>`, and negated operators stay intact.
    let opsAndPunct = try TeXRenderer.render("a + b ≤ c ∈ S → T ∧ ¬p, q; r")
    for op in ["<mo>+</mo>", "<mo>≤</mo>", "<mo>∈</mo>", "<mo>→</mo>", "<mo>∧</mo>", "<mo>¬</mo>", "<mo>,</mo>", "<mo>;</mo>"] {
      XCTAssertTrue(opsAndPunct.contains(op), "Missing \(op) in \(opsAndPunct)")
    }

    let negatedLess = try TeXRenderer.render("a <\u{0338} b")
    XCTAssertTrue(negatedLess.contains("<mo>&lt;\u{0338}</mo>"))
  }

  func testColorAndStyleSwitchesPreserveInterAtomAndBinarySpacing() throws {
    let colorPlus = try TeXRenderer.render(#"a \color{red} + b"#)
    XCTAssertEqual(
      colorPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle style="color:red"><mo form="infix">+</mo><mi>b</mi></mstyle></math>"#
    )
    XCTAssertFalse(colorPlus.contains(#"lspace="0em""#))
    XCTAssertFalse(colorPlus.contains(#"rspace="0em""#))

    let displayPlus = try TeXRenderer.render(#"a \displaystyle + b"#)
    XCTAssertEqual(
      displayPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle displaystyle="true" scriptlevel="0"><mo form="infix">+</mo><mi>b</mi></mstyle></math>"#
    )
    XCTAssertFalse(displayPlus.contains(#"lspace="0em""#))

    let colorMinus = try TeXRenderer.render(#"a \color{red} - b"#)
    XCTAssertTrue(colorMinus.contains(#"<mstyle style="color:red"><mo form="infix">−</mo><mi>b</mi></mstyle>"#))

    let nestedColorPlus = try TeXRenderer.render(#"a \color{red} + \color{blue} b"#)
    XCTAssertEqual(
      nestedColorPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle style="color:red"><mo form="infix">+</mo><mstyle style="color:blue"><mi>b</mi></mstyle></mstyle></math>"#
    )

    let colorDisplayPlus = try TeXRenderer.render(#"a \color{red} \displaystyle + b"#)
    XCTAssertEqual(
      colorDisplayPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle style="color:red"><mstyle displaystyle="true" scriptlevel="0"><mo form="infix">+</mo><mi>b</mi></mstyle></mstyle></math>"#
    )

    let colorMathRel = try TeXRenderer.render(#"a \color{red} \mathrel{x} b"#)
    XCTAssertEqual(
      colorMathRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2778em"/><mstyle style="color:red"><mi>x</mi><mspace width="0.2778em"/><mi>b</mi></mstyle></math>"#
    )

    let displayMathRel = try TeXRenderer.render(#"a \displaystyle \mathrel{x} b"#)
    XCTAssertEqual(
      displayMathRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2778em"/><mstyle displaystyle="true" scriptlevel="0"><mi>x</mi><mspace width="0.2778em"/><mi>b</mi></mstyle></math>"#
    )

    let colorMathBin = try TeXRenderer.render(#"a \color{red} \mathbin{x} b"#)
    XCTAssertEqual(
      colorMathBin,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mspace width="0.2222em"/><mstyle style="color:red"><mi>x</mi><mspace width="0.2222em"/><mi>b</mi></mstyle></math>"#
    )

    let colorPlusWithLaterRel = try TeXRenderer.render(#"a \color{red} + b \mathrel{x} c"#)
    XCTAssertEqual(
      colorPlusWithLaterRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle style="color:red"><mo form="infix">+</mo><mi>b</mi><mspace width="0.2778em"/><mi>x</mi><mspace width="0.2778em"/><mi>c</mi></mstyle></math>"#
    )

    let plusBeforeColoredRel = try TeXRenderer.render(#"a + \color{red} \mathrel{x} b"#)
    XCTAssertEqual(
      plusBeforeColoredRel,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mo lspace="0em" rspace="0em">+</mo><mspace width="0.2778em"/><mstyle style="color:red"><mi>x</mi><mspace width="0.2778em"/><mi>b</mi></mstyle></math>"#
    )

    // Genuine unary/trailing `+` inside style switches stays unary (`lspace="0em" rspace="0em"`).
    for unaryCase in [#"\color{red} + b"#, #"a = \color{red} + b"#, #"a \color{red} +"#] {
      let rendered = try TeXRenderer.render(unaryCase)
      XCTAssertTrue(
        rendered.contains(#"<mo lspace="0em" rspace="0em">+</mo>"#),
        "Expected unary + for \(unaryCase): \(rendered)"
      )
      XCTAssertFalse(
        rendered.contains(#"form="infix""#),
        "Unexpected form=infix for \(unaryCase): \(rendered)"
      )
    }

    // Explicit braced group around a color switch isolates `+` from outer left context.
    let bracedColorPlus = try TeXRenderer.render(#"a {\color{red} + b}"#)
    XCTAssertEqual(
      bracedColorPlus,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mi>a</mi><mstyle style="color:red"><mo>+</mo><mi>b</mi></mstyle></math>"#
    )
    XCTAssertFalse(bracedColorPlus.contains(#"form="infix""#))
  }

  func testTopLevelTagRejectedAfterBlockEquationEnvironments() throws {
    let rejectedTagInputs: [(String, String)] = [
      (#"\begin{equation} x = 1 \end{equation} \tag{2}"#, "\\tag"),
      (#"\begin{equation*} x = 1 \end{equation*} \tag{2}"#, "\\tag"),
      (#"\begin{equation} x = 1 \tag{1} \end{equation} \tag{2}"#, "\\tag"),
      (#"\begin{equation} x = 1 \end{equation} \tag*{*}"#, "\\tag*"),
      (#"\begin{align} a &= 1 \\ b &= 2 \end{align} \tag{3}"#, "\\tag"),
      (#"\begin{align*} a &= 1 \\ b &= 2 \end{align*} \tag{3}"#, "\\tag"),
      (#"\begin{gather} a = 1 \\ b = 2 \end{gather} \tag{3}"#, "\\tag"),
      (#"\begin{gather*} a = 1 \\ b = 2 \end{gather*} \tag{3}"#, "\\tag"),
      (#"\tag{1} \begin{equation} x = 1 \end{equation}"#, "\\tag"),
      (#"\color{red} \begin{equation} x = 1 \end{equation} \tag{2}"#, "\\tag"),
      (#"\displaystyle \begin{align*} a &= 1 \end{align*} \tag*{*}"#, "\\tag*"),
      (#"\begin{aligned} a &= 1 \tag{1} \end{aligned} \tag{2}"#, "\\tag"),
    ]
    for (source, expectedToken) in rejectedTagInputs {
      XCTAssertThrowsError(try TeXRenderer.render(source, displayMode: true), "Expected error for \(source)") { err in
        XCTAssertEqual(err as? TeXError, .unexpectedToken(expectedToken), "Wrong error for \(source): \(err)")
      }
    }

    // Sub-environments without internal row tags and non-equation tables still accept a top-level tag.
    let taggedAligned = try TeXRenderer.render(
      #"\begin{aligned} a &= 1 \\ b &= 2 \end{aligned} \tag{1}"#,
      displayMode: true
    )
    XCTAssertTrue(taggedAligned.contains(#"class="tex-tagged-equation""#))
    XCTAssertTrue(taggedAligned.contains("<mtext>(1)</mtext>"))

    let taggedMatrix = try TeXRenderer.render(
      #"\begin{pmatrix} 1 & 0 \\ 0 & 1 \end{pmatrix} \tag{1}"#,
      displayMode: true
    )
    XCTAssertTrue(taggedMatrix.contains(#"class="tex-tagged-equation""#))
    XCTAssertTrue(taggedMatrix.contains("<mtext>(1)</mtext>"))
  }

  func testParserValidationForNotDimensionAndPostSubscriptPrimes() throws {
    // Reject `$` directly after `\not`.
    XCTAssertThrowsError(try TeXRenderer.render(#"\not$"#)) { err in
      XCTAssertEqual(err as? TeXError, .unexpectedToken("$"))
    }

    // Untrusted commands in unbraced dimension arguments throw `untrustedCommand`.
    for (source, command) in [
      (#"\kern\href{a}{b}"#, "\\href"),
      (#"\kern-\href{a}{b}"#, "\\href"),
      (#"\kern10\href{a}{b}"#, "\\href"),
      (#"\kern10 \href{a}{b}"#, "\\href"),
      (#"\kern1e\href{a}{b}"#, "\\href"),
      (#"\mkern\def\a{b}"#, "\\def"),
    ] {
      XCTAssertThrowsError(try TeXRenderer.render(source), "Expected untrustedCommand for \(source)") { err in
        XCTAssertEqual(err as? TeXError, .untrustedCommand(command), "Wrong error for \(source): \(err)")
      }
    }

    // Reject a second `'` or `^` after a subscript when primes or a superscript were already seen.
    for invalidPrime in ["x'_0'", "x''_0'", "x'^2_0'"] {
      XCTAssertThrowsError(try TeXRenderer.render(invalidPrime), "Expected error for \(invalidPrime)") { err in
        XCTAssertEqual(err as? TeXError, .unexpectedToken("'"), "Wrong error for \(invalidPrime): \(err)")
      }
    }
    for invalidSup in ["x'_0^2", "x''_0^2", "x^2_0^3"] {
      XCTAssertThrowsError(try TeXRenderer.render(invalidSup), "Expected error for \(invalidSup)") { err in
        XCTAssertEqual(err as? TeXError, .unexpectedToken("^"), "Wrong error for \(invalidSup): \(err)")
      }
    }

    // Valid prime + subscript combinations remain accepted.
    let primeThenSub = try TeXRenderer.render("x'_0")
    XCTAssertTrue(primeThenSub.contains("<msubsup><mi>x</mi><mn>0</mn><mo>′</mo></msubsup>"))

    let primeSupThenSub = try TeXRenderer.render("x'^2_0")
    XCTAssertTrue(primeSupThenSub.contains("<msubsup><mi>x</mi><mn>0</mn><mrow><mo>′</mo><mn>2</mn></mrow></msubsup>"))

    let subThenDoublePrimeSup = try TeXRenderer.render("x_0''^2")
    XCTAssertTrue(subThenDoublePrimeSup.contains("<msubsup><mi>x</mi><mn>0</mn><mrow><mo>″</mo><mn>2</mn></mrow></msubsup>"))

    let groupedPrimeSubThenPrime = try TeXRenderer.render("{x'_0}'")
    XCTAssertTrue(groupedPrimeSubThenPrime.contains("<msup><msubsup><mi>x</mi><mn>0</mn><mo>′</mo></msubsup><mo>′</mo></msup>"))

    let groupedPrimeSubThenSup = try TeXRenderer.render("{x'_0}^2")
    XCTAssertTrue(groupedPrimeSubThenSup.contains("<msup><msubsup><mi>x</mi><mn>0</mn><mo>′</mo></msubsup><mn>2</mn></msup>"))
  }

  private func countOccurrences(of needle: String, in haystack: String) -> Int {
    let h = Array(haystack.utf8)
    let n = Array(needle.utf8)
    guard !n.isEmpty, h.count >= n.count else { return 0 }
    var count = 0
    var i = 0
    while i <= h.count - n.count {
      var match = true
      for j in 0..<n.count where h[i + j] != n[j] {
        match = false
        break
      }
      if match {
        count += 1
        i += n.count
      } else {
        i += 1
      }
    }
    return count
  }
}
