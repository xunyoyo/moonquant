///|
test "square-root CLV maps sorted calibration times and rejects time extrapolation" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let one_year = reference_date.add_days(365)
  let two_years = reference_date.add_days(730)
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = flat_clv_process(reference_date, spot)
  // df = 2 and x0 = 0 give the exponential chi-square CDF 1 - exp(-x/2).
  let kernel = @process_core.SquareRootProcess::new(0.5, 1.0, 1.0)
  let model = @models.SquareRootCLVModel::new(
    process,
    kernel,
    [two_years, one_year],
    2,
    p_min=0.5,
    p_max=0.9,
  )
  let points = model.collocationPointsX(one_year)
  let ordinates = model.collocationPointsY(one_year)
  let old_mapping = model.g()
  let first = 4.0 - 2.0.sqrt() * 2.0
  let last = 4.0 + 2.0.sqrt() * 2.0
  let lower = -2.0 * @math.ln(0.5)
  let upper = -2.0 * @math.ln(0.1)
  let scale = (upper - lower) / (last - first)
  for i, x in [first, last] {
    @testkit.assert_close_fraction(
      points[i],
      scale * x + (lower - first),
      1.0e-12,
    )
    let expected_q = 1.0 - @math.exp(-points[i] / 2.0)
    @testkit.assert_close_fraction(
      model.cdf(one_year, ordinates[i]),
      expected_q,
      1.0e-10,
    )
    @testkit.assert_close_fraction(
      old_mapping(1.0, points[i]),
      ordinates[i],
      1.0e-10,
    )
  }
  let x = points[0]
  let interpolated = 0.5 * (old_mapping(1.0, x) + old_mapping(2.0, x))
  @testkit.assert_close_fraction(old_mapping(1.5, x), interpolated, 1.0e-12)
  for t in [0.5, 2.5] {
    let result : Result[Double, Error] = Ok(old_mapping(t, x)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
  }
  spot.set_value(120.0)
  let cached_mapping = model.g()
  @testkit.assert_close_fraction(cached_mapping(1.0, x), ordinates[0], 1.0e-10)
  @observe.LazyObjectBehavior::recalculate(model)
  let new_mapping = model.g()
  @testkit.assert_close_fraction(
    new_mapping(1.0, x),
    1.2 * ordinates[0],
    1.0e-10,
  )
}

///|
test "square-root CLV uses the noncentral transition distribution" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let maturity = reference_date.add_days(365)
  let process = flat_clv_process(
    reference_date,
    @quotes.SimpleQuote::new(Some(100.0)),
  )
  let kernel = @process_core.SquareRootProcess::new(
    0.5,
    1.0,
    1.0,
    x0=(@math.exp(1.0) - 1.0) / 4.0,
  )
  let model = @models.SquareRootCLVModel::new(process, kernel, [maturity], 2)
  let nodes = model.collocationPointsX(maturity)
  // At t = 1 the chi-square parameters are df = 2 and noncentrality = 1.
  // The two-node Jacobi matrix has diagonals 3 and 8 and off-diagonal sqrt(8).
  @testkit.assert_close_fraction(nodes[0], (11.0 - 57.0.sqrt()) / 2.0, 1.0e-12)
  @testkit.assert_close_fraction(nodes[1], (11.0 + 57.0.sqrt()) / 2.0, 1.0e-12)
}
