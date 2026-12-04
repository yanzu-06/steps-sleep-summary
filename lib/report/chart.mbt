///|
/// Terminal charts drawn with Unicode block characters.
///
/// A command-line report has no pixels, but eight block heights are
/// enough to show the shape of a week at a glance, and they cost one
/// line of output. Every function degrades gracefully on degenerate
/// input: a constant series draws a flat mid-height line rather than
/// dividing by a zero range.

///|
/// The eight block heights, lowest first.
fn blocks() -> Array[Char] {
  ['▁', '▂', '▃', '▄', '▅', '▆', '▇', '█']
}

///|
/// One line of block characters, one character per value, scaled to
/// the range of the series itself.
pub fn sparkline(values : Array[Double]) -> String {
  let out : Array[Char] = []
  if values.length() == 0 {
    return ""
  }
  let scale = blocks()
  let mut lo = values[0]
  let mut hi = values[0]
  for v in values {
    if v < lo {
      lo = v
    }
    if v > hi {
      hi = v
    }
  }
  let span = hi - lo
  for v in values {
    if span <= 0.0 {
      out.push(scale[3])
    } else {
      let ratio = (v - lo) / span
      let mut index = (ratio * 7.0).round().to_int()
      if index < 0 {
        index = 0
      }
      if index > 7 {
        index = 7
      }
      out.push(scale[index])
    }
  }
  String::from_array(out)
}

///|
/// A horizontal bar of `width` cells: filled blocks for the value,
/// light blocks for the remainder. Values above `maximum` fill the bar.
pub fn bar(value : Double, maximum : Double, width : Int) -> String {
  if width <= 0 {
    return ""
  }
  let ratio = if maximum <= 0.0 { 0.0 } else { value / maximum }
  let mut filled = (ratio * width.to_double()).round().to_int()
  if filled < 0 {
    filled = 0
  }
  if filled > width {
    filled = width
  }
  let out : Array[Char] = []
  for i in 0..<width {
    out.push(if i < filled { '█' } else { '░' })
  }
  String::from_array(out)
}

///|
/// A bar for a percentage in `[0, 100]`.
pub fn percent_bar(percent : Double, width : Int) -> String {
  bar(percent, 100.0, width)
}

///|
/// A row of the steps chart: date label, bar, then the value.
pub fn chart_row(
  label : String,
  value : Double,
  maximum : Double,
  width : Int,
  value_text : String,
) -> String {
  pad_right(label, 11) + bar(value, maximum, width) + " " + value_text
}

///|
/// A compact per-day chart, one row per record, newest at the bottom.
pub fn daily_chart(
  records : Array[@health.DailyRecord],
  width : Int,
  goal : Int,
) -> String {
  let lines : Array[String] = []
  if records.length() == 0 {
    return ""
  }
  let mut maximum = 0.0
  for record in records {
    if record.steps.to_double() > maximum {
      maximum = record.steps.to_double()
    }
  }
  if goal.to_double() > maximum {
    maximum = goal.to_double()
  }
  for record in records {
    let marker = if record.steps >= goal { "✓" } else { "·" }
    lines.push(
      marker +
      " " +
      chart_row(
        record.date,
        record.steps.to_double(),
        maximum,
        width,
        pad_left(thousands(record.steps), 7),
      ),
    )
  }
  lines.join("\n")
}
