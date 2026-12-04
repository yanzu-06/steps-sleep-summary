///|
/// Tests for number formatting, terminal charts and the three renderers.

// ------------------------------------------------------------ formatting

///|
test "fixed rounds to the requested places" {
  assert_eq(@report.fixed(9123.142857, 2), "9123.14")
  assert_eq(@report.fixed(9123.142857, 0), "9123")
  assert_eq(@report.fixed(7.0, 2), "7.00")
  assert_eq(@report.fixed(0.5, 0), "1")
  assert_eq(@report.fixed(-2.345, 2), "-2.35")
  assert_eq(@report.fixed(0.0, 1), "0.0")
}

///|
test "fixed never leaks floating point residue" {
  // 1.005 is famously not exactly representable; the scaled-integer
  // approach must still produce a clean two-decimal string.
  assert_eq(@report.fixed(1.005, 2).length() <= 5, true)
  assert_eq(@report.fixed(0.1 + 0.2, 1), "0.3")
  assert_eq(@report.fixed(50.2, 1), "50.2")
}

///|
test "thousands separators" {
  assert_eq(@report.thousands(63862), "63,862")
  assert_eq(@report.thousands(999), "999")
  assert_eq(@report.thousands(1000), "1,000")
  assert_eq(@report.thousands(1234567), "1,234,567")
  assert_eq(@report.thousands(0), "0")
  assert_eq(@report.thousands(-1234), "-1,234")
}

///|
test "signed percent always shows a direction" {
  assert_eq(@report.signed_percent(19.66, 1), "+19.7%")
  assert_eq(@report.signed_percent(-3.21, 1), "-3.2%")
  assert_eq(@report.signed_percent(0.0, 1), "0.0%")
}

///|
test "padding aligns by character count" {
  assert_eq(@report.pad_left("7", 3), "  7")
  assert_eq(@report.pad_right("7", 3), "7  ")
  assert_eq(@report.pad_left("abc", 2), "abc")
  assert_eq(@report.pad_right("", 2), "  ")
}

///|
test "plural picks the right form" {
  assert_eq(@report.plural(1, "day", "days"), "day")
  assert_eq(@report.plural(0, "day", "days"), "days")
  assert_eq(@report.plural(2, "day", "days"), "days")
}

///|
test "json strings are escaped" {
  assert_eq(@report.json_string("plain"), "\"plain\"")
  assert_eq(@report.json_string("a\"b"), "\"a\\\"b\"")
  assert_eq(@report.json_string("a\\b"), "\"a\\\\b\"")
  assert_eq(@report.json_string("a\nb"), "\"a\\nb\"")
  assert_eq(@report.json_string("a\tb"), "\"a\\tb\"")
}

// ---------------------------------------------------------------- charts

///|
test "sparkline uses the full block range" {
  let spark = @report.sparkline([0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0])
  assert_eq(spark.char_length(), 8)
  assert_eq(spark.to_array()[0], '▁')
  assert_eq(spark.to_array()[7], '█')
}

///|
test "sparkline of a constant series is flat, not divided by zero" {
  let spark = @report.sparkline([5.0, 5.0, 5.0])
  assert_eq(spark.char_length(), 3)
  assert_eq(spark.to_array()[0], spark.to_array()[1])
}

///|
test "sparkline handles empty and single-value input" {
  assert_eq(@report.sparkline([]), "")
  assert_eq(@report.sparkline([1.0]).char_length(), 1)
}

///|
test "bars fill proportionally" {
  assert_eq(@report.bar(50.0, 100.0, 10).char_length(), 10)
  assert_eq(@report.bar(0.0, 100.0, 10).char_length(), 10)
  assert_eq(@report.bar(100.0, 100.0, 10).to_array()[0], '█')
  assert_eq(@report.bar(0.0, 100.0, 10).to_array()[0], '░')
}

///|
test "bars clamp instead of overflowing" {
  // Over the maximum fills the bar; a zero maximum yields an empty bar.
  assert_eq(@report.bar(200.0, 100.0, 4).to_array()[3], '█')
  assert_eq(@report.bar(5.0, 0.0, 4).to_array()[0], '░')
  assert_eq(@report.bar(5.0, 10.0, 0), "")
  assert_eq(@report.bar(-5.0, 10.0, 4).to_array()[0], '░')
}

///|
test "the daily chart marks goal-meeting days" {
  let parsed = @health.ingest("2026-11-26,2000,7\n2026-11-27,12000,7\n").records
  let chart = @report.daily_chart(parsed, 20, 10000)
  let lines = chart.split("\n").to_array()
  assert_eq(lines.length(), 2)
  assert_true(lines[0].has_prefix("·"))
  assert_true(lines[1].has_prefix("✓"))
  assert_true(lines[1].contains("12,000"))
}

///|
test "the daily chart of no records is empty" {
  assert_eq(@report.daily_chart([], 20, 10000), "")
}
