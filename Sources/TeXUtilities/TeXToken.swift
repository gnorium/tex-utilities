internal enum TeXToken: Equatable, Sendable {
  case controlSequence(String)
  case openBrace
  case closeBrace
  case superscript
  case subscript_
  case alignmentTab
  case tilde
  case apostrophe
  case letter(String)
  case digit(UInt8)
  case symbol(String)
  case whitespace

  static func == (lhs: TeXToken, rhs: TeXToken) -> Bool {
    switch (lhs, rhs) {
    case (.openBrace, .openBrace),
      (.closeBrace, .closeBrace),
      (.superscript, .superscript),
      (.subscript_, .subscript_),
      (.alignmentTab, .alignmentTab),
      (.tilde, .tilde),
      (.apostrophe, .apostrophe),
      (.whitespace, .whitespace):
      return true
    case (.controlSequence(let a), .controlSequence(let b)):
      return utf8Equals(a, b)
    case (.letter(let a), .letter(let b)):
      return utf8Equals(a, b)
    case (.digit(let a), .digit(let b)):
      return a == b
    case (.symbol(let a), .symbol(let b)):
      return utf8Equals(a, b)
    default:
      return false
    }
  }

  var displayText: String {
    switch self {
    case .controlSequence(let name): return utf8Concat("\\", name)
    case .openBrace: return "{"
    case .closeBrace: return "}"
    case .superscript: return "^"
    case .subscript_: return "_"
    case .alignmentTab: return "&"
    case .tilde: return "~"
    case .apostrophe: return "'"
    case .letter(let text): return text
    case .digit(let byte): return utf8String(asciiByte: byte)
    case .symbol(let text): return text
    case .whitespace: return " "
    }
  }
}

internal enum TeXTokenizer {
  static let maxInputBytes = 65_536
  static let maxTokens = 16_384

  static func tokenize(_ source: String) throws(TeXError) -> [TeXToken] {
    let bytes = Array(source.utf8)
    guard bytes.count <= maxInputBytes else {
      throw TeXError.inputTooLarge
    }

    var tokens: [TeXToken] = []
    tokens.reserveCapacity(min(bytes.count, 1024))

    var pos = 0

    func appendToken(_ token: TeXToken) throws(TeXError) {
      if tokens.count >= maxTokens {
        throw TeXError.tokenLimitExceeded
      }
      tokens.append(token)
    }

    /// Consumes any immediately following Unicode combining marks (General Category Mn or Mc)
    /// and returns the UTF-8 slice spanning `[baseStart..<pos]`.
    func consumeCombiningMarks(from baseStart: Int) -> String {
      while pos < bytes.count {
        let decoded = utf8DecodeScalar(in: bytes, at: pos)
        if TeXUnicodeTables.isCombiningMark(decoded.value) {
          pos = decoded.nextIndex
        } else {
          break
        }
      }
      return String(decoding: bytes[baseStart..<pos], as: UTF8.self)
    }

    while pos < bytes.count {
      let scalarStart = pos
      let decoded = utf8DecodeScalar(in: bytes, at: pos)
      let value = decoded.value

      // Comment: `%` consumes through end of line and leading spaces/tabs on next line.
      if value == 0x25 {
        pos = decoded.nextIndex
        while pos < bytes.count {
          let b = bytes[pos]
          pos += 1
          if b == 0x0A {
            break
          }
          if b == 0x0D {
            if pos < bytes.count && bytes[pos] == 0x0A {
              pos += 1
            }
            break
          }
        }
        while pos < bytes.count && (bytes[pos] == 0x20 || bytes[pos] == 0x09) {
          pos += 1
        }
        continue
      }

      // Control sequence: `\` followed by ASCII letters (word) or single scalar (symbol).
      if value == 0x5C {
        pos = decoded.nextIndex
        guard pos < bytes.count else {
          throw TeXError.unexpectedToken("\\")
        }
        let nextStart = pos
        let nextDecoded = utf8DecodeScalar(in: bytes, at: pos)
        if isASCIILetter(nextDecoded.value) {
          pos = nextDecoded.nextIndex
          while pos < bytes.count && isASCIILetter(UInt32(bytes[pos])) {
            pos += 1
          }
          let name = String(decoding: bytes[nextStart..<pos], as: UTF8.self)
          // TeX consumes ASCII spaces/tabs immediately following a control word.
          while pos < bytes.count && (bytes[pos] == 0x20 || bytes[pos] == 0x09) {
            pos += 1
          }
          try appendToken(.controlSequence(name))
        } else {
          pos = nextDecoded.nextIndex
          let symVal = nextDecoded.value
          if symVal == 0x20 || symVal == 0x09 || symVal == 0x0A || symVal == 0x0D {
            try appendToken(.controlSequence(" "))
          } else {
            let symStr = String(decoding: bytes[nextStart..<pos], as: UTF8.self)
            try appendToken(.controlSequence(symStr))
          }
        }
        continue
      }

      // Skip illegal XML 1.0 control characters and noncharacters.
      if (value < 0x20 && !isASCIIWhitespace(value)) || value == 0x7F || value == 0xFFFE
        || value == 0xFFFF
      {
        pos = decoded.nextIndex
        continue
      }

      // ASCII whitespace run collapsed to a single token.
      if isASCIIWhitespace(value) {
        pos = decoded.nextIndex
        while pos < bytes.count && isASCIIWhitespace(UInt32(bytes[pos])) {
          pos += 1
        }
        if case .whitespace = tokens.last {
          // Already terminated by whitespace.
        } else {
          try appendToken(.whitespace)
        }
        continue
      }

      pos = decoded.nextIndex

      // Structural TeX metacharacters never absorb trailing combining marks.
      switch value {
      case 0x7B:
        try appendToken(.openBrace)
      case 0x7D:
        try appendToken(.closeBrace)
      case 0x5E:
        try appendToken(.superscript)
      case 0x5F:
        try appendToken(.subscript_)
      case 0x26:
        try appendToken(.alignmentTab)
      case 0x7E:
        try appendToken(.tilde)
      case 0x27:
        try appendToken(.apostrophe)
      case 0x24:
        try appendToken(.symbol("$"))
      case 0x30...0x39:
        let afterBase = pos
        let cluster = consumeCombiningMarks(from: scalarStart)
        if pos == afterBase {
          try appendToken(.digit(UInt8(value)))
        } else {
          try appendToken(.symbol(cluster))
        }
      case 0x41...0x5A, 0x61...0x7A:
        let cluster = consumeCombiningMarks(from: scalarStart)
        try appendToken(.letter(cluster))
      default:
        let cluster = consumeCombiningMarks(from: scalarStart)
        try appendToken(.symbol(cluster))
      }
    }

    return tokens
  }

  private static func isASCIILetter(_ v: UInt32) -> Bool {
    (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A)
  }

  private static func isASCIIWhitespace(_ v: UInt32) -> Bool {
    v == 0x20 || v == 0x09 || v == 0x0A || v == 0x0D || v == 0x0C
  }
}
