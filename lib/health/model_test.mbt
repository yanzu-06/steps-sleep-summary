///|
/// Tests for the domain model, civil calendar arithmetic and CSV ingest.

///|
fn close(actual : Double, expected : Double) -> Unit raise {
  assert_true(
    (actual - expected).abs() < 1.0e-9,
    msg="expected \{expected}, got \{actual}",
  )
}

///|
/// The seven-day example that ships in `example/daily.csv`.
fn sample() -> Array[@health.DailyRecord] {
  @health.ingest(
    "date,steps,sleep_hours\n2026-11-26,2524,7.5\n2026-11-27,4281,6.8\n2026-11-28,8698,7.2\n2026-11-29,18145,6.5\n2026-11-30,10969,7.8\n2026-12-01,5804,7.0\n2026-12-02,13441,7.4\n",
  ).records
}

// ---------------------------------------------------------------- dates

///|
test "day numbers match known calendar dates" {
  let cases = [
    ("1970-01-01", 0),
    ("2000-01-01", 10957),
    ("2024-02-29", 19782),
    ("2026-11-26", 20783),
    ("2026-12-04", 20791),
  ]
  for case in cases {
    match @health.parse_date(case.0) {
      Some(date) => assert_eq(@health.days_from_civil(date), case.1)
      None => assert_true(false, msg="should parse \{case.0}")
    }
  }
}

///|
test "weekdays are Monday-first" {
  let cases = [
    ("1970-01-01", 3), // Thursday
    ("2000-01-01", 5), // Saturday
    ("2026-11-26", 3), // Thursday
    ("2026-11-29", 6), // Sunday
    ("2026-12-04", 4), // Friday
  ]
  for case in cases {
    match @health.parse_date(case.0) {
      Some(date) => assert_eq(@health.weekday(date), case.1)
      None => assert_true(false)
    }
  }
}

///|
test "weekday works before 1970 too" {
  match @health.parse_date("1969-12-29") {
    Some(date) => assert_eq(@health.weekday(date), 0)
    None => assert_true(false)
  }
}

///|
test "impossible dates are rejected" {
  assert_eq(@health.parse_date("2026-02-29"), None)
  assert_eq(@health.parse_date("2024-02-29") is Some(_), true)
  assert_eq(@health.parse_date("2026-13-01"), None)
  assert_eq(@health.parse_date("2026-00-10"), None)
  assert_eq(@health.parse_date("2026-11-31"), None)
  assert_eq(@health.parse_date("26-11-26"), None)
  assert_eq(@health.parse_date("2026/11/26"), None)
  assert_eq(@health.parse_date("not-a-date"), None)
}

///|
test "day number round-trips back to the same date" {
  let dates = [
    "1970-01-01", "1969-12-29", "2000-01-01", "2024-02-29", "2026-11-26", "2026-12-31",
  ]
  for text in dates {
    match @health.parse_date(text) {
      Some(date) =>
        assert_eq(@health.format_days(@health.days_from_civil(date)), text)
      None => assert_true(false)
    }
  }
}

///|
test "weeks start on Monday, including across a year boundary" {
  match @health.parse_date("2026-01-01") {
    Some(date) =>
      assert_eq(@health.format_days(@health.week_start_days(date)), "2025-12-29")
    None => assert_true(false)
  }
}

///|
test "leap years follow the full Gregorian rule" {
  assert_eq(@health.is_leap_year(2024), true)
  assert_eq(@health.is_leap_year(2026), false)
  assert_eq(@health.is_leap_year(1900), false)
  assert_eq(@health.is_leap_year(2000), true)
  assert_eq(@health.days_in_month(2024, 2), 29)
  assert_eq(@health.days_in_month(2026, 2), 28)
  assert_eq(@health.days_in_month(2026, 4), 30)
  assert_eq(@health.days_in_month(2026, 13), 0)
}

// ---------------------------------------------------------------- header

///|
test "headers in any column order are recognised" {
  let result = @health.ingest("sleep,date,steps\n7.5,2026-11-26,2524\n")
  assert_eq(result.had_header, true)
  assert_eq(result.records.length(), 1)
  assert_eq(result.records[0].steps, 2524)
  close(result.records[0].sleep_hours, 7.5)
  assert_eq(result.records[0].date, "2026-11-26")
}

