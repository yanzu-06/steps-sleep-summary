///|
/// Descriptive and inferential statistics over `Array[Double]`.
///
/// Everything here is implemented from the definitions, with no
/// dependency beyond the standard library. The module is deliberately
/// total: empty or degenerate input yields a documented neutral value
/// instead of trapping, because a health export with a single day of
/// data must still produce a readable report.
///
/// Conventions:
///   - `mean`, `median`, `percentile` of an empty array are 0.0
///   - `variance` / `stdev` are sample statistics (n - 1 denominator)
///     and are 0.0 when fewer than two observations exist
///   - `pearson` and `linregress` return 0 slope / 0 correlation when
///     either series has zero variance, since the quotient is undefined

///|
/// Result of an ordinary least squares fit `y = intercept + slope * x`.
#derive(Debug)
pub struct Regression {
  slope : Double
  intercept : Double
  /// Coefficient of determination in `[0, 1]`: the share of variance
  /// in `y` that the straight line explains. 1.0 is a perfect fit.
  r_squared : Double
}

///|
fn sorted_copy(xs : Array[Double]) -> Array[Double] {
  let copy : Array[Double] = []
  for x in xs {
    copy.push(x)
  }
  copy.sort()
  copy
}

///|
/// Arithmetic mean, 0.0 for an empty array.
pub fn mean(xs : Array[Double]) -> Double {
  if xs.length() == 0 {
    return 0.0
  }
  let mut total = 0.0
  for x in xs {
    total += x
  }
  total / xs.length().to_double()
}

///|
/// Sample variance with Bessel's correction, 0.0 when n < 2.
pub fn variance(xs : Array[Double]) -> Double {
  let n = xs.length()
  if n < 2 {
    return 0.0
  }
  let m = mean(xs)
  let mut acc = 0.0
  for x in xs {
    let d = x - m
    acc += d * d
  }
  acc / (n - 1).to_double()
}

///|
/// Sample standard deviation.
pub fn stdev(xs : Array[Double]) -> Double {
  variance(xs).sqrt()
}

///|
/// Median; the mean of the two central values for an even count.
pub fn median(xs : Array[Double]) -> Double {
  let n = xs.length()
  if n == 0 {
    return 0.0
  }
  let sorted = sorted_copy(xs)
  if n % 2 == 1 {
    sorted[n / 2]
  } else {
    (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0
  }
}

///|
/// Percentile with linear interpolation between closest ranks.
/// `p` is clamped to `[0, 100]`.
pub fn percentile(xs : Array[Double], p : Double) -> Double {
  let n = xs.length()
  if n == 0 {
    return 0.0
  }
  let sorted = sorted_copy(xs)
  let clamped = if p < 0.0 { 0.0 } else if p > 100.0 { 100.0 } else { p }
  let rank = clamped / 100.0 * (n - 1).to_double()
  let lo = rank.floor().to_int()
  let hi = if lo + 1 < n { lo + 1 } else { lo }
  let frac = rank - lo.to_double()
  sorted[lo] + frac * (sorted[hi] - sorted[lo])
}

///|
/// Smallest value, 0.0 for an empty array.
pub fn min_value(xs : Array[Double]) -> Double {
  if xs.length() == 0 {
    return 0.0
  }
  let mut best = xs[0]
  for x in xs {
    if x < best {
      best = x
    }
  }
  best
}

///|
/// Largest value, 0.0 for an empty array.
pub fn max_value(xs : Array[Double]) -> Double {
  if xs.length() == 0 {
    return 0.0
  }
  let mut best = xs[0]
  for x in xs {
    if x > best {
      best = x
    }
  }
  best
}

///|
/// Ordinary least squares regression of `ys` on `xs`.
///
/// The two series are paired index by index up to the shorter length.
/// Returns a flat line at the mean of `y` when `x` has zero variance.
pub fn linregress(xs : Array[Double], ys : Array[Double]) -> Regression {
  let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
  if n == 0 {
    return { slope: 0.0, intercept: 0.0, r_squared: 0.0 }
  }
  let mut sx = 0.0
  let mut sy = 0.0
  let mut i = 0
  while i < n {
    sx += xs[i]
    sy += ys[i]
    i += 1
  }
  let mx = sx / n.to_double()
  let my = sy / n.to_double()
  let mut sxy = 0.0
  let mut sxx = 0.0
  let mut syy = 0.0
  i = 0
  while i < n {
    let dx = xs[i] - mx
    let dy = ys[i] - my
    sxy += dx * dy
    sxx += dx * dx
    syy += dy * dy
    i += 1
  }
  if sxx == 0.0 {
    return { slope: 0.0, intercept: my, r_squared: 0.0 }
  }
  let slope = sxy / sxx
  let r_squared = if syy == 0.0 { 0.0 } else { sxy * sxy / (sxx * syy) }
  { slope, intercept: my - slope * mx, r_squared }
}

///|
/// Pearson product-moment correlation coefficient in `[-1, 1]`.
/// Zero when either series is constant or fewer than two pairs exist.
pub fn pearson(xs : Array[Double], ys : Array[Double]) -> Double {
  let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
  if n < 2 {
    return 0.0
  }
  let mut sx = 0.0
  let mut sy = 0.0
  let mut i = 0
  while i < n {
    sx += xs[i]
    sy += ys[i]
    i += 1
  }
  let mx = sx / n.to_double()
  let my = sy / n.to_double()
  let mut sxy = 0.0
  let mut sxx = 0.0
  let mut syy = 0.0
  i = 0
  while i < n {
    let dx = xs[i] - mx
    let dy = ys[i] - my
    sxy += dx * dy
    sxx += dx * dx
    syy += dy * dy
    i += 1
  }
  let denom = (sxx * syy).sqrt()
  if denom == 0.0 {
    0.0
  } else {
    sxy / denom
  }
}

///|
/// Trailing moving average with a full window.
///
/// Returns `n - window + 1` values, so the first output corresponds to
/// `xs[0:window]`. An impossible window yields an empty array.
pub fn moving_average(xs : Array[Double], window : Int) -> Array[Double] {
  let out : Array[Double] = []
  let n = xs.length()
  if window <= 0 || window > n {
    return out
  }
  let mut acc = 0.0
  let mut i = 0
  while i < window {
    acc += xs[i]
    i += 1
  }
  out.push(acc / window.to_double())
  i = window
  while i < n {
    acc += xs[i] - xs[i - window]
    out.push(acc / window.to_double())
    i += 1
  }
  out
}
