///|
priv struct InflationNodeHelper {
  base : @termstructures.BootstrapHelperBase
  rate : (&@curvebase.TermStructure, Double) -> Double raise @base.QlError
}

///|
impl @observe.Observable for InflationNodeHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for InflationNodeHelper with fn base(self) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for InflationNodeHelper with fn implied_quote(
  self,
) raise {
  guard self.base.term_structure_ is Some(curve) else {
    @base.ql_fail("missing inflation curve")
  }
  let time = @curvebase.TermStructure::time_from_reference(
    curve,
    self.base.pillar_date_,
  )
  (self.rate)(curve, time)
}

///|
fn inflation_node_helper(
  date : @time.Date,
  quote : @quotes.SimpleQuote,
  rate : (&@curvebase.TermStructure, Double) -> Double raise @base.QlError,
) -> &@termstructures.BootstrapHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(
    ExistingHandle(@quotes.quote_handle(quote)),
  )
  base.set_pillar_date(date)
  base.set_maturity_date(date)
  InflationNodeHelper::{ base, rate, }
}

///|
test "piecewise YoY inflation curve calibrates sorted pillars and refreshes quotes" {
  let reference = @time.Date::new(2021, 2, 1)
  let base_date = @time.Date::new(2021, 1, 1)
  let first = @time.Date::new(2022, 1, 1)
  let second = @time.Date::new(2023, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let first_quote = @quotes.SimpleQuote::new(Some(0.025))
  let second_quote = @quotes.SimpleQuote::new(Some(0.03))
  let rate = fn(structure, time) raise @base.QlError {
    guard @inflation.as_yoy_inflation_term_structure(structure) is Some(curve) else {
      @base.ql_fail("missing YoY inflation curve")
    }
    @inflation.YoYInflationTermStructure::yoy_rate_time(curve, time)
  }
  let curve = @curves.PiecewiseYoYInflationCurve::new(
    reference,
    base_date,
    0.02,
    @time.Monthly,
    day_counter,
    [
      inflation_node_helper(second, second_quote, rate),
      inflation_node_helper(first, first_quote, rate),
    ],
  )
  assert_eq(curve.rates().length(), 0)
  assert_eq(curve.dates(), [base_date, first, second])
  assert_eq(curve.max_date(), second)
  assert_eq(curve.times()[0], day_counter.year_fraction(reference, base_date))
  assert_eq(curve.nodes()[0], (base_date, 0.02))
  @testkit.assert_close_fraction(curve.data()[1], 0.025, 1.0e-10)
  @testkit.assert_close_fraction(
    @inflation.YoYInflationTermStructure::yoy_rate(curve, second),
    0.03,
    1.0e-10,
  )
  second_quote.set_value(0.034)
  @testkit.assert_close_fraction(curve.nodes()[2].1, 0.034, 1.0e-10)
}
