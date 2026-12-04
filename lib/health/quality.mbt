///|
/// Data-quality checks that matter for real exports.
///
/// Health apps export gaps, duplicated days and occasionally absurd
/// values. Reporting them is more useful than hiding them: a "trend"
/// computed over a month with twelve missing days should come with that
/// fact attached.

///|
/// Maximum number of individual dates listed for any single issue.
const MAX_LISTED : Int = 8

///|
#derive(Debug)
pub struct Quality {
  first_date : String
  last_date : String
  /// Days from the first to the last date, inclusive.
  span_days : Int
  days_recorded : Int
  missing_days : Int
  /// Up to `MAX_LISTED` missing dates, ascending.
  missing_dates : Array[String]
  duplicate_dates : Array[String]
  /// True when the file is not in ascending date order.
  out_of_order : Bool
  /// Records that parsed but look implausible, with the reason.
  suspicious : Array[String]
}

///|
/// Inspect parsed records for gaps, duplicates, ordering and outliers.
pub fn inspect(records : Array[DailyRecord]) -> Quality {
  let empty : Quality = {
    first_date: "",
    last_date: "",
    span_days: 0,
    days_recorded: 0,
    missing_days: 0,
    missing_dates: [],
    duplicate_dates: [],
    out_of_order: false,
    suspicious: [],
  }
  let n = records.length()
  if n == 0 {
    return empty
  }
  let days_list : Array[Int] = []
  for record in records {
    match parse_date(record.date) {
      Some(date) => days_list.push(days_from_civil(date))
      None => days_list.push(0)
    }
  }
  let mut out_of_order = false
  let mut i = 1
  while i < n {
    if days_list[i] < days_list[i - 1] {
      out_of_order = true
    }
    i += 1
  }
  let duplicate_dates : Array[String] = []
  i = 0
  while i < n {
    let mut j = i + 1
    let mut seen_before = false
    let mut k = 0
    while k < i {
      if days_list[k] == days_list[i] {
        seen_before = true
      }
      k += 1
    }
    if !seen_before {
      let mut count = 0
      j = i
      while j < n {
        if days_list[j] == days_list[i] {
          count += 1
        }
        j += 1
      }
      if count > 1 {
        duplicate_dates.push("\{records[i].date} (\{count} rows)")
      }
    }
    i += 1
  }
  let sorted_days : Array[Int] = []
  for d in days_list {
    sorted_days.push(d)
  }
  sorted_days.sort()
  let first = sorted_days[0]
  let last = sorted_days[sorted_days.length() - 1]
  let span = last - first + 1
  let missing_dates : Array[String] = []
  let mut missing = 0
  let mut day = first
  while day <= last {
    let mut present = false
    for d in days_list {
      if d == day {
        present = true
      }
    }
    if !present {
      missing += 1
      if missing_dates.length() < MAX_LISTED {
        missing_dates.push(format_days(day))
      }
    }
    day += 1
  }
  let suspicious : Array[String] = []
  for record in records {
    if record.steps > 60000 {
      suspicious.push("\{record.date}: \{record.steps} steps is unusually high")
    }
    if record.sleep_hours < 3.0 {
      suspicious.push(
        "\{record.date}: only \{record.sleep_hours}h sleep recorded, possibly incomplete",
      )
    }
  }
  {
    first_date: format_days(first),
    last_date: format_days(last),
    span_days: span,
    days_recorded: n,
    missing_days: missing,
    missing_dates,
    duplicate_dates,
    out_of_order,
    suspicious,
  }
}
