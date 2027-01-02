// Pure-Swift UTF-8 byte helpers for Embedded Swift / WASI compatibility.
// Zero Foundation imports and zero stdlib Unicode normalization calls.

internal struct TeXByteBuffer: Sendable {
  var bytes: [UInt8] = []

  init(capacity: Int = 0) {
    if capacity > 0 {
      bytes.reserveCapacity(capacity)
    }
  }

  var isEmpty: Bool {
    bytes.isEmpty
  }

  mutating func reserveCapacity(_ capacity: Int) {
    bytes.reserveCapacity(capacity)
  }

  mutating func clear() {
    bytes.removeAll(keepingCapacity: true)
  }

  mutating func append(_ byte: UInt8) {
    bytes.append(byte)
  }

  mutating func append(_ string: String) {
    bytes.append(contentsOf: string.utf8)
  }

  mutating func append(_ slice: ArraySlice<UInt8>) {
    bytes.append(contentsOf: slice)
  }

  mutating func appendScalar(_ value: UInt32) {
    if value <= 0x7F {
      bytes.append(UInt8(value))
    } else if value <= 0x7FF {
      bytes.append(UInt8(0xC0 | (value >> 6)))
      bytes.append(UInt8(0x80 | (value & 0x3F)))
    } else if value <= 0xFFFF {
      bytes.append(UInt8(0xE0 | (value >> 12)))
      bytes.append(UInt8(0x80 | ((value >> 6) & 0x3F)))
      bytes.append(UInt8(0x80 | (value & 0x3F)))
    } else if value <= 0x10FFFF {
      bytes.append(UInt8(0xF0 | (value >> 18)))
      bytes.append(UInt8(0x80 | ((value >> 12) & 0x3F)))
      bytes.append(UInt8(0x80 | ((value >> 6) & 0x3F)))
      bytes.append(UInt8(0x80 | (value & 0x3F)))
    }
  }

  mutating func appendUInt64(_ value: UInt64) {
    if value == 0 {
      bytes.append(0x30)
      return
    }
    var n = value
    var rev: [UInt8] = []
    rev.reserveCapacity(20)
    while n > 0 {
      rev.append(0x30 + UInt8(n % 10))
      n /= 10
    }
    var i = rev.count - 1
    while i >= 0 {
      bytes.append(rev[i])
      i -= 1
    }
  }

  mutating func appendInt(_ value: Int) {
    if value < 0 {
      bytes.append(0x2D)
    }
    appendUInt64(UInt64(value.magnitude))
  }

  /// Appends XML/HTML-escaped UTF-8 bytes, escaping `&`, `<`, `>`, `"`, `'` at
  /// the byte level and stripping illegal XML 1.0 control characters and
  /// noncharacters (`U+FFFE`, `U+FFFF`).
  mutating func appendEscapedXML(_ source: String) {
    let srcBytes = Array(source.utf8)
    bytes.reserveCapacity(bytes.count + srcBytes.count)

    var i = 0
    while i < srcBytes.count {
      let byte = srcBytes[i]
      // Strip illegal XML 1.0 control characters (0x00–0x08, 0x0B, 0x0C, 0x0E–0x1F, 0x7F).
      if (byte < 0x20 && byte != 0x09 && byte != 0x0A && byte != 0x0D) || byte == 0x7F {
        i += 1
        continue
      }
      // Strip Unicode noncharacters U+FFFE (EF BF BE) and U+FFFF (EF BF BF) illegal in XML 1.0.
      if byte == 0xEF && i + 2 < srcBytes.count && srcBytes[i + 1] == 0xBF
        && (srcBytes[i + 2] == 0xBE || srcBytes[i + 2] == 0xBF)
      {
        i += 3
        continue
      }

      switch byte {
      case 0x26: append("&amp;")
      case 0x3C: append("&lt;")
      case 0x3E: append("&gt;")
      case 0x22: append("&quot;")
      case 0x27: append("&#39;")
      default: bytes.append(byte)
      }
      i += 1
    }
  }

  func build() -> String {
    String(decoding: bytes, as: UTF8.self)
  }
}

@inline(__always)
internal func utf8IsEmpty(_ s: String) -> Bool {
  s.utf8.isEmpty
}

@inline(__always)
internal func utf8Equals(_ lhs: String, _ rhs: String) -> Bool {
  let l = lhs.utf8
  let r = rhs.utf8
  if l.count != r.count { return false }
  return l.elementsEqual(r)
}

@inline(__always)
internal func utf8OptionalEquals(_ lhs: String?, _ rhs: String?) -> Bool {
  switch (lhs, rhs) {
  case (.none, .none):
    return true
  case (.some(let a), .some(let b)):
    return utf8Equals(a, b)
  default:
    return false
  }
}

@inline(__always)
internal func utf8Compare(_ lhs: String, _ rhs: String) -> Int {
  var li = lhs.utf8.makeIterator()
  var ri = rhs.utf8.makeIterator()
  while true {
    switch (li.next(), ri.next()) {
    case (.none, .none):
      return 0
    case (.none, .some):
      return -1
    case (.some, .none):
      return 1
    case (.some(let a), .some(let b)):
      if a != b {
        return Int(a) - Int(b)
      }
    }
  }
}

internal func utf8Concat(_ a: String, _ b: String) -> String {
  var buf = TeXByteBuffer(capacity: a.utf8.count + b.utf8.count)
  buf.append(a)
  buf.append(b)
  return buf.build()
}

