///|
/// A CSV reader written from scratch, following RFC 4180.
///
/// Supported, and covered by the tests in `csv_test.mbt`:
///   - quoted fields, including delimiters and newlines inside quotes
///   - escaped quotes, written as two double quotes (`""`)
///   - CRLF, LF and lone CR line endings, mixed freely
///   - a leading UTF-8 byte order mark
///   - empty fields, including trailing ones
///   - automatic delimiter detection over `,` `;` tab and `|`
///
/// The reader is a single-pass state machine over the character array.
/// It never throws: malformed input is absorbed as plain text rather
/// than aborting the whole document, because real health-app exports
/// are often hand-edited afterwards.
///
/// Rows are returned in file order. A physically empty line becomes a
/// one-cell row containing an empty string; callers decide whether to
/// drop those (the health layer does).

///|
/// Parse `text`, guessing the delimiter from its first record.
pub fn parse(text : String) -> Array[Array[String]] {
  parse_with(text, delimiter=detect_delimiter(text))
}

///|
/// Parse `text` using an explicit delimiter.
pub fn parse_with(
  text : String,
  delimiter~ : Char,
) -> Array[Array[String]] {
  let chars = text.to_array()
  let n = chars.length()
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let mut buf : Array[Char] = []
  let mut in_quotes = false
  let mut touched = false
  let mut i = 0
  if n > 0 && chars[0] == '\u{FEFF}' {
    i = 1
  }
  while i < n {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < n && chars[i + 1] == '"' {
          buf.push('"')
          i += 2
        } else {
          in_quotes = false
          i += 1
        }
      } else {
        buf.push(c)
        i += 1
      }
    } else if c == '"' && buf.length() == 0 {
      in_quotes = true
      touched = true
      i += 1
    } else if c == delimiter {
      row.push(String::from_array(buf))
      buf = []
      touched = false
      i += 1
    } else if c == '\r' || c == '\n' {
      row.push(String::from_array(buf))
      buf = []
      rows.push(row)
      row = []
      touched = false
      if c == '\r' && i + 1 < n && chars[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
    } else {
      buf.push(c)
      touched = true
      i += 1
    }
  }
  if touched || buf.length() > 0 || row.length() > 0 {
    row.push(String::from_array(buf))
    rows.push(row)
  }
  rows
}

///|
/// Pick the delimiter that splits the first record into the most cells.
///
/// The scan skips leading whitespace, blank lines and `#` comment
/// lines, because a preamble such as `# exported from a phone, edited
/// by hand` contains commas and would otherwise decide the delimiter
/// for a semicolon-separated file. Only the first surviving line is
/// inspected and quoted regions are skipped, so a quoted comma in a
/// header cannot fool it either. Ties and "no candidate found" both
/// fall back to the comma, which keeps single-column files working.
pub fn detect_delimiter(text : String) -> Char {
  let candidates = [',', ';', '\t', '|']
  let counts = [0, 0, 0, 0]
  let chars = text.to_array()
  let n = chars.length()
  let mut in_quotes = false
  let mut at_line_start = true
  let mut in_comment = false
  let mut i = 0
  if n > 0 && chars[0] == '\u{FEFF}' {
    i = 1
  }
  while i < n {
    let c = chars[i]
    if in_comment {
      if c == '\n' || c == '\r' {
        in_comment = false
        at_line_start = true
      }
      i += 1
      continue
    }
    if at_line_start {
      if c == ' ' || c == '\t' {
        i += 1
        continue
      }
      if c == '#' {
        in_comment = true
        at_line_start = false
        i += 1
        continue
      }
      if c == '\n' || c == '\r' {
        i += 1
        continue
      }
      at_line_start = false
    }
    if c == '"' {
      in_quotes = !in_quotes
    } else if !in_quotes && (c == '\n' || c == '\r') {
      break
    } else if !in_quotes {
      let mut k = 0
      while k < candidates.length() {
        if candidates[k] == c {
          counts[k] = counts[k] + 1
        }
        k += 1
      }
    }
    i += 1
  }
  let mut best = 0
  let mut k = 1
  while k < candidates.length() {
    if counts[k] > counts[best] {
      best = k
    }
    k += 1
  }
  candidates[best]
}

///|
/// Render one field back to CSV, quoting only when needed.
///
/// Used by the JSON and Markdown renderers to round-trip values, and
/// tested against `parse_with` so that `unparse` is a true inverse.
pub fn unparse_field(field : String, delimiter~ : Char) -> String {
  // An empty field is written as `""` so that it survives a round trip:
  // a zero-length input is no row at all, not one empty cell.
  let mut needs_quote = field.length() == 0
  for c in field {
    if c == delimiter || c == '"' || c == '\n' || c == '\r' {
      needs_quote = true
    }
  }
  if !needs_quote {
    return field
  }
  let buf : Array[Char] = ['"']
  for c in field {
    if c == '"' {
      buf.push('"')
    }
    buf.push(c)
  }
  buf.push('"')
  String::from_array(buf)
}
