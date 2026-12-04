///|
/// The analysis result that every renderer consumes.
///
/// Building this once and rendering it three ways guarantees the text,
/// JSON and Markdown reports can never disagree about a number.

///|
#derive(Debug)
pub struct Report {
  records : Array[@health.DailyRecord]
  rejected : Array[@health.RejectedRow]
  summary : @health.Summary
  trend : @health.Trend
  correlation : @health.Correlation
  weeks : Array[@health.WeekSummary]
  quality : @health.Quality
  source : String
  goal : Int
}

///|
/// Run every analysis over the ingested records.
pub fn build(
  records : Array[@health.DailyRecord],
  rejected : Array[@health.RejectedRow],
  source : String,
  goal : Int,
) -> Report {
  {
    records,
    rejected,
    summary: @health.summarize(records, goal),
    trend: @health.analyse_trend(records),
    correlation: @health.steps_vs_sleep(records),
    weeks: @health.by_week(records, goal),
    quality: @health.inspect(records),
    source,
    goal,
  }
}

///|
fn field(label : String, value : String) -> String {
  "  " + pad_right(label, 16) + pad_left(value, 10)
}

///|
fn section(title : String) -> String {
  "\n" + title + "\n"
}

///|
fn goal_sentence(report : Report) -> String {
  let s = report.summary
  let rate = fixed(s.goal_rate, 1) + "%"
  "\{s.days_meeting_goal} of \{s.total_days} " +
  plural(s.total_days, "day", "days") +
  " (\{rate})"
}

///|
fn streak_sentence(report : Report) -> String {
  let s = report.summary
  if s.longest_streak == 0 {
    "none"
  } else {
    "longest \{s.longest_streak}, current \{s.current_streak}"
  }
}

///|
fn trend_lines(report : Report) -> Array[String] {
  let t = report.trend
  let lines : Array[String] = []
  let spark = sparkline(@health.steps_series(report.records))
  let slope = if t.slope_per_day >= 0.0 { "+" } else { "" }
  let headline = "\{spark}  \{t.direction}, \{slope}\{fixed(t.slope_per_day, 0)} steps/day"
  lines.push("  " + headline)
  lines.push("  fit r² = \{fixed(t.r_squared, 2)} · \{t.confidence}")
  if report.records.length() >= 14 {
    lines.push(
      "  first week " +
      thousands_double(t.first_week_average) +
      " · last week " +
      thousands_double(t.last_week_average),
    )
  }
  lines
}

///|
fn correlation_lines(report : Report) -> Array[String] {
  let c = report.correlation
  let lines : Array[String] = []
  let sign = if c.coefficient >= 0.0 { "+" } else { "" }
  let descriptor = if c.direction == "none" {
    c.strength
  } else {
    "\{c.strength}, \{c.direction}"
  }
  lines.push("  r = \{sign}\{fixed(c.coefficient, 2)} · \{descriptor}")
  lines.push("  " + c.note)
  lines
}

///|
fn weekly_lines(report : Report) -> Array[String] {
  let lines : Array[String] = []
  if report.weeks.length() == 0 {
    return lines
  }
  lines.push(
    "  " +
    pad_right("Week", 12) +
    pad_left("Days", 5) +
    pad_left("Total", 10) +
    pad_left("Avg steps", 11) +
    pad_left("Avg sleep", 11) +
    pad_left("Goal", 6),
  )
  for week in report.weeks {
    lines.push(
      "  " +
      pad_right(week.week_start, 12) +
      pad_left(week.days_recorded.to_string(), 5) +
      pad_left(thousands(week.total_steps), 10) +
      pad_left(thousands_double(week.average_steps), 11) +
      pad_left(fixed(week.average_sleep_hours, 2) + "h", 11) +
      pad_left(week.days_meeting_goal.to_string(), 6),
    )
  }
  match @health.week_over_week(report.weeks) {
    Some(change) =>
      lines.push("  week over week  " + signed_percent(change, 1))
    None => ()
  }
  lines
}

