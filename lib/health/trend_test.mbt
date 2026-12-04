///|
/// Tests for regression trend analysis and steps-versus-sleep correlation.

// ---------------------------------------------------------------- trend

///|
test "a rising series is detected as rising" {
  let records = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,4000,7\n2026-11-03,6000,7\n2026-11-04,8000,7\n2026-11-05,10000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "rising")
  close(t.slope_per_day, 2000.0)
  close(t.r_squared, 1.0)
}

///|
test "a falling series is detected as falling" {
  let records = @health.ingest(
    "2026-11-01,10000,7\n2026-11-02,8000,7\n2026-11-03,6000,7\n2026-11-04,4000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "falling")
  close(t.slope_per_day, -2000.0)
}

///|
test "a level series is steady" {
  let records = @health.ingest(
    "2026-11-01,9000,7\n2026-11-02,9000,7\n2026-11-03,9000,7\n2026-11-04,9000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "steady")
  close(t.slope_per_day, 0.0)
}

///|
test "a rising slope is reported with its goodness of fit" {
  // Six level days then one bigger day: the fitted slope really is
  // positive, and r-squared says how much of that to believe.
  let records = @health.ingest(
    "2026-11-01,9000,7\n2026-11-02,9000,7\n2026-11-03,9000,7\n2026-11-04,9000,7\n2026-11-05,9000,7\n2026-11-06,9000,7\n2026-11-07,11000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "rising")
  assert_true(t.slope_per_day > 0.0)
  assert_true(t.r_squared < 0.5)
  assert_true(t.confidence.contains("moderate") || t.confidence.contains("weak"))
}

///|
test "a single outlier is caught by a low r-squared, not by a direction" {
  // One absurd day early in the window drags the fitted line down, but
  // the fit explains almost nothing, and the report says so. A plain
  // first-half-versus-second-half comparison would call this a clear
  // fall with no hint that it is meaningless.
  let records = @health.ingest(
    "2026-11-01,9000,7\n2026-11-02,9000,7\n2026-11-03,30000,7\n2026-11-04,9000,7\n2026-11-05,9000,7\n2026-11-06,9000,7\n2026-11-07,9000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_true(t.r_squared < 0.2)
  assert_true(t.confidence.contains("weak fit"))
}

///|
test "a perfect line is reported as fully explained" {
  let records = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,4000,7\n2026-11-03,6000,7\n2026-11-04,8000,7\n2026-11-05,10000,7\n2026-11-06,12000,7\n2026-11-07,14000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "rising")
  close(t.r_squared, 1.0)
  assert_true(t.confidence.contains("explains most"))
}

///|
test "the trend uses real calendar spacing, not row order" {
  // Same values, but the gap in the middle means the later values are
  // three calendar days further away, so the fitted slope is smaller.
  let dense = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,4000,7\n2026-11-03,6000,7\n2026-11-04,8000,7\n",
  ).records
  let sparse = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,4000,7\n2026-11-05,6000,7\n2026-11-06,8000,7\n",
  ).records
  assert_true(
    @health.analyse_trend(sparse).slope_per_day <
    @health.analyse_trend(dense).slope_per_day,
  )
}

///|
test "first and last week averages frame the period" {
  // Ten days: seven at 2000, then three at 8000.
  let records = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,2000,7\n2026-11-03,2000,7\n2026-11-04,2000,7\n2026-11-05,2000,7\n2026-11-06,2000,7\n2026-11-07,2000,7\n2026-11-08,8000,7\n2026-11-09,8000,7\n2026-11-10,8000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  close(t.first_week_average, 2000.0)
  // last seven days: 4 x 2000 + 3 x 8000 over 7
  close(t.last_week_average, 32000.0 / 7.0)
}

///|
test "a short series reports the same average for both ends" {
  // Fewer than seven days: the whole series is both the first and the
  // last window, so the report has nothing to contrast.
  let records = @health.ingest(
    "2026-11-01,2000,7\n2026-11-02,4000,7\n2026-11-03,6000,7\n",
  ).records
  let t = @health.analyse_trend(records)
  close(t.first_week_average, t.last_week_average)
}

///|
test "two days cannot support a trend" {
  let records = @health.ingest("2026-11-01,100,7\n2026-11-02,9000,7\n").records
  let t = @health.analyse_trend(records)
  assert_eq(t.direction, "steady")
  assert_true(t.confidence.contains("too little data"))
}

///|
test "moving average appears once a week of data exists" {
  let t = @health.analyse_trend(sample())
  assert_eq(t.moving_average.length(), 1)
  close(t.moving_average[0], 9123.142857142857)
  let short = @health.ingest("2026-11-01,100,7\n2026-11-02,200,7\n").records
  assert_eq(@health.analyse_trend(short).moving_average.length(), 0)
}

// ---------------------------------------------------------------- correlate

///|
test "perfectly related steps and sleep give a strong positive reading" {
  let records = @health.ingest(
    "2026-11-01,1000,5\n2026-11-02,2000,6\n2026-11-03,3000,7\n2026-11-04,4000,8\n2026-11-05,5000,9\n2026-11-06,6000,10\n2026-11-07,7000,11\n",
  ).records
  let c = @health.steps_vs_sleep(records)
  close(c.coefficient, 1.0)
  assert_eq(c.strength, "strong")
  assert_eq(c.direction, "positive")
  assert_eq(c.sample_days, 7)
}

///|
test "an inverse relation is negative" {
  let records = @health.ingest(
    "2026-11-01,1000,11\n2026-11-02,2000,10\n2026-11-03,3000,9\n2026-11-04,4000,8\n2026-11-05,5000,7\n2026-11-06,6000,6\n2026-11-07,7000,5\n",
  ).records
  let c = @health.steps_vs_sleep(records)
  close(c.coefficient, -1.0)
  assert_eq(c.direction, "negative")
  assert_eq(c.strength, "strong")
}

///|
test "constant sleep yields no relation rather than NaN" {
  let flat = @health.ingest(
    "2026-11-01,1000,7\n2026-11-02,2000,7\n2026-11-03,3000,7\n2026-11-04,4000,7\n2026-11-05,5000,7\n2026-11-06,6000,7\n2026-11-07,7000,7\n",
  ).records
  let c = @health.steps_vs_sleep(flat)
  close(c.coefficient, 0.0)
  assert_eq(c.direction, "none")
  assert_eq(c.strength, "negligible")
}

///|
test "the coefficient always stays within the valid range" {
  let c = @health.steps_vs_sleep(sample())
  assert_true(c.coefficient >= -1.0 && c.coefficient <= 1.0)
}

///|
test "the caveat scales with the sample size" {
  let few = @health.ingest("2026-11-01,1000,5\n2026-11-02,2000,6\n").records
  assert_true(@health.steps_vs_sleep(few).note.contains("too few"))
  assert_eq(@health.steps_vs_sleep(few).sample_days, 2)
  let week = @health.ingest(
    "2026-11-01,1000,5\n2026-11-02,2000,6\n2026-11-03,3000,7\n2026-11-04,4000,8\n2026-11-05,5000,9\n2026-11-06,6000,10\n2026-11-07,7000,11\n",
  ).records
  assert_true(@health.steps_vs_sleep(week).note.contains("hint"))
}

///|
test "the note always names the direction it found" {
  let c = @health.steps_vs_sleep(sample())
  assert_true(c.note.length() > 0)
  assert_true(
    c.note.contains("more steps") || c.note.contains("no clear linear"),
  )
}
