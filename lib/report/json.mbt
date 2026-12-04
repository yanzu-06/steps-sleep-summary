///|
/// JSON output for scripts and other programs.
///
/// Field names are snake_case and stable; numbers stay numbers rather
/// than being pre-formatted, so a consumer can do arithmetic on them.
/// Every string goes through `json_string`, so quotes and newlines in
/// a rejected row cannot break the document.

///|
fn json_num(value : Double, digits : Int) -> String {
  fixed(value, digits)
}

///|
fn json_string_array(values : Array[String]) -> String {
  let parts : Array[String] = []
  for v in values {
    parts.push(json_string(v))
  }
  "[" + parts.join(", ") + "]"
}

///|
fn json_double_array(values : Array[Double], digits : Int) -> String {
  let parts : Array[String] = []
  for v in values {
    parts.push(json_num(v, digits))
  }
  "[" + parts.join(", ") + "]"
}

///|
fn json_object(pairs : Array[(String, String)], indent : String) -> String {
  let lines : Array[String] = []
  for pair in pairs {
    lines.push(indent + "  " + json_string(pair.0) + ": " + pair.1)
  }
  "{\n" + lines.join(",\n") + "\n" + indent + "}"
}

///|
fn json_week(week : @health.WeekSummary) -> String {
  json_object(
    [
      ("week_start", json_string(week.week_start)),
      ("week_end", json_string(week.week_end)),
      ("days_recorded", week.days_recorded.to_string()),
      ("total_steps", week.total_steps.to_string()),
      ("average_steps", json_num(week.average_steps, 2)),
      ("average_sleep_hours", json_num(week.average_sleep_hours, 2)),
      ("days_meeting_goal", week.days_meeting_goal.to_string()),
    ],
    "    ",
  )
}

///|
fn json_rejected(row : @health.RejectedRow) -> String {
  json_object(
    [
      ("row", row.row.to_string()),
      ("raw", json_string(row.raw)),
      ("reason", json_string(row.reason)),
    ],
    "    ",
  )
}

///|
fn json_weeks(weeks : Array[@health.WeekSummary]) -> String {
  let parts : Array[String] = []
  for week in weeks {
    parts.push("    " + json_week(week))
  }
  if parts.length() == 0 {
    "[]"
  } else {
    "[\n" + parts.join(",\n") + "\n  ]"
  }
}

///|
fn json_rejections(rows : Array[@health.RejectedRow]) -> String {
  let parts : Array[String] = []
  for row in rows {
    parts.push("    " + json_rejected(row))
  }
  if parts.length() == 0 {
    "[]"
  } else {
    "[\n" + parts.join(",\n") + "\n  ]"
  }
}

///|
/// The whole report as a JSON document.
pub fn to_json(report : Report) -> String {
  let s = report.summary
  let t = report.trend
  let c = report.correlation
  let q = report.quality
  let steps = json_object(
    [
      ("total", s.total_steps.to_string()),
      ("average", json_num(s.average_steps, 2)),
      ("median", json_num(s.median_steps, 2)),
      ("stdev", json_num(s.stdev_steps, 2)),
      (
        "best",
        json_object(
          [
            ("date", json_string(s.best_date)),
            ("steps", s.best_steps.to_string()),
          ],
          "    ",
        ),
      ),
      (
        "quietest",
        json_object(
          [
            ("date", json_string(s.quietest_date)),
            ("steps", s.quietest_steps.to_string()),
          ],
          "    ",
        ),
      ),
      ("days_meeting_goal", s.days_meeting_goal.to_string()),
      ("goal_rate", json_num(s.goal_rate, 2)),
      ("longest_streak", s.longest_streak.to_string()),
      ("current_streak", s.current_streak.to_string()),
    ],
    "  ",
  )
  let sleep = json_object(
    [
      ("total_hours", json_num(s.total_sleep_hours, 2)),
      ("average_hours", json_num(s.average_sleep_hours, 2)),
      ("median_hours", json_num(s.median_sleep_hours, 2)),
      ("variability_hours", json_num(s.sleep_variability, 2)),
    ],
    "  ",
  )
  let trend = json_object(
    [
      ("direction", json_string(t.direction)),
      ("slope_per_day", json_num(t.slope_per_day, 2)),
      ("r_squared", json_num(t.r_squared, 4)),
      ("predicted_change", json_num(t.predicted_change, 2)),
      ("confidence", json_string(t.confidence)),
      ("first_week_average", json_num(t.first_week_average, 2)),
      ("last_week_average", json_num(t.last_week_average, 2)),
      ("moving_average_7d", json_double_array(t.moving_average, 2)),
    ],
    "  ",
  )
  let correlation = json_object(
    [
      ("coefficient", json_num(c.coefficient, 4)),
      ("strength", json_string(c.strength)),
      ("direction", json_string(c.direction)),
      ("sample_days", c.sample_days.to_string()),
      ("note", json_string(c.note)),
    ],
    "  ",
  )
  let quality = json_object(
    [
      ("first_date", json_string(q.first_date)),
      ("last_date", json_string(q.last_date)),
      ("span_days", q.span_days.to_string()),
      ("days_recorded", q.days_recorded.to_string()),
      ("missing_days", q.missing_days.to_string()),
      ("missing_dates", json_string_array(q.missing_dates)),
      ("duplicate_dates", json_string_array(q.duplicate_dates)),
      ("out_of_order", q.out_of_order.to_string()),
      ("suspicious", json_string_array(q.suspicious)),
    ],
    "  ",
  )
  let pairs : Array[(String, String)] = [
    ("source", json_string(report.source)),
    ("goal", report.goal.to_string()),
    ("total_days", s.total_days.to_string()),
    ("steps", steps),
    ("sleep", sleep),
    ("trend", trend),
    ("correlation", correlation),
    ("weeks", json_weeks(report.weeks)),
    ("quality", quality),
    ("rejected", json_rejections(report.rejected)),
  ]
  json_object(pairs, "") + "\n"
}

///|
/// Daily records as a JSON array, for consumers that want the raw series.
pub fn records_to_json(records : Array[@health.DailyRecord]) -> String {
  let parts : Array[String] = []
  for record in records {
    parts.push(
      "  " +
      json_object(
        [
          ("date", json_string(record.date)),
          ("steps", record.steps.to_string()),
          ("sleep_hours", json_num(record.sleep_hours, 2)),
        ],
        "",
      ),
    )
  }
  if parts.length() == 0 {
    "[]\n"
  } else {
    "[\n" + parts.join(",\n") + "\n]\n"
  }
}
