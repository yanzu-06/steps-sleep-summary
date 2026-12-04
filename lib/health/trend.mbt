///|
/// Trend analysis by ordinary least squares on calendar day numbers.
///
/// Splitting a series in half and comparing the two averages -- the
/// obvious approach -- is dominated by whichever half happens to contain
/// the one big day. Fitting a line uses every observation, and also
/// yields `r_squared`, which says how much of the day-to-day variation
/// the line explains. A steep slope with a tiny r-squared is noise, and
/// the report says so instead of pretending otherwise.

///|
#derive(Debug)
pub struct Trend {
  /// Fitted change in steps per calendar day.
  slope_per_day : Double
  /// Goodness of fit in `[0, 1]`.
  r_squared : Double
  /// `rising`, `falling` or `steady`.
  direction : String
  /// Human-readable caveat about how much to trust the direction.
  confidence : String
  /// Predicted change across the whole recorded span, in steps.
  predicted_change : Double
  /// Mean steps over the first seven recorded days (or fewer).
  first_week_average : Double
  /// Mean steps over the last seven recorded days (or fewer).
  last_week_average : Double
  /// Seven-day trailing moving average, empty when too short.
  moving_average : Array[Double]
}

///|
fn head_average(xs : Array[Double], count : Int) -> Double {
  let slice : Array[Double] = []
  let mut i = 0
  while i < xs.length() && i < count {
    slice.push(xs[i])
    i += 1
  }
  @stats.mean(slice)
}

///|
fn tail_average(xs : Array[Double], count : Int) -> Double {
  let slice : Array[Double] = []
  let start = if xs.length() > count { xs.length() - count } else { 0 }
  let mut i = start
  while i < xs.length() {
    slice.push(xs[i])
    i += 1
  }
  @stats.mean(slice)
}

///|
/// Analyse the steps trend. Fewer than three days cannot support a fit
/// and are reported as `steady` with a `too little data` caveat.
pub fn analyse_trend(records : Array[DailyRecord]) -> Trend {
  let steps = steps_series(records)
  let n = records.length()
  let first = head_average(steps, 7)
  let last = tail_average(steps, 7)
  let moving = @stats.moving_average(steps, 7)
  if n < 3 {
    return {
      slope_per_day: 0.0,
      r_squared: 0.0,
      direction: "steady",
      confidence: "too little data for a trend (need at least 3 days)",
      predicted_change: 0.0,
      first_week_average: first,
      last_week_average: last,
      moving_average: moving,
    }
  }
  let days = day_series(records)
  // Recentre the x-axis on the first day: day numbers are large, and
  // recentring keeps the fit numerically tame and the intercept useful.
  let origin = days[0]
  let xs : Array[Double] = []
  for d in days {
    xs.push(d - origin)
  }
  let fit = @stats.linregress(xs, steps)
  let mean_steps = @stats.mean(steps)
  let predicted = fit.slope * (n - 1).to_double()
  // Call it steady unless the fitted change over the whole span amounts
  // to at least 5% of the typical day.
  let threshold = mean_steps.abs() * 0.05
  let direction = if predicted > threshold && predicted > 0.0 {
    "rising"
  } else if predicted < -threshold && predicted < 0.0 {
    "falling"
  } else {
    "steady"
  }
  let confidence = if fit.r_squared >= 0.5 {
    "the line explains most of the variation"
  } else if fit.r_squared >= 0.2 {
    "moderate fit, expect day-to-day scatter"
  } else {
    "weak fit, the direction is not reliable"
  }
  {
    slope_per_day: fit.slope,
    r_squared: fit.r_squared,
    direction,
    confidence,
    predicted_change: predicted,
    first_week_average: first,
    last_week_average: last,
    moving_average: moving,
  }
}