///|
test "chinese headers are recognised" {
  let result = @health.ingest("日期,步数,睡眠时长\n2026-11-26,2524,7.5\n")
  assert_eq(result.had_header, true)
  assert_eq(result.records.length(), 1)
  assert_eq(result.records[0].steps, 2524)
}

///|
test "no header falls back to the default column order" {
  let result = @health.ingest("2026-11-26,2524,7.5\n")
  assert_eq(result.had_header, false)
  assert_eq(result.records.length(), 1)
}

// ---------------------------------------------------------------- ingest

///|
test "the bundled example parses into seven records" {
  assert_eq(sample().length(), 7)
  assert_eq(sample()[0].steps, 2524)
  assert_eq(sample()[6].steps, 13441)
}

///|
test "bad rows are dropped with a reason, good rows survive" {
  let result = @health.ingest(
    "date,steps,sleep_hours\n2026-11-26,2524,7.5\n\n# a comment\n2026-11-26,not-a-number,7.5\n2026-13-01,100,7.0\n2026-11-27,-5,7.0\n2026-11-28,100,30.0\n2026-11-29,100\n2026-11-30,5000,7.0\n",
  )
  assert_eq(result.records.length(), 2)
  assert_eq(result.records[0].steps, 2524)
  assert_eq(result.records[1].steps, 5000)
  assert_eq(result.rejected.length(), 5)
  assert_eq(result.rejected[0].row, 5)
}

///|
test "rejection reasons are grouped for the report" {
  let result = @health.ingest(
    "date,steps,sleep_hours\n2026-11-26,abc,7.5\n2026-11-27,def,7.5\n2026-11-28,100,xyz\n2026-11-29,100,30.0\n",
  )
  assert_eq(result.rejected.length(), 4)
  let summary = @health.rejection_summary(result.rejected)
  assert_true(summary.length() >= 3)
  assert_true(summary[0].contains("2 rows"))
}

///|
test "blank lines and comments are not counted as errors" {
  let result = @health.ingest(
    "date,steps,sleep_hours\n\n# note\n2026-11-26,2524,7.5\n\n",
  )
  assert_eq(result.records.length(), 1)
  assert_eq(result.rejected.length(), 0)
}

///|
test "semicolon exports are read without configuration" {
  let result = @health.ingest("date;steps;sleep_hours\n2026-11-26;2524;7.5\n")
  assert_eq(result.delimiter, ';')
  assert_eq(result.records.length(), 1)
}

///|
test "a comment preamble containing commas does not break a semicolon file" {
  let text = "# exported from a phone, edited by hand, twice\n" +
    "日期;步数;睡眠时长\n" +
    "2026-11-26;2524;7.5\n" +
    "# another note, with commas\n" +
    "2026-11-27;4281;6.8\n"
  let result = @health.ingest(text)
  assert_eq(result.delimiter, ';')
  assert_eq(result.had_header, true)
  assert_eq(result.records.length(), 2)
  assert_eq(result.rejected.length(), 0)
  assert_eq(result.records[1].steps, 4281)
}

///|
test "quoted fields and CRLF endings survive ingest" {
  let result = @health.ingest(
    "\"date\",\"steps\",\"sleep_hours\"\r\n\"2026-11-26\",\"2524\",\"7.5\"\r\n",
  )
  assert_eq(result.records.length(), 1)
  assert_eq(result.records[0].date, "2026-11-26")
  assert_eq(result.records[0].steps, 2524)
}

///|
test "empty input is not an error" {
  let result = @health.ingest("")
  assert_eq(result.records.length(), 0)
  assert_eq(result.rejected.length(), 0)
}

///|
test "series extraction keeps file order" {
  let records = sample()
  let steps = @health.steps_series(records)
  let sleep = @health.sleep_series(records)
  let days = @health.day_series(records)
  assert_eq(steps.length(), 7)
  assert_eq(sleep.length(), 7)
  assert_eq(days.length(), 7)
  close(steps[0], 2524.0)
  close(sleep[0], 7.5)
  close(days[0], 20783.0)
  assert_true(days[1] > days[0])
}
