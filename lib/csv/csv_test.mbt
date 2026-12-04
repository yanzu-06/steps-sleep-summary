///|
/// Black-box tests for the CSV reader. Only the public API is used.

///|
fn cells(row : Array[String]) -> Array[String] {
  row
}

///|
test "plain rows split on commas" {
  let rows = @csv.parse("a,b,c\n1,2,3\n")
  assert_eq(rows.length(), 2)
  assert_eq(cells(rows[0]), ["a", "b", "c"])
  assert_eq(cells(rows[1]), ["1", "2", "3"])
}

///|
test "quoted field keeps its delimiter" {
  let rows = @csv.parse("\"a,b\",c\n")
  assert_eq(rows.length(), 1)
  assert_eq(rows[0], ["a,b", "c"])
}

///|
test "escaped quotes become a single quote" {
  let rows = @csv.parse("\"she said \"\"hi\"\"\",x\n")
  assert_eq(rows[0], ["she said \"hi\"", "x"])
}

///|
test "quoted field may contain newlines" {
  let rows = @csv.parse("\"line1\nline2\",b\nnext,row\n")
  assert_eq(rows.length(), 2)
  assert_eq(rows[0][0], "line1\nline2")
  assert_eq(rows[1], ["next", "row"])
}

///|
test "crlf, lf and lone cr are all accepted" {
  let rows = @csv.parse_with("a,b\r\nc,d\ne,f\rg,h", delimiter=',')
  assert_eq(rows.length(), 4)
  assert_eq(rows[0], ["a", "b"])
  assert_eq(rows[1], ["c", "d"])
  assert_eq(rows[2], ["e", "f"])
  assert_eq(rows[3], ["g", "h"])
}

///|
test "a byte order mark is stripped from the first cell" {
  let rows = @csv.parse("\u{FEFF}date,steps\n2026-11-26,2524\n")
  assert_eq(rows[0][0], "date")
  assert_eq(rows[1][0], "2026-11-26")
}

///|
test "empty fields, including a trailing one" {
  let rows = @csv.parse_with("a,,c,\n", delimiter=',')
  assert_eq(rows[0], ["a", "", "c", ""])
}

///|
test "empty input yields no rows" {
  assert_eq(@csv.parse("").length(), 0)
}

///|
test "input without a trailing newline still yields its last row" {
  let rows = @csv.parse("a,b\nc,d")
  assert_eq(rows.length(), 2)
  assert_eq(rows[1], ["c", "d"])
}

///|
test "a physically blank line becomes one empty cell" {
  let rows = @csv.parse("a,b\n\nc,d\n")
  assert_eq(rows.length(), 3)
  assert_eq(rows[1], [""])
}

///|
test "semicolon and tab delimiters are detected" {
  let semi = @csv.parse("date;steps;sleep\n2026-11-26;2524;7.5\n")
  assert_eq(semi[0], ["date", "steps", "sleep"])
  let tab = @csv.parse("date\tsteps\tsleep\n2026-11-26\t2524\t7.5\n")
  assert_eq(tab[1], ["2026-11-26", "2524", "7.5"])
}

///|
test "a quoted comma does not fool delimiter detection" {
  let rows = @csv.parse("\"a,b\";c;d\n")
  assert_eq(rows[0], ["a,b", "c", "d"])
}

///|
test "a comment preamble cannot decide the delimiter" {
  // The preamble is full of commas but the data is semicolon-separated.
  let text = "# exported from a phone, edited by hand, twice\n" +
    "date;steps;sleep_hours\n" +
    "2026-11-26;2524;7.5\n"
  assert_eq(@csv.detect_delimiter(text), ';')
  let rows = @csv.parse(text)
  assert_eq(rows[1], ["date", "steps", "sleep_hours"])
  assert_eq(rows[2], ["2026-11-26", "2524", "7.5"])
}

///|
test "blank lines before the header are skipped when detecting" {
  let text = "\n\n   \ndate\tsteps\tsleep\n2026-11-26\t2524\t7.5\n"
  assert_eq(@csv.detect_delimiter(text), '\t')
}

///|
test "a preamble followed by comma data still works" {
  let text = "# notes: semicolons; everywhere;\ndate,steps,sleep\n2026-11-26,2524,7.5\n"
  assert_eq(@csv.detect_delimiter(text), ',')
}

///|
test "single column input still parses" {
  let rows = @csv.parse("only\none\ncolumn\n")
  assert_eq(rows.length(), 3)
  assert_eq(rows[2], ["column"])
}

///|
test "unclosed quotes absorb the rest of the file instead of failing" {
  let rows = @csv.parse("\"open,field\nstill,open\n")
  assert_eq(rows.length(), 1)
  assert_eq(rows[0][0], "open,field\nstill,open\n")
}

///|
test "unparse_field round-trips through the parser" {
  let samples = ["plain", "with,comma", "quote\"inside", "new\nline", ""]
  for sample in samples {
    let encoded = @csv.unparse_field(sample, delimiter=',')
    let decoded = @csv.parse_with(encoded, delimiter=',')
    assert_eq(decoded.length(), 1)
    assert_eq(decoded[0][0], sample)
  }
}

///|
test "a realistic health export with comments and blank lines" {
  let text = "# exported from Health Connect\r\n" +
    "date,steps,sleep_hours\r\n" +
    "2026-11-26,2524,7.5\r\n" +
    "\r\n" +
    "2026-11-27,4281,6.8\r\n"
  let rows = @csv.parse(text)
  assert_eq(rows.length(), 5)
  assert_eq(rows[0], ["# exported from Health Connect"])
  assert_eq(rows[2], ["2026-11-26", "2524", "7.5"])
  assert_eq(rows[3], [""])
  assert_eq(rows[4], ["2026-11-27", "4281", "6.8"])
}
