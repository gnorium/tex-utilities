import TeXUtilities
import XCTest

final class TeXRendererTests: XCTestCase {
  func testInlineAndDisplayMathRootAndSemanticsAnnotation() throws {
    let inline = try TeXRenderer.render("x^2 + 3.14")
    XCTAssertEqual(
      inline,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><msup><mi>x</mi><mn>2</mn></msup><mo>+</mo><mn>3.14</mn></math>"#
    )

    let display = try TeXRenderer.render("E = mc^2", displayMode: true, includeSourceAnnotation: true)
    XCTAssertTrue(display.hasPrefix(#"<math xmlns="http://www.w3.org/1998/Math/MathML" display="block"><semantics><mrow>"#))
    XCTAssertTrue(display.contains(#"<annotation encoding="application/x-tex">E = mc^2</annotation></semantics></math>"#))
  }

  func testCommentsAndEscapedSymbols() throws {
    let source = """
      x + y % trailing comment with \\href{bad}{ignored}
      + \\{ a \\} + \\% + \\$ + \\& + \\# + \\_
      """
    let mml = try TeXRenderer.render(source)
    XCTAssertTrue(mml.contains("<mi>x</mi><mo>+</mo><mi>y</mi><mo>+</mo>"))
    XCTAssertTrue(mml.contains("{</mo>"))
    XCTAssertTrue(mml.contains("}</mo>"))
    XCTAssertTrue(mml.contains("<mo>%</mo>"))
    XCTAssertTrue(mml.contains("<mo>$</mo>"))
    XCTAssertTrue(mml.contains("<mo>&amp;</mo>"))
    XCTAssertTrue(mml.contains("<mo>#</mo>"))
    XCTAssertTrue(mml.contains("<mo>_</mo>"))
  }

  func testGreekHebrewLetterlikeAndOperators() throws {
    let greek = try TeXRenderer.render(#"\alpha \beta \varepsilon \varphi \vartheta \varrho \varpi \varsigma \varkappa \Gamma \Omega"#)
    for expected in ["<mi>α</mi>", "<mi>β</mi>", "<mi>ε</mi>", "<mi>φ</mi>", "<mi>ϑ</mi>", "<mi>ϱ</mi>", "<mi>ϖ</mi>", "<mi>ς</mi>", "<mi>ϰ</mi>", #"<mi mathvariant="normal">Γ</mi>"#, #"<mi mathvariant="normal">Ω</mi>"#] {
      XCTAssertTrue(greek.contains(expected), "Missing \(expected) in \(greek)")
    }

    let hebrewAndLetterlike = try TeXRenderer.render(#"\aleph \beth \gimel \daleth \infty \partial \nabla \hbar \ell \wp \Re \Im \emptyset \varnothing"#)
    for ch in ["ℵ", "ℶ", "ℷ", "ℸ", "∞", "∂", "∇", "ℏ", "ℓ", "℘", "ℜ", "ℑ", "∅"] {
      XCTAssertTrue(hebrewAndLetterlike.contains(ch), "Missing \(ch) in \(hebrewAndLetterlike)")
    }

    let ops = try TeXRenderer.render(#"a \pm b \times c \div d \leq e \neq f \equiv g \approx h \in S \subset T \to U \Rightarrow V \forall x \exists y \neg p \land q \lor r \perp \parallel \angle \triangle \square \dagger \ddagger \dots \cdots \vdots \ddots"#)
    for ch in ["±", "×", "÷", "≤", "≠", "≡", "≈", "∈", "⊂", "→", "⇒", "∀", "∃", "¬", "∧", "∨", "⊥", "∥", "∠", "△", "□", "†", "‡", "…", "⋯", "⋮", "⋱"] {
      XCTAssertTrue(ops.contains(ch), "Missing \(ch) in \(ops)")
    }
  }

  func testFractionsBinomialsInfixAndRadicals() throws {
    let frac = try TeXRenderer.render(#"\frac{a+b}{c-d}"#)
    XCTAssertEqual(
      frac,
      #"<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline"><mfrac><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow><mrow><mi>c</mi><mo>−</mo><mi>d</mi></mrow></mfrac></math>"#
    )

    // Unbraced single-digit fraction arguments follow TeX rules.
    let singleDigitFrac = try TeXRenderer.render(#"\frac12"#)
    XCTAssertTrue(singleDigitFrac.contains("<mfrac><mn>1</mn><mn>2</mn></mfrac>"))

    let dfrac = try TeXRenderer.render(#"\dfrac{1}{2} + \tfrac{3}{4} + \cfrac{1}{1+x}"#)
    XCTAssertTrue(dfrac.contains(#"<mstyle displaystyle="true" scriptlevel="0"><mfrac><mn>1</mn><mn>2</mn></mfrac></mstyle>"#))
    XCTAssertTrue(dfrac.contains(#"<mstyle displaystyle="false" scriptlevel="0"><mfrac><mn>3</mn><mn>4</mn></mfrac></mstyle>"#))

    let binom = try TeXRenderer.render(#"\binom{n}{k} + \dbinom{a}{b} + \tbinom{c}{d}"#)
    XCTAssertTrue(binom.contains(#"<mfrac linethickness="0"><mi>n</mi><mi>k</mi></mfrac>"#))
    XCTAssertTrue(binom.contains(#"fence="true" form="prefix">(</mo>"#))
    XCTAssertTrue(binom.contains(#"fence="true" form="postfix">)</mo>"#))

    let infixOver = try TeXRenderer.render(#"{a + b \over c + d}"#)
    XCTAssertTrue(infixOver.contains(#"<mfrac><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow><mrow><mi>c</mi><mo>+</mo><mi>d</mi></mrow></mfrac>"#))

    let infixChoose = try TeXRenderer.render(#"{n \choose k} + {a \atop b} + {c \brace d} + {e \brack f}"#)
    XCTAssertTrue(infixChoose.contains(#"<mfrac linethickness="0"><mi>n</mi><mi>k</mi></mfrac>"#))
    XCTAssertTrue(infixChoose.contains(#"<mfrac linethickness="0"><mi>a</mi><mi>b</mi></mfrac>"#))
    XCTAssertTrue(infixChoose.contains(#"form="prefix">{</mo><mfrac linethickness="0"><mi>c</mi><mi>d</mi></mfrac>"#))
    XCTAssertTrue(infixChoose.contains(#"form="prefix">[</mo><mfrac linethickness="0"><mi>e</mi><mi>f</mi></mfrac>"#))

    let roots = try TeXRenderer.render(#"\sqrt{x+1} + \sqrt[3]{y^2}"#)
    XCTAssertTrue(roots.contains("<msqrt><mi>x</mi><mo>+</mo><mn>1</mn></msqrt>"))
    XCTAssertTrue(roots.contains("<mroot><msup><mi>y</mi><mn>2</mn></msup><mn>3</mn></mroot>"))
  }

  func testScriptsLimitsEmptyBaseAndPrimes() throws {
    let scripts = try TeXRenderer.render(#"x_i^2 + y^3_j + {}_n C_k + f'(x) + g''_0(x)"#)
    XCTAssertTrue(scripts.contains("<msubsup><mi>x</mi><mi>i</mi><mn>2</mn></msubsup>"))
    XCTAssertTrue(scripts.contains("<msubsup><mi>y</mi><mi>j</mi><mn>3</mn></msubsup>"))
    XCTAssertTrue(scripts.contains("<msub><mrow></mrow><mi>n</mi></msub><msub><mi>C</mi><mi>k</mi></msub>"))
    XCTAssertTrue(scripts.contains("<msup><mi>f</mi><mo>′</mo></msup>"))
    XCTAssertTrue(scripts.contains("<msubsup><mi>g</mi><mn>0</mn><mo>″</mo></msubsup>"))

    let displaySum = try TeXRenderer.render(#"\sum_{i=1}^{n} i"#, displayMode: true)
    XCTAssertTrue(displaySum.contains("<munderover>"))

    let inlineSum = try TeXRenderer.render(#"\sum_{i=1}^{n} i"#, displayMode: false)
    XCTAssertTrue(inlineSum.contains("<msubsup>"))

    let forcedLimits = try TeXRenderer.render(#"\sum\limits_{i=1}^{n} i"#, displayMode: false)
    XCTAssertTrue(forcedLimits.contains("<munderover>"))

    let forcedNoLimits = try TeXRenderer.render(#"\sum\nolimits_{i=1}^{n} i"#, displayMode: true)
    XCTAssertTrue(forcedNoLimits.contains("<msubsup>"))

    let integralDefault = try TeXRenderer.render(#"\int_0^\infty e^{-x}\,dx"#, displayMode: true)
    XCTAssertTrue(integralDefault.contains("<msubsup>"))
    let integralLimits = try TeXRenderer.render(#"\int\limits_0^\infty e^{-x}\,dx"#, displayMode: true)
    XCTAssertTrue(integralLimits.contains("<munderover>"))

    let limitOp = try TeXRenderer.render(#"\lim_{x \to 0} \frac{\sin x}{x} = 1"#, displayMode: true)
    XCTAssertTrue(limitOp.contains("<munder><mi>lim</mi>"))
    XCTAssertTrue(limitOp.contains("<mi>sin</mi>"))

    let customOp = try TeXRenderer.render(#"\operatorname*{arg\,max}_{x \in X} f(x)"#, displayMode: true)
    XCTAssertTrue(customOp.contains("<munder><mi>arg\u{2009}max</mi>"))
  }

  func testAccentsOverUnderDelimitersAndSizing() throws {
    let accents = try TeXRenderer.render(#"\hat{x} + \widehat{xy} + \tilde{a} + \widetilde{ab} + \bar{z} + \overline{z+1} + \underline{u} + \vec{v} + \overrightarrow{AB} + \overleftarrow{BA} + \ddot{q}"#)
    XCTAssertTrue(accents.contains(#"<mover accent="true"><mi>x</mi><mo stretchy="false">ˆ</mo></mover>"#))
    XCTAssertTrue(accents.contains(#"<mover accent="true"><mrow><mi>x</mi><mi>y</mi></mrow><mo stretchy="true">^</mo></mover>"#))
    XCTAssertTrue(accents.contains(#"<munder accentunder="true"><mi>u</mi><mo stretchy="true">_</mo></munder>"#))
    XCTAssertTrue(accents.contains(#"<mover accent="true"><mrow><mi>A</mi><mi>B</mi></mrow><mo stretchy="true">→</mo></mover>"#))
    XCTAssertTrue(accents.contains(#"<mover accent="true"><mrow><mi>B</mi><mi>A</mi></mrow><mo stretchy="true">←</mo></mover>"#))

    let braces = try TeXRenderer.render(#"\overbrace{a+b}^{n} + \underbrace{c+d}_{m} + \overset{!}{=} + \underset{x}{y} + \stackrel{\text{def}}{=}"#)
    XCTAssertTrue(braces.contains(#"<mover><mover accent="true"><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow><mo stretchy="true">⏞</mo></mover><mi>n</mi></mover>"#))
    XCTAssertTrue(braces.contains(#"<munder><munder accentunder="true"><mrow><mi>c</mi><mo>+</mo><mi>d</mi></mrow><mo stretchy="true">⏟</mo></munder><mi>m</mi></munder>"#))
    XCTAssertTrue(braces.contains("<mover><mo>=</mo><mo>!</mo></mover>"))
    XCTAssertTrue(braces.contains("<munder><mi>y</mi><mi>x</mi></munder>"))

    let delims = try TeXRenderer.render(#"\left\{ x \in \mathbb{R} \middle| x > 0 \right\} + \left. \frac{df}{dx} \right|_{x=0}"#)
    XCTAssertTrue(delims.contains(#"<mo stretchy="true" fence="true" form="prefix">{</mo>"#))
    XCTAssertTrue(delims.contains(#"<mo stretchy="true" fence="true" form="infix">|</mo>"#))
    XCTAssertTrue(delims.contains(#"<mo stretchy="true" fence="true" form="postfix">}</mo>"#))
    XCTAssertTrue(delims.contains(#"<msub><mrow><mfrac>"#))

    let sized = try TeXRenderer.render(#"\bigl( \Big[ \biggl\langle x \biggr\rangle \Big] \Bigr) + \lVert v \rVert + \lfloor x \rfloor + \lceil y \rceil"#)
    XCTAssertTrue(sized.contains(#"minsize="1.2em" maxsize="1.2em""#))
    XCTAssertTrue(sized.contains(#"minsize="1.8em" maxsize="1.8em""#))
    XCTAssertTrue(sized.contains(#"minsize="2.4em" maxsize="2.4em""#))
    XCTAssertTrue(sized.contains("‖"))
    XCTAssertTrue(sized.contains("⌊"))
    XCTAssertTrue(sized.contains("⌈"))
  }

  func testUnicodeMathAlphanumericVariantsForMathMLCore() throws {
    let fonts = try TeXRenderer.render(
      #"\mathbb{R}\mathbb{C}\mathbb{Z}\mathbb{N}\mathbb{A} + \mathbf{A}\mathbf{x}\mathbf{0}\mathbf{\alpha} + \mathcal{L}\mathcal{A} + \mathscr{F}\mathscr{B} + \mathfrak{g}\mathfrak{R} + \mathsf{T}\mathsf{5} + \mathtt{a}\mathtt{9} + \mathit{h}\mathit{A} + \boldsymbol{\alpha}\bm{x} + \mathrm{d}x"#
    )
    // Verify real Unicode Mathematical Alphanumeric Symbols (no deprecated mathvariant values).
    for expected in [
      "<mi>ℝ</mi>", "<mi>ℂ</mi>", "<mi>ℤ</mi>", "<mi>ℕ</mi>", "<mi>𝔸</mi>",
      "<mi>𝐀</mi>", "<mi>𝐱</mi>", "<mn>𝟎</mn>", "<mi>𝛂</mi>",
      "<mi>ℒ</mi>", "<mi>𝒜</mi>", "<mi>ℱ</mi>", "<mi>ℬ</mi>",
      "<mi>𝔤</mi>", "<mi>ℜ</mi>", "<mi>𝖳</mi>", "<mn>𝟧</mn>",
      "<mi>𝚊</mi>", "<mn>𝟿</mn>", "<mi>ℎ</mi>", "<mi>𝐴</mi>",
      "<mi>𝜶</mi>", "<mi>𝒙</mi>", #"<mi mathvariant="normal">d</mi>"#,
    ] {
      XCTAssertTrue(fonts.contains(expected), "Missing \(expected) in \(fonts)")
    }
    XCTAssertFalse(fonts.contains(#"mathvariant="bold""#))
    XCTAssertFalse(fonts.contains(#"mathvariant="double-struck""#))
    XCTAssertFalse(fonts.contains(#"mathvariant="fraktur""#))
    XCTAssertFalse(fonts.contains(#"mathvariant="script""#))

    let textModes = try TeXRenderer.render(#"\text{if } x > 0 \textbf{ and } \textit{strict} \texttt{ok} \textsf{ui}"#)
    XCTAssertTrue(textModes.contains("<mtext>if\u{00A0}</mtext>"))
    XCTAssertTrue(textModes.contains(#"<mtext style="font-weight:bold">"#))
    XCTAssertTrue(textModes.contains(#"<mtext style="font-style:italic">strict</mtext>"#))
    XCTAssertTrue(textModes.contains(#"<mtext style="font-family:monospace">ok</mtext>"#))
    XCTAssertTrue(textModes.contains(#"<mtext style="font-family:sans-serif">ui</mtext>"#))
  }

  func testSpacingClampingColorBoxCancelPhantomAndSubstack() throws {
    let posClamp = try TeXRenderer.render(#"\hspace{25em}"#)
    XCTAssertTrue(posClamp.contains(#"<mspace width="20em"/>"#))
    XCTAssertFalse(posClamp.contains("25em"))

    let negClamp = try TeXRenderer.render(#"\hspace{-25em}"#)
    XCTAssertTrue(negClamp.contains(#"<mspace width="-20em"/>"#))

    let ptConvert = try TeXRenderer.render(#"\hspace{10pt} + \quad + \qquad + \enspace + \, + \: + \; + \! + \ "#)
    XCTAssertTrue(ptConvert.contains(#"<mspace width="1em"/>"#))
    XCTAssertTrue(ptConvert.contains(#"<mspace width="2em"/>"#))
    XCTAssertTrue(ptConvert.contains(#"<mspace width="0.5em"/>"#))
    XCTAssertTrue(ptConvert.contains(#"<mspace width="0.1667em"/>"#))
    XCTAssertTrue(ptConvert.contains(#"<mspace width="-0.1667em"/>"#))

    let styled = try TeXRenderer.render(#"\boxed{x} + \cancel{y} + \textcolor{#1a2b3c}{z} + {\color{crimson} w} + \phantom{p} + \hphantom{q} + \vphantom{r} + \strut + \sum_{\substack{i>0 \\ j>0}} a_{ij}"#, displayMode: true)
    XCTAssertTrue(styled.contains(#"class="tex-boxed""#))
    XCTAssertTrue(styled.contains(#"class="tex-cancel""#))
    XCTAssertTrue(styled.contains(#"style="color:#1a2b3c""#))
    XCTAssertTrue(styled.contains(#"style="color:crimson""#))
    XCTAssertTrue(styled.contains("<mphantom><mi>p</mi></mphantom>"))
    XCTAssertTrue(styled.contains(#"<mpadded height="0px" depth="0px"><mphantom><mi>q</mi></mphantom></mpadded>"#))
    XCTAssertTrue(styled.contains(#"<mpadded width="0px"><mphantom><mi>r</mi></mphantom></mpadded>"#))
    XCTAssertTrue(styled.contains(#"<mstyle scriptlevel="1"><mtable rowspacing="0.1em">"#))

    for badDim in [#"\hspace{1e309em}"#, #"\hspace{2abc}"#, #"\kern1e309em"#, #"\hspace{}"#] {
      XCTAssertThrowsError(try TeXRenderer.render(badDim)) { err in
        guard case TeXError.invalidDimension = err else {
          XCTFail("Expected invalidDimension for \(badDim), got \(err)")
          return
        }
      }
    }

    for badColor in [#"\textcolor{url(evil)}{x}"#, #"\color{red;background:blue} x"#, #"\textcolor{#12345}{x}"#, #"\textcolor{rgb(1,2,3)}{x}"#] {
      XCTAssertThrowsError(try TeXRenderer.render(badColor)) { err in
        guard case TeXError.invalidColor = err else {
          XCTFail("Expected invalidColor for \(badColor), got \(err)")
          return
        }
      }
    }
  }

  func testEnvironmentsTagsAndArraySpecs() throws {
    let pmatrix = try TeXRenderer.render(#"\begin{pmatrix} a & b \\ c & d \end{pmatrix}"#, displayMode: true)
    XCTAssertTrue(pmatrix.contains(#"form="prefix">(</mo><mtable>"#))
    XCTAssertTrue(pmatrix.contains(#"</mtable><mo stretchy="true" fence="true" form="postfix">)</mo>"#))
    XCTAssertEqual(countOccurrences(of: "<mtr>", in: pmatrix), 2)
    XCTAssertEqual(countOccurrences(of: "<mtd>", in: pmatrix), 4)

    let cases = try TeXRenderer.render(#"\begin{cases} x & \text{if } x \geq 0 \\ -x & \text{if } x < 0 \end{cases}"#, displayMode: true)
    XCTAssertTrue(cases.contains(#"form="prefix">{</mo><mtable columnalign="left left">"#))

    let align = try TeXRenderer.render(
      #"\begin{align} a &= 1 \tag{7} \\ b &= 2 \tag*{*} \\ c &= 3 \\ d &= 4 \notag \end{align}"#,
      displayMode: true
    )
    XCTAssertTrue(align.contains(#"<mtd class="tex-eqn-tag" style="text-align:right"><mtext>(7)</mtext></mtd>"#))
    XCTAssertTrue(align.contains(#"<mtd class="tex-eqn-tag" style="text-align:right"><mtext>*</mtext></mtd>"#))
    XCTAssertTrue(align.contains(#"<mtd class="tex-eqn-num" style="text-align:right"><mtext>(1)</mtext></mtd>"#))
    XCTAssertTrue(align.contains("<mtd></mtd></mtr>"))

    let alignStar = try TeXRenderer.render(#"\begin{align*} x &= 1 \\ y &= 2 \end{align*}"#, displayMode: true)
    XCTAssertFalse(alignStar.contains("tex-eqn-num"))
    XCTAssertFalse(alignStar.contains("tex-eqn-tag"))
    XCTAssertTrue(alignStar.contains(#"columnalign="right left""#))

    let gather = try TeXRenderer.render(#"\begin{gather} a = 1 \\[1em] b = 2 \nonumber \end{gather}"#, displayMode: true)
    XCTAssertTrue(gather.contains(#"rowspacing="1.25em""#))
    XCTAssertTrue(gather.contains("<mtext>(1)</mtext>"))

    let eq = try TeXRenderer.render(#"\begin{equation} E = mc^2 \tag{42} \end{equation}"#, displayMode: true)
    XCTAssertTrue(eq.contains("<mtext>(42)</mtext>"))

    let arr = try TeXRenderer.render(#"\begin{array}{|l|c:r|} \hline a & b & c \\ \hline d & e & f \\ \hline \end{array}"#, displayMode: true)
    XCTAssertTrue(arr.contains(#"columnalign="left center right""#))
    XCTAssertTrue(arr.contains(#"columnlines="solid dashed""#))
    XCTAssertTrue(arr.contains(#"rowlines="solid""#))
    XCTAssertTrue(arr.contains("border-left:1px solid currentColor"))
    XCTAssertTrue(arr.contains("border-right:1px solid currentColor"))
    XCTAssertTrue(arr.contains("border-top:1px solid currentColor"))
    XCTAssertTrue(arr.contains("border-bottom:1px solid currentColor"))
  }

  func testUntrustedCommandsRejectedEverywhere() {
    let untrusted = [
      #"\href{https://example.com}{click}"#,
      #"\url{https://example.com}"#,
      #"\htmlClass{evil}{x}"#,
      #"\htmlId{x}{y}"#,
      #"\htmlStyle{color:red}{x}"#,
      #"\htmlData{a=b}{x}"#,
      #"\includegraphics{foo.png}"#,
      #"\def\foo{bar}\foo"#,
      #"\gdef\foo{bar}"#,
      #"\edef\foo{bar}"#,
      #"\xdef\foo{bar}"#,
      #"\newcommand{\foo}{bar}"#,
      #"\renewcommand{\foo}{bar}"#,
      #"\let\a\b"#,
      #"\input{/etc/passwd}"#,
      #"\include{secret}"#,
      #"\write18{id}"#,
      #"\catcode`\@=11"#,
      #"\special{raw}"#,
      #"\text{\href{javascript:alert(1)}{x}}"#,
    ]
    for sample in untrusted {
      XCTAssertThrowsError(try TeXRenderer.render(sample), "Expected untrusted rejection for \(sample)") { err in
        guard case TeXError.untrustedCommand = err else {
          XCTFail("Expected untrustedCommand for \(sample), got \(err)")
          return
        }
      }
    }
  }

  func testStructuralErrorsAndDoSBounds() {
    XCTAssertThrowsError(try TeXRenderer.render("   % only comment\n")) { err in
      XCTAssertEqual(err as? TeXError, .emptyInput)
    }

    let oversized = String(repeating: "a", count: 65_537)
    XCTAssertThrowsError(try TeXRenderer.render(oversized)) { err in
      XCTAssertEqual(err as? TeXError, .inputTooLarge)
    }

    let deep = String(repeating: "{", count: 65) + "x" + String(repeating: "}", count: 65)
    XCTAssertThrowsError(try TeXRenderer.render(deep)) { err in
      XCTAssertEqual(err as? TeXError, .nestingTooDeep)
    }

    let tooManyTokens = String(repeating: "x ", count: 9_000)
    XCTAssertThrowsError(try TeXRenderer.render(tooManyTokens)) { err in
      XCTAssertEqual(err as? TeXError, .tokenLimitExceeded)
    }

    XCTAssertThrowsError(try TeXRenderer.render("{x + y")) { err in
      XCTAssertEqual(err as? TeXError, .unclosedGroup)
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\left( x + y"#)) { err in
      XCTAssertEqual(err as? TeXError, .unmatchedDelimiter)
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\begin{pmatrix} a \end{bmatrix}"#)) { err in
      XCTAssertEqual(err as? TeXError, .mismatchedEnvironment(expected: "pmatrix", found: "bmatrix"))
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\begin{bogus} a \end{bogus}"#)) { err in
      XCTAssertEqual(err as? TeXError, .unknownEnvironment("bogus"))
    }

    XCTAssertThrowsError(try TeXRenderer.render(#"\frac{1}"#)) { err in
      XCTAssertEqual(err as? TeXError, .missingArgument("\\frac"))
    }
  }

  func testCombiningMarkEscapingAndFallbackHTML() throws {
    // Valid formula containing HTML metacharacters inside `\text{...}` escapes every byte.
    let validText = #"\text{</span><img src=x onerror='alert(1)'>}"#
    let renderedValid = try TeXRenderer.render(validText)
    XCTAssertFalse(renderedValid.contains("<img"))
    XCTAssertTrue(renderedValid.contains("&lt;/span&gt;&lt;img src=x onerror=&#39;alert(1)&#39;&gt;"))

    // Invalid formula falls back to escaped span with combining marks preserved safely.
    let combiningSource = "a <\u{0338} b >\u{0338} c &\u{0301} \"\u{034F} '\u{0301} \\unknowncmd"
    let html = TeXRenderer.renderHTML(combiningSource, displayMode: true)
    let prefix = #"<span class="tex-formula tex-formula-error" data-tex-display="block" title="Formula could not be rendered; original notation shown.">"#
    let suffix = "</span>"
    XCTAssertTrue(html.hasPrefix(prefix))
    XCTAssertTrue(html.hasSuffix(suffix))
    let inner = String(html.dropFirst(prefix.count).dropLast(suffix.count))
    XCTAssertEqual(inner, "a &lt;\u{0338} b &gt;\u{0338} c &amp;\u{0301} &quot;\u{034F} &#39;\u{0301} \\unknowncmd")
    for byte in inner.utf8 {
      XCTAssertNotEqual(byte, 0x3C)
      XCTAssertNotEqual(byte, 0x3E)
      XCTAssertNotEqual(byte, 0x22)
      XCTAssertNotEqual(byte, 0x27)
    }

    // Illegal XML 1.0 control characters are stripped from fallback and annotation output.
    let controlSource = "x + \u{0000}\u{0007}\u{000B}1"
    let withAnnotation = try TeXRenderer.render(controlSource, includeSourceAnnotation: true)
    XCTAssertFalse(withAnnotation.utf8.contains(0x00))
    XCTAssertFalse(withAnnotation.utf8.contains(0x07))
    XCTAssertFalse(withAnnotation.utf8.contains(0x0B))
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
