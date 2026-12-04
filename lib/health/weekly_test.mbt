///|
/// Tests for weekly aggregation and data-quality inspection.

// ---------------------------------------------------------------- weekly

///|
test "the example spans two Monday-first weeks" {
  let weeks = @health.by_week(sample(), 10000)
  assert_eq(weeks.length(), 2)
  assert_eq(weeks[0].week_start, "2026-11-23")
  assert_eq(weeks[0].week_end, "2026-11-29")
  assert_eq(weeks[0].days_recorded, 4)
  assert_eq(weeks[1].week_start, "2026-11-30")
  assert_eq(weeks[1].days_recorded, 3)
  assert_eq(weeks[0].total_steps + weeks[1].total_steps, 63862)
}

///|
test "week totals reconcile with the overall summary" {
  let weeks = @health.by_week(sample(), 10000)
  let overall = @health.summarize(sample(), 10000)
  let mut days = 0
  let mut steps = 0
  for week in weeks {
    days += week.days_recorded
    steps += week.total_steps
  }
  assert_eq(days, overall.total_days)
  assert_eq(steps, overall.total_steps)
}

///|
test "a week boundary on Monday splits correctly" {
  // 2026-11-29 is a Sunday, 2026-11-30 a Monday.
  let records = @health.ingest(
    "2026-11-29,10000,7\n2026-11-30,12000,7\n",
  ).records
  let weeks = @health.by_week(records, 10000)
  assert_eq(weeks.length(), 2)
  assert_eq(weeks[0].week_start, "2026-11-23")
  assert_eq(weeks[1].week_start, "2026-11-30")
}

///|
test "weeks spanning a year boundary are labelled by their Monday" {
  let records = @health.ingest("2026-01-01,8000,7\n").records
  let weeks = @health.by_week(records, 10000)
  assert_eq(weeks.length(), 1)
  assert_eq(weeks[0].week_start, "2025-12-29")
  assert_eq(weeks[0].week_end, "2026-01-04")
}

///|
test "per-week goal counts respect the goal" {
  let weeks = @health.by_week(sample(), 8000)
  assert_eq(weeks[0].days_meeting_goal, 2)
  assert_eq(weeks[1].days_meeting_goal, 2)
}

///|
test "week over week change is computed on averages" {
  let weeks = @health.by_week(sample(), 10000)
  match @health.week_over_week(weeks) {
    Some(change) => assert_true(change > 0.0)
    None => assert_true(false)
  }
}

///|
test "week over week is undefined without two weeks" {
  assert_eq(@health.week_over_week([]), None)
  let one = @health.by_week(
    @health.ingest("2026-11-26,100,7\n").records,
    10000,
  )
  assert_eq(@health.week_over_week(one), None)
}

///|
test "empty input yields no weeks" {
  assert_eq(@health.by_week([], 10000).length(), 0)
}

// ---------------------------------------------------------------- quality

///|
test "gaps in the calendar are listed" {
  let records = @health.ingest(
    "2026-11-26,100,7\n2026-11-29,100,7\n2026-11-30,100,7\n",
  ).records
  let q = @health.inspect(records)
  assert_eq(q.span_days, 5)
  assert_eq(q.missing_days, 2)
  assert_eq(q.missing_dates, ["2026-11-27", "2026-11-28"])
  assert_eq(q.first_date, "2026-11-26")
  assert_eq(q.last_date, "2026-11-30")
}

///|
test "a complete run has no gaps" {
  let q = @health.inspect(sample())
  assert_eq(q.missing_days, 0)
  assert_eq(q.missing_dates.length(), 0)
  assert_eq(q.span_days, 7)
  assert_eq(q.days_recorded, 7)
}

///|
test "duplicates and disorder are detected" {
  let records = @health.ingest(
    "2026-11-27,100,7\n2026-11-26,100,7\n2026-11-27,200,7\n",
  ).records
  let q = @health.inspect(records)
  assert_eq(q.out_of_order, true)
  assert_eq(q.duplicate_dates.length(), 1)
  assert_true(q.duplicate_dates[0].contains("2026-11-27"))
  assert_true(q.duplicate_dates[0].contains("2 rows"))
}

///|
test "a duplicate day is not double-counted as a gap" {
  let records = @health.ingest(
    "2026-11-26,100,7\n2026-11-26,200,7\n2026-11-27,100,7\n",
  ).records
  let q = @health.inspect(records)
  assert_eq(q.missing_days, 0)
  assert_eq(q.days_recorded, 3)
}

///|
test "implausible values are flagged, not silently kept" {
  let records = @health.ingest("2026-11-26,120000,7\n2026-11-27,5000,1.5\n").records
  let q = @health.inspect(records)
  assert_eq(q.suspicious.length(), 2)
  assert_true(q.suspicious[0].contains("120000"))
  assert_true(q.suspicious[1].contains("1.5h"))
}

///|
test "a clean example has no quality complaints" {
  let q = @health.inspect(sample())
  assert_eq(q.missing_days, 0)
  assert_eq(q.duplicate_dates.length(), 0)
  assert_eq(q.out_of_order, false)
  assert_eq(q.suspicious.length(), 0)
}

///|
test "the missing-date list is capped but the count is not" {
  // Three recorded days, then a long gap: only a handful of dates are
  // listed, but the total is reported in full.
  let text = "date,steps,sleep_hours\n2026-01-01,1000,7\n2026-01-02,1000,7\n2026-01-03,1000,7\n2026-02-01,1000,7\n"
  let records = @health.ingest(text).records
  let q = @health.inspect(records)
  assert_eq(q.missing_days, 28)
  assert_eq(q.missing_dates.length(), 8)
}

///|
test "empty input produces an empty quality report" {
  let q = @health.inspect([])
  assert_eq(q.span_days, 0)
  assert_eq(q.first_date, "")
  assert_eq(q.missing_days, 0)
}