internal func utf8Concat(_ a: String, _ b: String, _ c: String) -> String {
  var buf = TeXByteBuffer(capacity: a.utf8.count + b.utf8.count + c.utf8.count)
  buf.append(a)
  buf.append(b)
  buf.append(c)
  return buf.build()
}

internal func utf8Concat(_ a: String, _ b: String, _ c: String, _ d: String, _ e: String) -> String {
  var buf = TeXByteBuffer(
    capacity: a.utf8.count + b.utf8.count + c.utf8.count + d.utf8.count + e.utf8.count
  )
  buf.append(a)
  buf.append(b)
  buf.append(c)
  buf.append(d)
  buf.append(e)
  return buf.build()
}

internal func utf8Join(_ parts: [String], separator: String) -> String {
  if parts.isEmpty { return "" }
  var buf = TeXByteBuffer()
  var i = 0
  while i < parts.count {
    if i > 0 {
      buf.append(separator)
    }
    buf.append(parts[i])
    i += 1
  }
  return buf.build()
}

internal func utf8String(repeating unit: String, count: Int) -> String {
  guard count > 0 else { return "" }
  var buf = TeXByteBuffer(capacity: unit.utf8.count * count)
  var i = 0
  while i < count {
    buf.append(unit)
    i += 1
  }
  return buf.build()
}

internal func utf8String(scalarValue value: UInt32) -> String {
  var buf = TeXByteBuffer(capacity: 4)
  buf.appendScalar(value)
  return buf.build()
}

internal func utf8String(asciiByte byte: UInt8) -> String {
  String(decoding: [byte], as: UTF8.self)
}

internal func utf8IntToString(_ value: Int) -> String {
  var buf = TeXByteBuffer(capacity: 12)
  buf.appendInt(value)
  return buf.build()
}

internal func utf8ScalarCount(_ s: String) -> Int {
  var count = 0
  for byte in s.utf8 {
    if (byte & 0xC0) != 0x80 {
      count += 1
    }
  }
  return count
}

@inline(__always)
internal func utf8DecodeScalar(in bytes: [UInt8], at index: Int) -> (value: UInt32, nextIndex: Int) {
  let b0 = bytes[index]
  if b0 < 0x80 {
    return (UInt32(b0), index + 1)
  }
  if (b0 & 0xE0) == 0xC0 && index + 1 < bytes.count {
    let val = (UInt32(b0 & 0x1F) << 6) | UInt32(bytes[index + 1] & 0x3F)
    return (val, index + 2)
  }
  if (b0 & 0xF0) == 0xE0 && index + 2 < bytes.count {
    let val =
      (UInt32(b0 & 0x0F) << 12)
      | (UInt32(bytes[index + 1] & 0x3F) << 6)
      | UInt32(bytes[index + 2] & 0x3F)
    return (val, index + 3)
  }
  if (b0 & 0xF8) == 0xF0 && index + 3 < bytes.count {
    let val =
      (UInt32(b0 & 0x07) << 18)
      | (UInt32(bytes[index + 1] & 0x3F) << 12)
      | (UInt32(bytes[index + 2] & 0x3F) << 6)
      | UInt32(bytes[index + 3] & 0x3F)
    return (val, index + 4)
  }
  return (0xFFFD, index + 1)
}

internal func utf8FirstScalarValue(_ s: String) -> UInt32? {
  var iter = s.utf8.makeIterator()
  guard let b0 = iter.next() else { return nil }
  if b0 < 0x80 {
    return UInt32(b0)
  }
  if (b0 & 0xE0) == 0xC0, let b1 = iter.next() {
    return (UInt32(b0 & 0x1F) << 6) | UInt32(b1 & 0x3F)
  }
  if (b0 & 0xF0) == 0xE0, let b1 = iter.next(), let b2 = iter.next() {
    return (UInt32(b0 & 0x0F) << 12) | (UInt32(b1 & 0x3F) << 6) | UInt32(b2 & 0x3F)
  }
  if (b0 & 0xF8) == 0xF0, let b1 = iter.next(), let b2 = iter.next(), let b3 = iter.next() {
    return (UInt32(b0 & 0x07) << 18)
      | (UInt32(b1 & 0x3F) << 12)
      | (UInt32(b2 & 0x3F) << 6)
      | UInt32(b3 & 0x3F)
  }
  return 0xFFFD
}

internal func utf8LastScalarValue(_ s: String) -> UInt32? {
  let bytes = Array(s.utf8)
  guard !bytes.isEmpty else { return nil }
  var start = bytes.count - 1
  while start > 0 && (bytes[start] & 0xC0) == 0x80 {
    start -= 1
  }
  return utf8DecodeScalar(in: bytes, at: start).value
}

@inline(__always)
internal func utf8SingleASCIIByte(_ s: String) -> UInt8? {
  var iter = s.utf8.makeIterator()
  guard let b0 = iter.next(), b0 < 0x80 else { return nil }
  guard iter.next() == nil else { return nil }
  return b0
}

internal func utf8BinarySearchContains(_ sorted: [String], _ target: String) -> Bool {
  var lo = 0
  var hi = sorted.count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let cmp = utf8Compare(sorted[mid], target)
    if cmp == 0 {
      return true
    } else if cmp < 0 {
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  return false
}

internal func utf8BinarySearchLookup<Value>(_ sorted: [(String, Value)], _ target: String) -> Value? {
  var lo = 0
  var hi = sorted.count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let cmp = utf8Compare(sorted[mid].0, target)
    if cmp == 0 {
      return sorted[mid].1
    } else if cmp < 0 {
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  return nil
}
