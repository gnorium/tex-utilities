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
      return "Untrusted TeX command: \(command)."
    case .unexpectedToken(let token):
      return "Unexpected TeX token: \(token)."
    case .unclosedGroup:
      return "Unclosed TeX group or environment."
    case .unmatchedDelimiter:
      return "Unmatched or invalid TeX delimiter."
    case .mismatchedEnvironment(let expected, let found):
      return "Mismatched TeX environment: expected \\end{\(expected)}, found \\end{\(found)}."
    case .unknownEnvironment(let name):
      return "Unknown TeX environment: \(name)."
    case .missingArgument(let command):
      return "Missing required argument for \(command)."
    case .invalidDimension(let raw):
      return "Invalid TeX dimension: \(raw)."
    case .invalidColor(let raw):
      return "Invalid TeX color: \(raw)."
    }
  }
}
