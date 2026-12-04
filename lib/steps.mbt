///|
/// Steps & sleep summary: core data processing.
///
/// Input CSV format (one day per line, header optional):
///   date,steps,sleep_hours
///   2026-11-26,2524,7.5
///   2026-11-27,4281,6.8
///
/// `sleep_hours` is a decimal number of hours, e.g. 7.5 means 7h30m.
/// Lines that are empty, start with `#`, are the header, or cannot be
/// parsed are skipped by `parse_csv`.
///
/// The CLI in `main/main.mbt` only handles files and arguments; all
/// parsing and statistics live here so they can be tested directly.

///|
/// One day of health data.
#derive(Debug, Eq)
pub struct DailyRecord {
  date : String
  steps : Int32
  sleep_hours : Double
}

///|
/// Summary statistics for a set of days.
#derive(Debug, Eq)
pub struct Summary {
  total_days : Int32
  total_steps : Int32
  average_steps : Double
  best_steps : Int32
  best_date : String
  total_sleep_hours : Double
  average_sleep_hours : Double
  days_meeting_goal : Int32
  step_goal : Int32
}

///|
/// Parse one CSV line. Returns `None` for the header, empty lines,
/// comment lines and malformed rows.
pub fn parse_record(line : String) -> DailyRecord? {
  let trimmed = line.trim()
  if trimmed.is_empty() || trimmed.has_prefix("#") {
    return None
  }
  let cells : Array[String] = []
  for cell in trimmed.split(",") {
    cells.push(cell.trim().to_owned())
  }
  if cells.length() < 3 {
    return None
  }
  let date = cells[0]
  if date == "date" {
    return None
  }
  let steps : Int32 = @string.parse_int(cells[1]) catch { _ => return None }
  let sleep_hours : Double = @string.parse_double(cells[2]) catch {
    _ => return None
  }
  if steps < 0 || sleep_hours < 0.0 {
    return None
  }
  Some({ date, steps, sleep_hours, })
}

///|
/// Parse a whole CSV document into daily records, in file order.
/// Malformed rows are skipped; see `parse_record`.
pub fn parse_csv(text : String) -> Array[DailyRecord] {
  let records : Array[DailyRecord] = []
  for line in text.split("\n") {
    match parse_record(line.to_string()) {
      Some(record) => records.push(record)
      None => ()
    }
  }
  records
}

///|
/// Average steps over `records[start:end]` (end exclusive).
/// Out-of-range bounds are clamped; an empty range averages to 0.
pub fn average_steps_in_range(
  records : Array[DailyRecord],
  start : Int32,
  end : Int32,
) -> Double {
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > records.length() { records.length() } else { end }
  if hi <= lo {
    return 0.0
  }
  let mut total = 0
  let mut i = lo
  while i < hi {
    total += records[i].steps
    i += 1
  }
  total.to_double() / (hi - lo).to_double()
}

///|
/// Describe a steps trend from the average of an earlier period to
/// the average of a later period. A change of more than 100 steps
/// per day counts as rising / falling, anything smaller is steady.
pub fn trend_label(first_avg : Double, second_avg : Double) -> String {
  if second_avg > first_avg + 100.0 {
    "rising"
  } else if second_avg < first_avg - 100.0 {
    "falling"
  } else {
    "steady"
  }
}

///|
/// Summarise a set of daily records against a daily step goal
/// (for example 10000 steps).
pub fn summarize(records : Array[DailyRecord], step_goal : Int32) -> Summary {
  let mut total_steps = 0
  let mut total_sleep_hours = 0.0
  let mut best_steps = 0
  let mut best_date = ""
  let mut days_meeting_goal = 0
  for record in records {
    total_steps += record.steps
    total_sleep_hours += record.sleep_hours
    if record.steps > best_steps {
      best_steps = record.steps
      best_date = record.date
    }
    if record.steps >= step_goal {
      days_meeting_goal += 1
    }
  }
  let total_days = records.length()
  let average_steps = if total_days > 0 {
    total_steps.to_double() / total_days.to_double()
  } else {
    0.0
  }
  let average_sleep_hours = if total_days > 0 {
    total_sleep_hours / total_days.to_double()
  } else {
    0.0
  }
  {
    total_days,
    total_steps,
    average_steps,
    best_steps,
    best_date,
    total_sleep_hours,
    average_sleep_hours,
    days_meeting_goal,
    step_goal,
  }
}

///|
/// Render a summary as human-readable text.
pub fn format_summary(summary : Summary) -> String {
  "Days: \{summary.total_days}\n" +
  "Total steps: \{summary.total_steps}\n" +
  "Average steps per day: \{summary.average_steps}\n" +
  "Best day: \{summary.best_date} (\{summary.best_steps} steps)\n" +
  "Total sleep: \{summary.total_sleep_hours} hours\n" +
  "Average sleep per day: \{summary.average_sleep_hours} hours\n" +
  "Days meeting the \{summary.step_goal}-step goal: \{summary.days_meeting_goal}\n"
}