///|
fn quality_lines(report : Report) -> Array[String] {
  let q = report.quality
  let lines : Array[String] = []
  if q.days_recorded == 0 {
    lines.push("  no usable records")
  } else {
    if q.missing_days == 0 && q.span_days == q.days_recorded {
      lines.push(
        "  \{q.first_date} to \{q.last_date} · \{q.days_recorded} consecutive " +
        plural(q.days_recorded, "day", "days") +
        ", no gaps",
      )
    } else {
      lines.push(
        "  \{q.first_date} to \{q.last_date} · \{q.days_recorded} " +
        plural(q.days_recorded, "day", "days") +
        " over a \{q.span_days}-day span",
      )
    }
    if q.missing_days > 0 {
      let shown = q.missing_dates.join(", ")
      let more = if q.missing_days > q.missing_dates.length() {
        " (and \{q.missing_days - q.missing_dates.length()} more)"
      } else {
        ""
      }
      lines.push("  \{q.missing_days} missing: \{shown}\{more}")
    }
    if q.duplicate_dates.length() > 0 {
      lines.push("  duplicates: " + q.duplicate_dates.join(", "))
    }
    if q.out_of_order {
      lines.push("  records are not in ascending date order")
    }
    for note in q.suspicious {
      lines.push("  suspicious: " + note)
    }
  }
  // Rejection reasons are reported even when nothing survived, because
  // that is the case where the user most needs to know what went wrong.
  if report.rejected.length() > 0 {
    lines.push(
      "  \{report.rejected.length()} " +
      plural(report.rejected.length(), "row", "rows") +
      " skipped:",
    )
    for line in @health.rejection_summary(report.rejected) {
      lines.push("    " + line)
    }
  }
  lines
}

///|
/// The full plain-text report.
pub fn to_text(report : Report, show_chart~ : Bool) -> String {
  let s = report.summary
  let out : Array[String] = []
  out.push("Steps & Sleep Summary")
  out.push("=====================")
  out.push("")
  if s.total_days == 0 {
    out.push("No usable records found in \{report.source}.")
    for line in quality_lines(report) {
      out.push(line)
    }
    return out.join("\n") + "\n"
  }
  out.push("Source   " + report.source)
  out.push(
    "Period   \{report.quality.first_date} to \{report.quality.last_date}" +
    " · \{s.total_days} " +
    plural(s.total_days, "day", "days"),
  )
  out.push("Goal     " + thousands(report.goal) + " steps per day")
  out.push(section("STEPS"))
  out.push(field("Total", thousands(s.total_steps)))
  out.push(field("Average", thousands_double(s.average_steps)))
  out.push(field("Median", thousands_double(s.median_steps)))
  out.push(field("Std deviation", thousands_double(s.stdev_steps)))
  out.push(
    "  " +
    pad_right("Best day", 16) +
    pad_left("\{s.best_date}  \{thousands(s.best_steps)}", 24),
  )
  out.push(
    "  " +
    pad_right("Quietest day", 16) +
    pad_left("\{s.quietest_date}  \{thousands(s.quietest_steps)}", 24),
  )
  out.push(field("Goal met", goal_sentence(report)))
  out.push(field("Streaks", streak_sentence(report)))
  out.push(section("SLEEP"))
  out.push(field("Total", fixed(s.total_sleep_hours, 1) + " h"))
  out.push(field("Average", fixed(s.average_sleep_hours, 2) + " h"))
  out.push(field("Median", fixed(s.median_sleep_hours, 2) + " h"))
  out.push(field("Variability", fixed(s.sleep_variability, 2) + " h"))
  out.push(section("TREND"))
  for line in trend_lines(report) {
    out.push(line)
  }
  out.push(section("STEPS vs SLEEP"))
  for line in correlation_lines(report) {
    out.push(line)
  }
  if report.weeks.length() > 1 {
    out.push(section("WEEKLY"))
    for line in weekly_lines(report) {
      out.push(line)
    }
  }
  if show_chart {
    out.push(section("DAILY STEPS"))
    out.push(daily_chart(report.records, 30, report.goal))
  }
  out.push(section("DATA QUALITY"))
  for line in quality_lines(report) {
    out.push(line)
  }
  out.join("\n") + "\n"
}
