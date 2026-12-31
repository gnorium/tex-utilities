internal enum TeXToken: Equatable, Sendable {
  case controlSequence(String)
  case openBrace
  case closeBrace
  case superscript
  case subscript_
  case alignmentTab
  case tilde
  case apostrophe
  case letter(Unicode.Scalar)
  case digit(UInt8)
  case symbol(Unicode.Scalar)
  case whitespace

  var displayText: String {
    switch self {
    case .controlSequence(let name): return "\\" + name
    case .openBrace: return "{"
    case .closeBrace: return "}"
    case .superscript: return "^"
    case .subscript_: return "_"
    case .alignmentTab: return "&"
    case .tilde: return "~"
    case .apostrophe: return "'"
    case .letter(let scalar): return String(scalar)
    case .digit(let byte): return String(Unicode.Scalar(byte))
    case .symbol(let scalar): return String(scalar)
    case .whitespace: return " "
    }
  }
}

internal enum TeXTokenizer {
  static let maxInputBytes = 65_536
  static let maxTokens = 16_384

  static func tokenize(_ source: String) throws -> [TeXToken] {
    guard source.utf8.count <= maxInputBytes else {
      throw TeXError.inputTooLarge
    }

    var tokens: [TeXToken] = []
    tokens.reserveCapacity(min(source.utf8.count, 1024))

    let scalars = source.unicodeScalars
    var idx = scalars.startIndex

    func appendToken(_ token: TeXToken) throws {
      if tokens.count >= maxTokens {
        throw TeXError.tokenLimitExceeded
      }
      tokens.append(token)
    }

    while idx < scalars.endIndex {
      let scalar = scalars[idx]
      let value = scalar.value

      // Comment: `%` consumes through end of line and leading spaces/tabs on next line.
      if value == 0x25 {
        idx = scalars.index(after: idx)
        while idx < scalars.endIndex {
          let v = scalars[idx].value
          idx = scalars.index(after: idx)
          if v == 0x0A {
            break
          }
          if v == 0x0D {
            if idx < scalars.endIndex, scalars[idx].value == 0x0A {
              idx = scalars.index(after: idx)
            }
            break
          }
        }
        while idx < scalars.endIndex {
          let v = scalars[idx].value
          if v == 0x20 || v == 0x09 {
            idx = scalars.index(after: idx)
          } else {
            break
          }
        }
        continue
      }

      // Control sequence: `\` followed by ASCII letters (word) or single scalar (symbol).
      if value == 0x5C {
        idx = scalars.index(after: idx)
        guard idx < scalars.endIndex else {
          throw TeXError.unexpectedToken("\\")
        }
        let next = scalars[idx]
        if isASCIILetter(next.value) {
          let start = idx
          idx = scalars.index(after: idx)
          while idx < scalars.endIndex, isASCIILetter(scalars[idx].value) {
            idx = scalars.index(after: idx)
          }
          let name = String(scalars[start..<idx])
          // TeX consumes ASCII spaces/tabs immediately following a control word.
          while idx < scalars.endIndex {
            let ws = scalars[idx].value
            if ws == 0x20 || ws == 0x09 {
              idx = scalars.index(after: idx)
            } else {
              break
            }
          }
          try appendToken(.controlSequence(name))
        } else {
          idx = scalars.index(after: idx)
          let symVal = next.value
          if symVal == 0x20 || symVal == 0x09 || symVal == 0x0A || symVal == 0x0D {
            try appendToken(.controlSequence(" "))
          } else {
            try appendToken(.controlSequence(String(next)))
          }
        }
        continue
      }

      // Skip illegal XML 1.0 control characters and noncharacters.
      if (value < 0x20 && !isASCIIWhitespace(value)) || value == 0x7F || value == 0xFFFE || value == 0xFFFF {
        idx = scalars.index(after: idx)
        continue
      }

      // ASCII whitespace run collapsed to a single token.
      if isASCIIWhitespace(value) {
        idx = scalars.index(after: idx)
        while idx < scalars.endIndex, isASCIIWhitespace(scalars[idx].value) {
          idx = scalars.index(after: idx)
        }
        if tokens.last != .whitespace {
          try appendToken(.whitespace)
        }
        continue
      }

      idx = scalars.index(after: idx)
      switch value {
      case 0x7B: try appendToken(.openBrace)
      case 0x7D: try appendToken(.closeBrace)
      case 0x5E: try appendToken(.superscript)
      case 0x5F: try appendToken(.subscript_)
      case 0x26: try appendToken(.alignmentTab)
      case 0x7E: try appendToken(.tilde)
      case 0x27: try appendToken(.apostrophe)
      case 0x30...0x39: try appendToken(.digit(UInt8(value)))
      case 0x41...0x5A, 0x61...0x7A: try appendToken(.letter(scalar))
      default: try appendToken(.symbol(scalar))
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
