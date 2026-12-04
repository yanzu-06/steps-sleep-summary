///|
/// Turning raw CSV text into validated `DailyRecord`s.
///
/// Every rejected row is kept with its row number and a reason, so the
/// report can say exactly what was dropped instead of failing silently.
/// Physically blank lines and `#` comment lines are ignored rather than
/// counted as errors.

///|
/// One row that could not be used.
#derive(Debug, Eq)
pub struct RejectedRow {
  /// 1-based record index in the parsed CSV, header included.
  row : Int
  raw : String
  reason : String
}

///|
/// The outcome of reading a whole document.
#derive(Debug)
pub struct Ingest {
  records : Array[DailyRecord]
  rejected : Array[RejectedRow]
  delimiter : Char
  had_header : Bool
}

///|
fn is_blank(row : Array[String]) -> Bool {
  if row.length() == 0 {
    return true
  }
  for cell in row {
    if cell.trim().length() > 0 {
      return false
    }
  }
  true
}

///|
fn is_comment(row : Array[String]) -> Bool {
  // Only the first cell is inspected: a comment that itself contains
  // the delimiter still starts with `#` in that cell.
  row.length() > 0 && row[0].trim().has_prefix("#")
}

///|
fn abbreviated(raw : String) -> String {
  let chars = raw.to_array()
  if chars.length() <= 60 {
    raw
  } else {
    let head : Array[Char] = []
    let mut i = 0
    while i < 60 {
      head.push(chars[i])
      i += 1
    }
    String::from_array(head) + "..."
  }
}

///|
/// Read a whole document. The delimiter and the header are both
/// detected, and column order is taken from the header when present.
pub fn ingest(text : String) -> Ingest {
  let delimiter = @csv.detect_delimiter(text)
  let rows = @csv.parse_with(text, delimiter~)
  let rejected : Array[RejectedRow] = []
  let records : Array[DailyRecord] = []
  if rows.length() == 0 {
    return { records, rejected, delimiter, had_header: false }
  }
  let mut columns = ColumnMap::default()
  let mut had_header = false
  let mut start = 0
  // Look for a header on the first line that is neither blank nor a
  // comment: exports often open with a preamble, and rows[0] would
  // otherwise be that preamble.
  let mut candidate = -1
  let mut k = 0
  while k < rows.length() {
    if !is_blank(rows[k]) && !is_comment(rows[k]) {
      candidate = k
      break
    }
    k += 1
  }
  if candidate >= 0 {
    match detect_columns(rows[candidate]) {
      Some(found) => {
        columns = found
        had_header = true
        start = candidate + 1
      }
      None => ()
    }
  }
  let mut i = start
  while i < rows.length() {
    let row = rows[i]
    if is_blank(row) || is_comment(row) {
      i += 1
      continue
    }
    let needed = if columns.date > columns.steps {
      if columns.date > columns.sleep { columns.date } else { columns.sleep }
    } else if columns.steps > columns.sleep {
      columns.steps
    } else {
      columns.sleep
    }
    if row.length() <= needed {
      rejected.push({
        row: i + 1,
        raw: abbreviated(row.join(",")),
        reason: "expected at least \{needed + 1} cells, found \{row.length()}",
      })
      i += 1
      continue
    }
    let raw_date = row[columns.date]
    let raw_steps = row[columns.steps]
    let raw_sleep = row[columns.sleep]
    match parse_date(raw_date) {
      None => {
        rejected.push({
          row: i + 1,
          raw: abbreviated(row.join(",")),
          reason: "invalid date '\{raw_date.trim()}', expected YYYY-MM-DD",
        })
        i += 1
        continue
      }
      Some(_) => ()
    }
    let steps = @string.parse_int(raw_steps.trim()) catch {
      _ => {
        rejected.push({
          row: i + 1,
          raw: abbreviated(row.join(",")),
          reason: "steps '\{raw_steps.trim()}' is not a whole number",
        })
        i += 1
        continue
      }
    }
    let sleep = @string.parse_double(raw_sleep.trim()) catch {
      _ => {
        rejected.push({
          row: i + 1,
          raw: abbreviated(row.join(",")),
          reason: "sleep '\{raw_sleep.trim()}' is not a number",
        })
        i += 1
        continue
      }
    }
    if steps < 0 {
      rejected.push({
        row: i + 1,
        raw: abbreviated(row.join(",")),
        reason: "steps cannot be negative",
      })
    } else if sleep < 0.0 || sleep > 24.0 {
      rejected.push({
        row: i + 1,
        raw: abbreviated(row.join(",")),
        reason: "sleep \{sleep}h is outside the possible range 0-24h",
      })
    } else {
      records.push({
        date: raw_date.trim().to_owned(),
        steps: steps.to_int(),
        sleep_hours: sleep,
      })
    }
    i += 1
  }
  { records, rejected, delimiter, had_header }
}

///|
/// Group rejected rows by cause, most frequent first, as
/// `"3 rows: invalid date"` lines ready to print.
pub fn rejection_summary(rejected : Array[RejectedRow]) -> Array[String] {
  let labels = [
    "invalid date", "steps is not a whole number", "sleep is not a number",
    "negative steps", "sleep outside 0-24h", "too few cells", "other",
  ]
  let markers = [
    "invalid date", "not a whole number", "is not a number", "cannot be negative",
    "outside the possible range", "expected at least", "",
  ]
  let counts = [0, 0, 0, 0, 0, 0, 0]
  for row in rejected {
    let mut bucket = labels.length() - 1
    let mut k = 0
    while k < markers.length() - 1 {
      if markers[k].length() > 0 && row.reason.contains(markers[k]) {
        bucket = k
      }
      k += 1
    }
    counts[bucket] = counts[bucket] + 1
  }
  let lines : Array[String] = []
  for k in 0..<labels.length() {
    if counts[k] > 0 {
      let plural = if counts[k] == 1 { "row" } else { "rows" }
      lines.push("\{counts[k]} \{plural}: \{labels[k]}")
    }
  }
  lines
}

///|
/// Steps as `Double`, in file order.
pub fn steps_series(records : Array[DailyRecord]) -> Array[Double] {
  let out : Array[Double] = []
  for record in records {
    out.push(record.steps.to_double())
  }
  out
}

///|
/// Sleep hours as `Double`, in file order.
pub fn sleep_series(records : Array[DailyRecord]) -> Array[Double] {
  let out : Array[Double] = []
  for record in records {
    out.push(record.sleep_hours)
  }
  out
}

///|
/// Day numbers as `Double`, for use as the regression x-axis.
pub fn day_series(records : Array[DailyRecord]) -> Array[Double] {
  let out : Array[Double] = []
  for record in records {
    match parse_date(record.date) {
      Some(date) => out.push(days_from_civil(date).to_double())
      None => out.push(0.0)
    }
  }
  out
}
