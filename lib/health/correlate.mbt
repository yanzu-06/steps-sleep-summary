///|
/// Does walking more go together with sleeping longer?
///
/// This is the question the tool exists to answer, and it is a
/// correlation, not a cause. The report therefore always carries the
/// caveat and the sample size: a coefficient computed from five days is
/// not a finding, and saying otherwise would be dishonest.

///|
#derive(Debug)
pub struct Correlation {
  /// Pearson's r in `[-1, 1]`.
  coefficient : Double
  /// `positive`, `negative` or `none`.
  direction : String
  /// `strong`, `moderate`, `weak` or `negligible`.
  strength : String
  sample_days : Int
  /// Plain-language reading, including the necessary caveats.
  note : String
}

///|
/// Correlate daily steps with daily sleep over the same days.
pub fn steps_vs_sleep(records : Array[DailyRecord]) -> Correlation {
  let n = records.length()
  let r = @stats.pearson(steps_series(records), sleep_series(records))
  let magnitude = r.abs()
  let strength = if magnitude >= 0.7 {
    "strong"
  } else if magnitude >= 0.4 {
    "moderate"
  } else if magnitude >= 0.2 {
    "weak"
  } else {
    "negligible"
  }
  let direction = if n < 2 || magnitude < 0.2 {
    "none"
  } else if r > 0.0 {
    "positive"
  } else {
    "negative"
  }
  let reading = match direction {
    "positive" => "days with more steps tend to come with more sleep."
    "negative" => "days with more steps tend to come with less sleep."
    _ => "no clear linear relation between steps and sleep."
  }
  let caveat = if n < 7 {
    " Only \{n} days of data, far too few to conclude anything."
  } else if n < 30 {
    " Based on \{n} days; treat as a hint, not a conclusion."
  } else {
    " Based on \{n} days. Correlation is not causation."
  }
  {
    coefficient: r,
    direction,
    strength,
    sample_days: n,
    note: reading + caveat,
  }
}
