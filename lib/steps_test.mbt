///|
/// Black-box tests for the steps & sleep summary library.
/// Only the public API of `lib/steps.mbt` is used here.

///|
test "parse_record parses a normal row" {
  let record = parse_record("2026-11-26,2524,7.5")
  match record {
    Some(r) => {
      assert_eq(r.date, "2026-11-26")
      assert_eq(r.steps, 2524)
      assert_eq(r.sleep_hours, 7.5)
    }
    None => assert_true(false)
  }
}

///|
test "parse_record skips header, blank lines and comments" {
  assert_eq(parse_record("date,steps,sleep_hours"), None)
  assert_eq(parse_record(""), None)
  assert_eq(parse_record("   "), None)
  assert_eq(parse_record("# exported from Health Connect"), None)
}

///|
test "parse_record rejects malformed rows" {
  assert_eq(parse_record("2026-11-26,not-a-number,7.5"), None)
  assert_eq(parse_record("2026-11-26,2524,not-a-number"), None)
  assert_eq(parse_record("2026-11-26,2524"), None)
  assert_eq(parse_record("2026-11-26,-5,7.5"), None)
}

///|
test "parse_csv skips header and blank lines, keeps order" {
  let text = "date,steps,sleep_hours\n2026-11-26,2524,7.5\n\n2026-11-27,4281,6.8\nbad,row\n"
  let records = parse_csv(text)
  assert_eq(records.length(), 2)
  assert_eq(records[0].date, "2026-11-26")
  assert_eq(records[1].steps, 4281)
}

///|
test "summarize totals, best day and goal days" {
  let records = parse_csv(
    "date,steps,sleep_hours\n" +
    "2026-11-26,2524,7.5\n" +
    "2026-11-27,4281,6.0\n" +
    "2026-11-28,8698,8.0\n",
  )
  let summary = summarize(records, 8000)
  assert_eq(summary.total_days, 3)
  assert_eq(summary.total_steps, 15503)
  assert_eq(summary.best_steps, 8698)
  assert_eq(summary.best_date, "2026-11-28")
  assert_eq(summary.total_sleep_hours, 21.5)
  assert_eq(summary.days_meeting_goal, 1)
  assert_true(summary.average_steps > 5167.0)
  assert_true(summary.average_steps < 5168.0)
}

///|
test "summarize on no records is all zeros" {
  let summary = summarize([], 10000)
  assert_eq(summary.total_days, 0)
  assert_eq(summary.total_steps, 0)
  assert_eq(summary.average_steps, 0.0)
  assert_eq(summary.best_steps, 0)
  assert_eq(summary.days_meeting_goal, 0)
}

///|
test "average_steps_in_range clamps its bounds" {
  let records = parse_csv(
    "date,steps,sleep_hours\n" +
    "2026-11-26,1000,7.0\n" +
    "2026-11-27,2000,7.0\n" +
    "2026-11-28,3000,7.0\n",
  )
  assert_eq(average_steps_in_range(records, 0, 3), 2000.0)
  assert_eq(average_steps_in_range(records, 1, 3), 2500.0)
  assert_eq(average_steps_in_range(records, 0, 99), 2000.0)
  assert_eq(average_steps_in_range(records, 2, 2), 0.0)
}

///|
test "trend_label rising, steady and falling" {
  assert_eq(trend_label(5000.0, 10000.0), "rising")
  assert_eq(trend_label(5000.0, 5050.0), "steady")
  assert_eq(trend_label(10000.0, 5000.0), "falling")
}
