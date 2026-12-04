///|
/// Tests for the text, JSON and Markdown renderers.

///|
fn demo_report() -> @report.Report {
  let parsed = @health.ingest(
    "date,steps,sleep_hours\n2026-11-26,2524,7.5\n2026-11-27,4281,6.8\n2026-11-28,8698,7.2\n2026-11-29,18145,6.5\n2026-11-30,10969,7.8\n2026-12-01,5804,7.0\n2026-12-02,13441,7.4\n",
  )
  @report.build(parsed.records, parsed.rejected, "example/daily.csv", 10000)
}

// ----------------------------------------------------------------- text

///|
test "text report contains every section" {
  let text = @report.to_text(demo_report(), show_chart=true)
  assert_true(text.contains("STEPS"))
  assert_true(text.contains("SLEEP"))
  assert_true(text.contains("TREND"))
  assert_true(text.contains("STEPS vs SLEEP"))
  assert_true(text.contains("WEEKLY"))
  assert_true(text.contains("DAILY STEPS"))
  assert_true(text.contains("DATA QUALITY"))
}

///|
test "text report shows the real figures" {
  let text = @report.to_text(demo_report(), show_chart=false)
  assert_true(text.contains("63,862"))
  assert_true(text.contains("9,123"))
  assert_true(text.contains("8,698"))
  assert_true(text.contains("2026-11-29"))
  assert_true(text.contains("18,145"))
  assert_true(text.contains("42.9%"))
  assert_true(text.contains("50.2 h"))
}

///|
test "text report omits the chart unless asked" {
  let without = @report.to_text(demo_report(), show_chart=false)
  let charted = @report.to_text(demo_report(), show_chart=true)
  assert_true(!without.contains("DAILY STEPS"))
  assert_true(charted.contains("DAILY STEPS"))
}

///|
test "a seven-day report does not contrast first and last week" {
  let text = @report.to_text(demo_report(), show_chart=false)
  assert_true(!text.contains("first week"))
}

///|
test "text report handles no usable records" {
  let parsed = @health.ingest("")
  let report = @report.build(parsed.records, parsed.rejected, "empty.csv", 10000)
  let text = @report.to_text(report, show_chart=true)
  assert_true(text.contains("No usable records"))
}

///|
test "text report surfaces rejected rows" {
  let parsed = @health.ingest("date,steps,sleep_hours\n2026-11-26,abc,7\n")
  let report = @report.build(parsed.records, parsed.rejected, "bad.csv", 10000)
  let text = @report.to_text(report, show_chart=false)
  assert_true(text.contains("1 row skipped"))
  assert_true(text.contains("not a whole number"))
}

// ----------------------------------------------------------------- json

///|
test "json report carries the same figures as the text report" {
  let json = @report.to_json(demo_report())
  assert_true(json.contains("\"total\": 63862"))
  assert_true(json.contains("\"best\""))
  assert_true(json.contains("\"median\": 8698.00"))
  assert_true(json.contains("\"goal_rate\": 42.86"))
  assert_true(json.contains("\"total_hours\": 50.20"))
  assert_true(json.contains("\"direction\": \"rising\""))
  assert_true(json.contains("\"source\": \"example/daily.csv\""))
}

///|
test "json report is balanced" {
  let json = @report.to_json(demo_report())
  let mut depth = 0
  let mut in_string = false
  let mut escaped = false
  for c in json {
    if escaped {
      escaped = false
    } else if c == '\\' && in_string {
      escaped = true
    } else if c == '"' {
      in_string = !in_string
    } else if !in_string {
      if c == '{' {
        depth += 1
      } else if c == '}' {
        depth -= 1
      }
    }
  }
  assert_eq(depth, 0)
}

///|
test "json escapes hostile input" {
  let parsed = @health.ingest("date,steps,sleep_hours\n2026-11-26,\"a\"b\",7\n")
  let report = @report.build(parsed.records, parsed.rejected, "x\"y.csv", 10000)
  let json = @report.to_json(report)
  // The quote in the path must not terminate the string early.
  assert_true(json.contains("x\\\"y.csv"))
}

///|
test "records json lists every day" {
  let parsed = @health.ingest(
    "2026-11-26,2524,7.5\n2026-11-27,4281,6.8\n",
  ).records
  let json = @report.records_to_json(parsed)
  assert_true(json.contains("\"date\": \"2026-11-26\""))
  assert_true(json.contains("\"steps\": 4281"))
  assert_true(json.contains("\"sleep_hours\": 7.50"))
}

///|
test "records json of nothing is an empty array" {
  assert_eq(@report.records_to_json([]), "[]\n")
}

// ------------------------------------------------------------- markdown

///|
test "markdown report has headings and tables" {
  let md = @report.to_markdown(demo_report())
  assert_true(md.has_prefix("# Steps & Sleep Summary"))
  assert_true(md.contains("## Steps"))
  assert_true(md.contains("## Sleep"))
  assert_true(md.contains("## Trend"))
  assert_true(md.contains("## Steps vs sleep"))
  assert_true(md.contains("## Weekly"))
  assert_true(md.contains("## Data quality"))
  assert_true(md.contains("| Metric | Value |"))
  assert_true(md.contains("| --- | --- |"))
}

///|
test "markdown report shows the real figures" {
  let md = @report.to_markdown(demo_report())
  assert_true(md.contains("63,862"))
  assert_true(md.contains("2026-11-29 (18,145)"))
  assert_true(md.contains("50.2 h"))
}

///|
test "markdown interpolates every field it renders" {
  // A missing backslash on an interpolation leaves the literal
  // `{t.direction}` in the output, which looks fine in a heading-only
  // assertion and terrible in a real report.
  let md = @report.to_markdown(demo_report())
  assert_true(md.contains("**rising**"))
  assert_true(md.contains("(weak, negative)"))
  assert_true(!md.contains("{t."))
  assert_true(!md.contains("{c."))
  assert_true(!md.contains("{s."))
}

///|
test "no renderer leaves an uninterpolated placeholder" {
  let report = demo_report()
  for output in [
    @report.to_text(report, show_chart=true),
    @report.to_markdown(report),
    @report.to_json(report),
  ] {
    assert_true(!output.contains("{t."))
    assert_true(!output.contains("{c."))
    assert_true(!output.contains("{s."))
    assert_true(!output.contains("{q."))
    assert_true(!output.contains("{report."))
  }
}

///|
test "a complete run is described as consecutive, not as a span" {
  let text = @report.to_text(demo_report(), show_chart=false)
  assert_true(text.contains("consecutive"))
  assert_true(text.contains("no gaps"))
}

///|
test "a run with gaps is described as a span" {
  let parsed = @health.ingest("2026-11-26,100,7\n2026-11-29,100,7\n")
  let report = @report.build(parsed.records, parsed.rejected, "gappy.csv", 10000)
  let text = @report.to_text(report, show_chart=false)
  assert_true(text.contains("4-day span"))
  assert_true(text.contains("2 missing"))
}

///|
test "markdown handles no usable records" {
  let parsed = @health.ingest("")
  let report = @report.build(parsed.records, parsed.rejected, "empty.csv", 10000)
  assert_true(@report.to_markdown(report).contains("No usable records"))
}
