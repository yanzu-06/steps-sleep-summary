///|
/// Black-box tests for the statistics primitives.
///
/// Expected values are worked out by hand so the tests check the
/// mathematics rather than the implementation's own assumptions.

///|
fn assert_close(actual : Double, expected : Double) -> Unit raise {
  assert_true(
    (actual - expected).abs() < 1.0e-9,
    msg="expected \{expected}, got \{actual}",
  )
}

///|
test "mean of a known series" {
  assert_close(@stats.mean([1.0, 2.0, 3.0, 4.0]), 2.5)
  assert_close(@stats.mean([]), 0.0)
  assert_close(@stats.mean([7.0]), 7.0)
}

///|
test "variance uses the n-1 denominator" {
  // 1,2,3,4: mean 2.5, squared deviations 2.25+0.25+0.25+2.25 = 5
  assert_close(@stats.variance([1.0, 2.0, 3.0, 4.0]), 5.0 / 3.0)
  assert_close(@stats.stdev([1.0, 2.0, 3.0, 4.0]), (5.0 / 3.0).sqrt())
  assert_close(@stats.variance([4.0]), 0.0)
  assert_close(@stats.stdev([]), 0.0)
}

///|
test "median for odd and even counts" {
  assert_close(@stats.median([3.0, 1.0, 2.0]), 2.0)
  assert_close(@stats.median([4.0, 1.0, 3.0, 2.0]), 2.5)
  assert_close(@stats.median([]), 0.0)
}

///|
test "median does not mutate its input" {
  let xs = [3.0, 1.0, 2.0]
  ignore(@stats.median(xs))
  assert_eq(xs, [3.0, 1.0, 2.0])
}

///|
test "percentile interpolates and clamps" {
  let xs = [1.0, 2.0, 3.0, 4.0]
  assert_close(@stats.percentile(xs, 0.0), 1.0)
  assert_close(@stats.percentile(xs, 50.0), 2.5)
  assert_close(@stats.percentile(xs, 100.0), 4.0)
  // rank = 0.25 * 3 = 0.75 -> 1 + 0.75 * (2 - 1)
  assert_close(@stats.percentile(xs, 25.0), 1.75)
  assert_close(@stats.percentile(xs, -10.0), 1.0)
  assert_close(@stats.percentile(xs, 250.0), 4.0)
}

///|
test "min and max" {
  assert_close(@stats.min_value([3.0, -1.0, 2.0]), -1.0)
  assert_close(@stats.max_value([3.0, -1.0, 2.0]), 3.0)
  assert_close(@stats.min_value([]), 0.0)
  assert_close(@stats.max_value([]), 0.0)
}

///|
test "regression recovers an exact straight line" {
  // y = 1 + 2x
  let xs = [0.0, 1.0, 2.0, 3.0]
  let ys = [1.0, 3.0, 5.0, 7.0]
  let fit = @stats.linregress(xs, ys)
  assert_close(fit.slope, 2.0)
  assert_close(fit.intercept, 1.0)
  assert_close(fit.r_squared, 1.0)
}

///|
test "regression of a level series has zero slope" {
  let fit = @stats.linregress([0.0, 1.0, 2.0], [5.0, 5.0, 5.0])
  assert_close(fit.slope, 0.0)
  assert_close(fit.intercept, 5.0)
  assert_close(fit.r_squared, 0.0)
}

///|
test "regression with a constant x is a flat line at the mean of y" {
  let fit = @stats.linregress([2.0, 2.0, 2.0], [1.0, 2.0, 3.0])
  assert_close(fit.slope, 0.0)
  assert_close(fit.intercept, 2.0)
}

///|
test "regression handles empty and single-point input" {
  assert_close(@stats.linregress([], []).slope, 0.0)
  let fit = @stats.linregress([1.0], [4.0])
  assert_close(fit.slope, 0.0)
  assert_close(fit.intercept, 4.0)
}

///|
test "regression pairs up to the shorter series" {
  let fit = @stats.linregress([0.0, 1.0, 2.0], [1.0, 3.0])
  assert_close(fit.slope, 2.0)
  assert_close(fit.intercept, 1.0)
}

///|
test "pearson is 1 for a perfect positive relation" {
  assert_close(@stats.pearson([1.0, 2.0, 3.0], [2.0, 4.0, 6.0]), 1.0)
}

///|
test "pearson is -1 for a perfect negative relation" {
  assert_close(@stats.pearson([1.0, 2.0, 3.0], [6.0, 4.0, 2.0]), -1.0)
}

///|
test "pearson of a constant series is zero, not NaN" {
  assert_close(@stats.pearson([1.0, 1.0, 1.0], [1.0, 2.0, 3.0]), 0.0)
  assert_close(@stats.pearson([1.0, 2.0, 3.0], [5.0, 5.0, 5.0]), 0.0)
}

///|
test "pearson is symmetric" {
  let a = [1.0, 2.0, 4.0, 8.0]
  let b = [3.0, 1.0, 5.0, 2.0]
  assert_close(@stats.pearson(a, b), @stats.pearson(b, a))
}

///|
test "pearson degenerate inputs" {
  assert_close(@stats.pearson([], []), 0.0)
  assert_close(@stats.pearson([1.0], [2.0]), 0.0)
}

///|
test "moving average uses a full trailing window" {
  let ma = @stats.moving_average([1.0, 2.0, 3.0, 4.0], 2)
  assert_eq(ma.length(), 3)
  assert_close(ma[0], 1.5)
  assert_close(ma[1], 2.5)
  assert_close(ma[2], 3.5)
}

///|
test "moving average rejects impossible windows" {
  assert_eq(@stats.moving_average([1.0, 2.0], 0).length(), 0)
  assert_eq(@stats.moving_average([1.0, 2.0], 5).length(), 0)
  assert_eq(@stats.moving_average([], 1).length(), 0)
}

///|
test "moving average of window one is the identity" {
  let ma = @stats.moving_average([4.0, 5.0, 6.0], 1)
  assert_eq(ma.length(), 3)
  assert_close(ma[0], 4.0)
  assert_close(ma[2], 6.0)
}
