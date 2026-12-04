///|
/// Calendar aggregation by Monday-first week.
///
/// Weeks are keyed by the date of their Monday rather than by ISO week
/// number: a label such as `2026-11-23` cannot be misread across a year
/// boundary, which is exactly where ISO week numbering confuses people.

///|
#derive(Debug)
pub struct WeekSummary {
  /// Monday of the week, `YYYY-MM-DD`.
  week_start : String
  /// Sunday of the week, `YYYY-MM-DD`.
  week_end : String
  days_recorded : Int
  total_steps : Int
  average_steps : Double
  average_sleep_hours : Double
  days_meeting_goal : Int
}

///|
/// Group records into weeks, in first-seen order.
pub fn by_week(records : Array[DailyRecord], step_goal : Int) -> Array[WeekSummary] {
  let starts : Array[Int] = []
  let buckets : Array[Array[DailyRecord]] = []
  for record in records {
    match parse_date(record.date) {
      None => ()
      Some(date) => {
        let start = week_start_days(date)
        let mut found = -1
        let mut i = 0
        while i < starts.length() {
          if starts[i] == start {
            found = i
          }
          i += 1
        }
        if found < 0 {
          starts.push(start)
          buckets.push([record])
        } else {
          buckets[found].push(record)
        }
      }
    }
  }
  let weeks : Array[WeekSummary] = []
  let mut i = 0
  while i < starts.length() {
    let bucket = buckets[i]
    let summary = summarize(bucket, step_goal)
    weeks.push({
      week_start: format_days(starts[i]),
      week_end: format_days(starts[i] + 6),
      days_recorded: bucket.length(),
      total_steps: summary.total_steps,
      average_steps: summary.average_steps,
      average_sleep_hours: summary.average_sleep_hours,
      days_meeting_goal: summary.days_meeting_goal,
    })
    i += 1
  }
  weeks
}

///|
/// Percentage change between the last two weeks' average steps.
/// Returns `None` when fewer than two weeks exist or the base is zero.
pub fn week_over_week(weeks : Array[WeekSummary]) -> Double? {
  let n = weeks.length()
  if n < 2 {
    return None
  }
  let previous = weeks[n - 2].average_steps
  let current = weeks[n - 1].average_steps
  if previous == 0.0 {
    None
  } else {
    Some((current - previous) / previous * 100.0)
  }
}
