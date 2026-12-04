///|
/// Markdown output, ready to paste into an issue, a note or a pull
/// request. Tables are used where a reader scans values; prose is used
/// where a reader needs the reasoning.

///|
fn md_table(header : Array[String], rows : Array[Array[String]]) -> String {
  let lines : Array[String] = []
  lines.push("| " + header.join(" | ") + " |")
  let separators : Array[String] = []
  for _ in header {
    separators.push("---")
  }
  lines.push("| " + separators.join(" | ") + " |")
  for row in rows {
    lines.push("| " + row.join(" | ") + " |")
  }
  lines.join("\n")
}

///|
/// The whole report as a Markdown document.
pub fn to_markdown(report : Report) -> String {
  let s = report.summary
  let t = report.trend
  let c = report.correlation
  let q = report.quality
  let out : Array[String] = []
  out.push("# Steps & Sleep Summary")
  out.push("")
  if s.total_days == 0 {
    out.push("No usable records found in `\{report.source}`.")
    out.push("")
    for line in quality_lines(report) {
      out.push(line.trim().to_owned())
    }
    return out.join("\n") + "\n"
  }
  out.push(
    "**Source** `\{report.source}` · **Period** \{q.first_date} to \{q.last_date}" +
    " · **Goal** " +
    thousands(report.goal) +
    " steps/day",
  )
  out.push("")
  out.push("## Steps")
  out.push("")
  out.push(
    md_table(
      ["Metric", "Value"],
      [
        ["Total", thousands(s.total_steps)],
        ["Average", thousands_double(s.average_steps)],
        ["Median", thousands_double(s.median_steps)],
        ["Std deviation", thousands_double(s.stdev_steps)],
        ["Best day", "\{s.best_date} (\{thousands(s.best_steps)})"],
        ["Quietest day", "\{s.quietest_date} (\{thousands(s.quietest_steps)})"],
        ["Goal met", goal_sentence(report)],
        ["Streaks", streak_sentence(report)],
      ],
    ),
  )
  out.push("")
  out.push("## Sleep")
  out.push("")
  out.push(
    md_table(
      ["Metric", "Value"],
      [
        ["Total", fixed(s.total_sleep_hours, 1) + " h"],
        ["Average", fixed(s.average_sleep_hours, 2) + " h"],
        ["Median", fixed(s.median_sleep_hours, 2) + " h"],
        ["Variability", fixed(s.sleep_variability, 2) + " h"],
      ],
    ),
  )
  out.push("")
  out.push("## Trend")
  out.push("")
  let spark = sparkline(@health.steps_series(report.records))
  let slope = if t.slope_per_day >= 0.0 { "+" } else { "" }
  out.push(
    "`\{spark}` **\{t.direction}**, \{slope}\{fixed(t.slope_per_day, 0)} steps/day",
  )
  out.push("")
  out.push("Fit r² = \{fixed(t.r_squared, 2)} · \{t.confidence}.")
  if report.records.length() >= 14 {
    out.push("")
    out.push(
      "First week " +
      thousands_double(t.first_week_average) +
      " · last week " +
      thousands_double(t.last_week_average) +
      ".",
    )
  }
  out.push("")
  out.push("## Steps vs sleep")
  out.push("")
  let sign = if c.coefficient >= 0.0 { "+" } else { "" }
  let descriptor = if c.direction == "none" {
    c.strength
  } else {
    "\{c.strength}, \{c.direction}"
  }
  out.push(
    "r = \{sign}\{fixed(c.coefficient, 2)} (\{descriptor}). " + c.note,
  )
  out.push("")
  if report.weeks.length() > 1 {
    out.push("## Weekly")
    out.push("")
    let rows : Array[Array[String]] = []
    for week in report.weeks {
      rows.push([
        "\{week.week_start} to \{week.week_end}",
        week.days_recorded.to_string(),
        thousands(week.total_steps),
        thousands_double(week.average_steps),
        fixed(week.average_sleep_hours, 2) + " h",
        week.days_meeting_goal.to_string(),
      ])
    }
    out.push(
      md_table(
        ["Week", "Days", "Total steps", "Avg steps", "Avg sleep", "Goal met"],
        rows,
      ),
    )
    match @health.week_over_week(report.weeks) {
      Some(change) => {
        out.push("")
        out.push("Week over week: " + signed_percent(change, 1))
      }
      None => ()
    }
    out.push("")
  }
  out.push("## Data quality")
  out.push("")
  for line in quality_lines(report) {
    out.push(line.trim().to_owned())
  }
  out.join("\n") + "\n"
}
