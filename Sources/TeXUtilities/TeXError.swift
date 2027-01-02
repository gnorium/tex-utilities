/// Errors thrown when compiling TeX mathematical notation into Presentation MathML Core.
public enum TeXError: Error, Equatable, Sendable, CustomStringConvertible {
  case emptyInput
  case inputTooLarge
  case nestingTooDeep
  case tokenLimitExceeded
  case untrustedCommand(String)
  case unexpectedToken(String)
  case unclosedGroup
  case unmatchedDelimiter
  case mismatchedEnvironment(expected: String, found: String)
  case unknownEnvironment(String)
  case missingArgument(String)
  case invalidDimension(String)
  case invalidColor(String)

  public static func == (lhs: TeXError, rhs: TeXError) -> Bool {
    switch (lhs, rhs) {
    case (.emptyInput, .emptyInput),
      (.inputTooLarge, .inputTooLarge),
      (.nestingTooDeep, .nestingTooDeep),
      (.tokenLimitExceeded, .tokenLimitExceeded),
      (.unclosedGroup, .unclosedGroup),
      (.unmatchedDelimiter, .unmatchedDelimiter):
      return true
    case (.untrustedCommand(let a), .untrustedCommand(let b)):
      return utf8Equals(a, b)
    case (.unexpectedToken(let a), .unexpectedToken(let b)):
      return utf8Equals(a, b)
    case (.mismatchedEnvironment(let ea, let fa), .mismatchedEnvironment(let eb, let fb)):
      return utf8Equals(ea, eb) && utf8Equals(fa, fb)
    case (.unknownEnvironment(let a), .unknownEnvironment(let b)):
      return utf8Equals(a, b)
    case (.missingArgument(let a), .missingArgument(let b)):
      return utf8Equals(a, b)
    case (.invalidDimension(let a), .invalidDimension(let b)):
      return utf8Equals(a, b)
    case (.invalidColor(let a), .invalidColor(let b)):
      return utf8Equals(a, b)
    default:
      return false
    }
  }

  public var description: String {
    switch self {
    case .emptyInput:
      return "TeX formula is empty."
    case .inputTooLarge:
      return "TeX formula exceeds maximum input size."
    case .nestingTooDeep:
      return "TeX formula exceeds maximum nesting depth."
    case .tokenLimitExceeded:
      return "TeX formula exceeds maximum token limit."
    case .untrustedCommand(let command):
      return utf8Concat("Untrusted TeX command: ", command, ".")
    case .unexpectedToken(let token):
      return utf8Concat("Unexpected TeX token: ", token, ".")
    case .unclosedGroup:
      return "Unclosed TeX group or environment."
    case .unmatchedDelimiter:
      return "Unmatched or invalid TeX delimiter."
    case .mismatchedEnvironment(let expected, let found):
      return utf8Concat(
        "Mismatched TeX environment: expected \\end{", expected, "}, found \\end{", found, "}."
      )
    case .unknownEnvironment(let name):
      return utf8Concat("Unknown TeX environment: ", name, ".")
    case .missingArgument(let command):
      return utf8Concat("Missing required argument for ", command, ".")
    case .invalidDimension(let raw):
      return utf8Concat("Invalid TeX dimension: ", raw, ".")
    case .invalidColor(let raw):
      return utf8Concat("Invalid TeX color: ", raw, ".")
    }
  }
}
