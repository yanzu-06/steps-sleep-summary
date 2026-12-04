///|
/// Tests for whole-period summary statistics.

///|
test "summary of the bundled example" {
  let s = @health.summarize(sample(), 10000)
  assert_eq(s.total_days, 7)
  assert_eq(s.total_steps, 63862)
  close(s.average_steps, 9123.142857142857)
  assert_eq(s.best_date, "2026-11-29")
  assert_eq(s.best_steps, 18145)
  assert_eq(s.quietest_steps, 2524)
  assert_eq(s.quietest_date, "2026-11-26")
  assert_eq(s.days_meeting_goal, 3)
  close(s.total_sleep_hours, 50.2)
  close(s.goal_rate, 300.0 / 7.0)
}

///|
test "median and standard deviation add spread information" {
  // sorted steps: 2524 4281 5804 8698 10969 13441 18145
  let s = @health.summarize(sample(), 10000)
  close(s.median_steps, 8698.0)
  assert_true(s.stdev_steps > 0.0)
  close(s.median_sleep_hours, 7.2)
  assert_true(s.sleep_variability > 0.0)
}

///|
test "the average and the median differ when the data is skewed" {
  // One huge day pulls the mean far above the typical day.
  let records = @health.ingest(
    "2026-11-01,8000,7\n2026-11-02,8000,7\n2026-11-03,8000,7\n2026-11-04,8000,7\n2026-11-05,60000,7\n",
  ).records
  let s = @health.summarize(records, 10000)
  assert_true(s.average_steps > s.median_steps + 5000.0)
}

///|
test "a custom goal changes the meeting count and the rate" {
  let s = @health.summarize(sample(), 8000)
  assert_eq(s.days_meeting_goal, 4)
  close(s.goal_rate, 400.0 / 7.0)
  assert_eq(s.step_goal, 8000)
}

///|
test "a zero-step day still has a best date" {
  let records = @health.ingest("2026-11-26,0,7.0\n2026-11-27,0,7.0\n").records
  let s = @health.summarize(records, 10000)
  assert_eq(s.best_date, "2026-11-26")
  assert_eq(s.best_steps, 0)
  assert_eq(s.days_meeting_goal, 0)
}

///|
test "streaks require consecutive calendar days" {
  let records = @health.ingest(
    "2026-11-26,12000,7\n2026-11-27,12000,7\n2026-11-29,12000,7\n2026-11-30,12000,7\n2026-12-01,12000,7\n",
  ).records
  let s = @health.summarize(records, 10000)
  assert_eq(s.longest_streak, 3)
  assert_eq(s.current_streak, 3)
}

///|
test "a failing day breaks the current streak" {
  let records = @health.ingest(
    "2026-11-26,12000,7\n2026-11-27,12000,7\n2026-11-28,100,7\n",
  ).records
  let s = @health.summarize(records, 10000)
  assert_eq(s.longest_streak, 2)
  assert_eq(s.current_streak, 0)
}

///|
test "the longest streak survives a later break" {
  let records = @health.ingest(
    "2026-11-01,12000,7\n2026-11-02,12000,7\n2026-11-03,12000,7\n2026-11-04,100,7\n2026-11-05,12000,7\n",
  ).records
  let s = @health.summarize(records, 10000)
  assert_eq(s.longest_streak, 3)
  assert_eq(s.current_streak, 1)
}

///|
test "empty summary is all zeros with no placeholder dates" {
  let s = @health.summarize([], 10000)
  assert_eq(s.total_days, 0)
  assert_eq(s.best_date, "")
  assert_eq(s.quietest_date, "")
  close(s.average_steps, 0.0)
  close(s.goal_rate, 0.0)
}

///|
test "a single day summarises without dividing by zero" {
  let records = @health.ingest("2026-11-26,12000,7.5\n").records
  let s = @health.summarize(records, 10000)
  assert_eq(s.total_days, 1)
  close(s.average_steps, 12000.0)
  close(s.stdev_steps, 0.0)
  assert_eq(s.longest_streak, 1)
  close(s.goal_rate, 100.0)
}
