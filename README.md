# TeXUtilities, as used in [gnorium.com](https://gnorium.com)

A 100% pure-Swift TeX mathematical notation to Presentation MathML Core compiler with zero JavaScript and zero external dependencies. It compiles mathematical notation directly into standards-compliant MathML Core; it does not perform numerical computation or compile full LaTeX documents.

## Overview

`TeXRenderer.render(_:displayMode:includeSourceAnnotation:)` parses TeX math directly into a `<math xmlns="http://www.w3.org/1998/Math/MathML" display="inline|block">` element (optionally wrapped in `<semantics>` with an `application/x-tex` `<annotation>`). `TeXRenderer.renderHTML(_:displayMode:includeSourceAnnotation:)` returns the compiled MathML or, on invalid input, an escaped `<span class="tex-formula tex-formula-error">` preserving the original source visibly.

Formulas are passed without surrounding dollar delimiters; the package does not scan prose for mathematical notation. URL, raw HTML, image, macro-definition, and file I/O commands are rejected as untrusted, nesting depth, input bytes, token count, and dimensions are strictly bounded, and every text node and attribute is XML-escaped at the UTF-8 byte level.

## Features

- Zero JavaScript and zero external dependencies (Swift standard library only, `Sendable`)
- Presentation MathML Core output using real Unicode Mathematical Alphanumeric Symbols for math fonts (`\mathbf`, `\mathbb`, `\mathcal`, `\mathfrak`, `\mathscr`, `\mathsf`, `\mathtt`, `\mathit`, `\boldsymbol`, `\bm`)
- Broad mathematical coverage: Greek/Hebrew/letterlike symbols, binary/relational/arrow/set/logic/big operators, named functions, fractions, binomials, infix operators, radicals, scripts and limits, accents, stretchy and sized delimiters, spacing, colors, boxes, cancellation, and matrix/cases/align/gather/equation/array environments
- Security and DoS bounds: 65,536-byte input cap, 64-level nesting limit, 16,384-token limit, symmetric `±20em` dimension clamping, strict CSS color allowlist, untrusted-command rejection, and combining-mark-safe UTF-8 byte escaping

## Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/gnorium/tex-utilities", branch: "main")
]
```

Add `.product(name: "TeXUtilities", package: "tex-utilities")` to your target.

## Usage

```swift
import TeXUtilities

let mathml = try TeXRenderer.render(#"\frac{-b \pm \sqrt{b^2 - 4ac}}{2a}"#, displayMode: true)
let html = TeXRenderer.renderHTML(#"\sum_{i=1}^{n} i^2 = \frac{n(n+1)(2n+1)}{6}"#, displayMode: true)
```

In Gnorium, WebComponents' `TeXView` renders formulas directly on the server via `TeXRenderer.renderHTML(_:displayMode:)` with zero client-side math scripts or stylesheets.

## Requirements

- Swift 6.2 or later (macOS 14+, Linux, iOS, or Embedded Swift)

## License

Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE).

## Related Packages

- [admin-core](https://github.com/gnorium/admin-core) - Core admin functionalities for web applications
- [artifact-core](https://github.com/gnorium/artifact-core) - IIIF Presentation API v3 types + deep zoom viewer
- [design-tokens](https://github.com/gnorium/design-tokens) - Universal design tokens based on Apple HIG
- [diff-engine](https://github.com/gnorium/diff-engine) - Platform-agnostic character-level diff engine
- [embedded-swift-utilities](https://github.com/gnorium/embedded-swift-utilities) - Utility functions for Embedded Swift environments
- [markdown-utilities](https://github.com/gnorium/markdown-utilities) - Markdown rendering with extended syntax
- [web-apis](https://github.com/gnorium/web-apis) - Web API implementations for Swift WebAssembly
- [web-builders](https://github.com/gnorium/web-builders) - HTML, CSS, JS, and SVG DSL builders
- [web-components](https://github.com/gnorium/web-components) - Reusable UI components for web applications
- [web-formats](https://github.com/gnorium/web-formats) - Structured data format builders
- [web-security](https://github.com/gnorium/web-security) - Portable security utilities for web applications
- [web-tests](https://github.com/gnorium/web-tests) - Swift browser testing across Chrome and Safari
- [web-types](https://github.com/gnorium/web-types) - Shared web types for web applications
- [xml-utilities](https://github.com/gnorium/xml-utilities) - XML and TEI rendering utilities
