///|
fn flat_clv_process(
  reference_date : @time.Date,
  spot : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let rates : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  rates.link_to(
    Some(@yield.FlatForward::with_rate(reference_date, 0.0, day_counter)),
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility.link_to(
    Some(
      @equityfx.BlackConstantVol::new(
        reference_date,
        @time.Calendar::new(),
        0.2,
        day_counter,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    rates,
    rates,
    volatility,
  )
}

///|
test "normal CLV maps Gaussian nodes and refreshes the calibration on a quote update" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let one_year = reference_date.add_days(365)
  let two_years = reference_date.add_days(730)
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = flat_clv_process(reference_date, spot)
  let ou = @process_core.OrnsteinUhlenbeckProcess::new(0.0, 1.0, x0=2.0)
  let model = @models.NormalCLVModel::new(process, ou, [one_year, two_years], 2)
  let median = 100.0 * @math.exp(-0.02)
  @testkit.assert_close_fraction(model.cdf(one_year, median), 0.5, 1.0e-10)
  @testkit.assert_close_fraction(model.invCDF(one_year, 0.5), median, 1.0e-10)
  let points = model.collocationPointsX(one_year)
  let ordinates = model.collocationPointsY(one_year)
  let old_mapping = model.g()
  for i, z in [1.0, -1.0] {
    let expected = 100.0 * @math.exp(-0.02 + 0.2 * z)
    @testkit.assert_close_fraction(points[i], 2.0 + z, 1.0e-12)
    @testkit.assert_close_fraction(ordinates[i], expected, 1.0e-10)
  }
  let midpoint_value = 0.5 * (ordinates[0] + ordinates[1])
  @testkit.assert_close_fraction(old_mapping(1.0, 2.0), midpoint_value, 1.0e-10)
  spot.set_value(120.0)
  let new_mapping = model.g()
  @testkit.assert_close_fraction(
    new_mapping(1.0, 2.0),
    1.2 * midpoint_value,
    1.0e-10,
  )
  @testkit.assert_close_fraction(old_mapping(1.0, 2.0), midpoint_value, 1.0e-10)
}

///|
test "normal CLV retains NaN at both nodes of the descending two-point grid" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let one_year = reference_date.add_days(365)
  let two_years = reference_date.add_days(730)
  let process = flat_clv_process(
    reference_date,
    @quotes.SimpleQuote::new(Some(100.0)),
  )
  let ou = @process_core.OrnsteinUhlenbeckProcess::new(0.0, 1.0)
  let model = @models.NormalCLVModel::new(process, ou, [one_year, two_years], 2)
  let points = model.collocationPointsX(one_year)
  let mapping = model.g()
  assert_true(points[1] < points[0])
  assert_true(mapping(1.0, points[1]).is_nan())
  assert_true(mapping(1.0, points[0]).is_nan())
}
