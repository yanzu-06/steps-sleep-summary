///|
/// Domain model and civil-calendar arithmetic.
///
/// Dates are validated strictly rather than trusted: `2026-02-30` is
/// rejected instead of silently producing a nonsense trend line. The
/// day-number conversion is Howard Hinnant's `days_from_civil`
/// algorithm, which needs no lookup table and works for negative day
/// numbers, so exports that cross 1970-01-01 still behave.

///|
/// One day of health data.
#derive(Debug, Eq)
pub struct DailyRecord {
  date : String
  steps : Int
  sleep_hours : Double
}

///|
/// A validated calendar date.
#derive(Debug, Eq)
pub struct CivilDate {
  year : Int
  month : Int
  day : Int
}

///|
/// Maps the three logical columns onto physical CSV column indices.
#derive(Debug, Eq)
pub struct ColumnMap {
  date : Int
  steps : Int
  sleep : Int
}

///|
/// The default layout: `date,steps,sleep_hours`.
pub fn ColumnMap::default() -> ColumnMap {
  { date: 0, steps: 1, sleep: 2 }
}

///|
pub fn is_leap_year(year : Int) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// Number of days in a month; 0 for an out-of-range month.
pub fn days_in_month(year : Int, month : Int) -> Int {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
fn digits_to_int(text : String) -> Int? {
  if text.length() == 0 {
    return None
  }
  let mut value = 0
  for c in text {
    if c < '0' || c > '9' {
      return None
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  Some(value)
}

///|
/// Parse a strict `YYYY-MM-DD` date, rejecting impossible dates.
/// Surrounding whitespace is ignored; any other shape returns `None`.
pub fn parse_date(text : String) -> CivilDate? {
  let trimmed = text.trim().to_owned()
  let parts : Array[String] = []
  for part in trimmed.split("-") {
    parts.push(part.to_owned())
  }
  if parts.length() != 3 {
    return None
  }
  if parts[0].length() != 4 || parts[1].length() != 2 || parts[2].length() != 2 {
    return None
  }
  match
    (digits_to_int(parts[0]), digits_to_int(parts[1]), digits_to_int(parts[2])) {
    (Some(year), Some(month), Some(day)) => {
      if month < 1 || month > 12 {
        return None
      }
      if day < 1 || day > days_in_month(year, month) {
        return None
      }
      Some({ year, month, day })
    }
    _ => None
  }
}

///|
/// Days since 1970-01-01. Negative for earlier dates.
pub fn days_from_civil(date : CivilDate) -> Int {
  let shifted_year = if date.month <= 2 { date.year - 1 } else { date.year }
  let era = if shifted_year >= 0 {
    shifted_year / 400
  } else {
    (shifted_year - 399) / 400
  }
  let year_of_era = shifted_year - era * 400
  let month_prime = if date.month > 2 { date.month - 3 } else { date.month + 9 }
  let day_of_year = (153 * month_prime + 2) / 5 + date.day - 1
  let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year
  era * 146097 + day_of_era - 719468
}

///|
/// Day of the week, 0 = Monday .. 6 = Sunday (ISO 8601 order).
pub fn weekday(date : CivilDate) -> Int {
  let days = days_from_civil(date)
  // 1970-01-01 was a Thursday, i.e. index 3 in Monday-first order.
  (((days % 7) + 7 + 3) % 7 + 7) % 7
}

///|
/// Day number of the Monday that starts this date's week.
pub fn week_start_days(date : CivilDate) -> Int {
  days_from_civil(date) - weekday(date)
}

///|
/// Rebuild `YYYY-MM-DD` from a day number, via Hinnant's inverse.
pub fn civil_from_days(days : Int) -> CivilDate {
  let z = days + 719468
  let era = if z >= 0 { z / 146097 } else { (z - 146096) / 146097 }
  let day_of_era = z - era * 146097
  let year_of_era = (
      day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096
    ) / 365
  let year = year_of_era + era * 400
  let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100)
  let month_prime = (5 * day_of_year + 2) / 153
  let day = day_of_year - (153 * month_prime + 2) / 5 + 1
  let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 }
  { year: if month <= 2 { year + 1 } else { year }, month, day }
}

///|
fn pad2(value : Int) -> String {
  if value < 10 { "0\{value}" } else { value.to_string() }
}

///|
/// Format as `YYYY-MM-DD`.
pub fn CivilDate::to_string(self : CivilDate) -> String {
  "\{self.year}-\{pad2(self.month)}-\{pad2(self.day)}"
}

///|
/// Format a day number directly as `YYYY-MM-DD`.
pub fn format_days(days : Int) -> String {
  civil_from_days(days).to_string()
}

///|
/// Recognise a header row and locate the three logical columns.
///
/// Accepts common English and Chinese aliases, in any column order, so
/// exports from different health apps can be read without editing.
/// Returns `None` when the row is not a recognisable header.
pub fn detect_columns(header : Array[String]) -> ColumnMap? {
  let mut date = -1
  let mut steps = -1
  let mut sleep = -1
  let mut i = 0
  while i < header.length() {
    let name = header[i].trim().to_owned().to_lower()
    if name == "date" || name == "day" || name == "日期" {
      date = i
    } else if name == "steps" || name == "step" || name == "step_count" ||
      name == "步数" {
      steps = i
    } else if name == "sleep" || name == "sleep_hours" || name == "sleep_hour" ||
      name == "sleep_duration" || name == "睡眠" || name == "睡眠时长" {
      sleep = i
    }
    i += 1
  }
  if date >= 0 && steps >= 0 && sleep >= 0 {
    Some({ date, steps, sleep })
  } else {
    None
  }
}
