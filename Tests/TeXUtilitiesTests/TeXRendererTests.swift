import TeXUtilities
import XCTest

final class TeXRendererTests: XCTestCase {
  func testFormulaMarkupCannotBecomeHTML() {
    let source = #"\text{</span><img src=x onerror='alert(1)'>} & x"#
    let html = TeXRenderer.placeholder(source)
    XCTAssertFalse(html.contains("<img"))
    XCTAssertTrue(html.contains("&lt;/span&gt;"))
    XCTAssertTrue(html.contains("&#39;alert(1)&#39;"))
    XCTAssertTrue(html.contains(" &amp; x"))
    XCTAssertTrue(html.contains("data-tex-display=\"inline\""))
  }

  func testDisplayMatrixPreservesTeXAndEscapesOnlyHTML() {
    let html = TeXRenderer.placeholder(
      #"\begin{matrix}a & b \\ c & d\end{matrix}"#, displayMode: true)
    XCTAssertEqual(
      html,
      #"<span class="tex-formula" data-tex-display="display">\begin{matrix}a &amp; b \\ c &amp; d\end{matrix}</span>"#)
  }

  func testCombiningMarksAfterHTMLMetacharactersStillEscapeBytes() {
    // NFD mathematical relations (`<\u{0338}`, `>\u{0338}`) and combining marks
    // after `&`, `"`, `'` must escape the ASCII metacharacter while preserving
    // the combining mark scalar.
    let source = "a <\u{0338} b >\u{0338} c &\u{0301} \"\u{034F} '\u{0301}"
    let html = TeXRenderer.placeholder(source)
    XCTAssertEqual(
      html,
      "<span class=\"tex-formula\" data-tex-display=\"inline\">a &lt;\u{0338} b &gt;\u{0338} c &amp;\u{0301} &quot;\u{034F} &#39;\u{0301}</span>"
    )
    // Verify the inner payload contains zero raw `<`, `>`, `"`, `'` bytes.
    let prefix = "<span class=\"tex-formula\" data-tex-display=\"inline\">"
    let suffix = "</span>"
    XCTAssertTrue(html.hasPrefix(prefix))
    XCTAssertTrue(html.hasSuffix(suffix))
    let inner = String(html.dropFirst(prefix.count).dropLast(suffix.count))
    for byte in inner.utf8 {
      XCTAssertNotEqual(byte, 0x3C)
      XCTAssertNotEqual(byte, 0x3E)
      XCTAssertNotEqual(byte, 0x22)
      XCTAssertNotEqual(byte, 0x27)
    }
  }
}
