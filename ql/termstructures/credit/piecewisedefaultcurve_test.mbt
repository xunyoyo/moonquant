///|
struct SurvivalQuoteHelper {
  base : @termstructures.BootstrapHelperBase
  date : @time.Date
}

///|
impl @observe.Observable for SurvivalQuoteHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for SurvivalQuoteHelper with fn base(self) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for SurvivalQuoteHelper with fn implied_quote(
  self,
) raise @base.QlError {
  guard self.base.term_structure_ is Some(structure) else {
    @base.ql_fail("helper has no term structure")
  }
  guard @credit.as_default_probability_term_structure(structure) is Some(curve) else {
    @base.ql_fail("helper needs a default-probability term structure")
  }
  @credit.DefaultProbabilityTermStructure::survival_probability(
    curve,
    self.date,
  )
}

///|
fn survival_quote_helper(
  date : @time.Date,
  latest : @time.Date,
  quote : @observe.Handle[&@quotes.Quote],
) -> &@termstructures.BootstrapHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(ExistingHandle(quote))
  base.set_earliest_date(date)
  base.set_maturity_date(date)
  base.set_pillar_date(date)
  base.set_latest_relevant_date(latest)
  SurvivalQuoteHelper::{ base, date, }
}

///|
test "piecewise credit curve reprices helpers and recalibrates after quote changes" {
  let start = @time.Date::new(2025, 1, 2)
  let first = @time.Date::new(2026, 1, 2)
  let last = @time.Date::new(2027, 1, 2)
  let latest = last.add_days(1)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let interpolator = @piecewise.StandardBootstrapInterpolator::Linear
  let families : Array[@credit.DefaultCurveTraits] = [
    SurvivalProbability,
    HazardRate,
    DefaultDensity,
  ]
  for traits in families {
    let first_quote = @quotes.SimpleQuote::new(Some(0.95))
    let first_helper = survival_quote_helper(
      first,
      first,
      @quotes.quote_handle(first_quote),
    )
    let last_helper = survival_quote_helper(
      last,
      latest,
      @quotes.make_quote_handle(0.87),
    )
    let curve = @credit.PiecewiseDefaultCurve::new(
      start,
      [last_helper, first_helper],
      dc,
      traits~,
      interpolator~,
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
    assert_eq(curve.max_date(), latest)
    assert_eq(@curvebase.TermStructure::max_date(curve), latest)
    assert_eq(curve.dates(), [start, first, last])
    assert_eq(curve.times(), [0.0, 1.0, 2.0])
    let data = curve.data()
    assert_eq(curve.nodes(), [
      (start, data[0]),
      (first, data[1]),
      (last, data[2]),
    ])
    data[1] = -1.0
    assert_true(curve.data()[1] > 0.0)
    @testkit.assert_close_fraction(first_helper.implied_quote(), 0.95, 1.0e-11)
    @testkit.assert_close_fraction(last_helper.implied_quote(), 0.87, 1.0e-11)
    let erased : &@curvebase.TermStructure = curve
    guard @credit.as_default_probability_term_structure(erased)
      is Some(recovered)
    @curvebase.TermStructure::enable_extrapolation(recovered)
    assert_true(@curvebase.TermStructure::allows_extrapolation(curve))
    first_quote.set_value(0.94)
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
    @testkit.assert_close_fraction(first_helper.implied_quote(), 0.94, 1.0e-11)
    @testkit.assert_close_fraction(last_helper.implied_quote(), 0.87, 1.0e-11)
    @credit.DefaultProbabilityTermStructure::update(curve)
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
  }
}

///|
test "moving piecewise curve refreshes its pillars after a settings change" {
  @observe.with_saved_settings(fn() raise {
    let start = @time.Date::new(2025, 1, 1)
    let first = @time.Date::new(2026, 1, 2)
    let last = @time.Date::new(2027, 1, 2)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let first_helper = survival_quote_helper(
      first,
      first,
      @quotes.make_quote_handle(0.95),
    )
    let last_helper = survival_quote_helper(
      last,
      last,
      @quotes.make_quote_handle(0.90),
    )
    @observe.Settings::set(evaluation_date=Some(start))
    let curve = @credit.PiecewiseDefaultCurve::new_with_settlement_days(
      1,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [first_helper, last_helper],
      dc,
      traits=HazardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
      bootstrap=@piecewise.IterativeBootstrap::new(),
    )
    assert_eq(curve.dates(), [start.add_days(1), first, last])
    @observe.Settings::set(evaluation_date=Some(first))
    assert_eq(curve.dates(), [first.add_days(1), last])
    @testkit.assert_close_fraction(last_helper.implied_quote(), 0.90, 1.0e-11)
  })
}

///|
test "curves sharing explicit bootstrap settings calibrate independently" {
  @observe.with_saved_settings(fn() raise {
    let start = @time.Date::new(2025, 1, 2)
    let first = @time.Date::new(2026, 1, 2)
    let second = @time.Date::new(2026, 7, 2)
    let last = @time.Date::new(2027, 1, 2)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let interpolator = @piecewise.StandardBootstrapInterpolator::Linear
    @observe.Settings::set(evaluation_date=Some(start))
    for
      (moving_a, moving_b) in [
        (false, false),
        (true, true),
        (false, true),
        (true, false),
      ] {
      let bootstrap = @piecewise.IterativeBootstrap::new(accuracy=1.0e-13)
      let make_curve = fn(moving, helpers) raise @base.QlError {
        if moving {
          @credit.PiecewiseDefaultCurve::new_with_settlement_days(
            1,
            calendar,
            helpers,
            dc,
            traits=SurvivalProbability,
            interpolator~,
            bootstrap~,
          )
        } else {
          @credit.PiecewiseDefaultCurve::new(
            start,
            helpers,
            dc,
            traits=SurvivalProbability,
            interpolator~,
            bootstrap~,
          )
        }
      }
      let quote_a = @quotes.SimpleQuote::new(Some(0.95))
      let helper_a = survival_quote_helper(
        first,
        first,
        @quotes.quote_handle(quote_a),
      )
      let helper_b = survival_quote_helper(
        second,
        second,
        @quotes.make_quote_handle(0.96),
      )
      let last_helper_b = survival_quote_helper(
        last,
        last,
        @quotes.make_quote_handle(0.90),
      )
      let a = make_curve(moving_a, [helper_a])
      let b = make_curve(moving_b, [helper_b, last_helper_b])
      let reference_a = if moving_a { start.add_days(1) } else { start }
      let reference_b = if moving_b { start.add_days(1) } else { start }
      assert_eq(a.dates(), [reference_a, first])
      assert_false(@observe.LazyObjectBehavior::is_calculated(b))
      assert_eq(b.dates(), [reference_b, second, last])
      @testkit.assert_close_fraction(a.data()[1], 0.95, 1.0e-11)
      @testkit.assert_close_fraction(b.data()[2], 0.90, 1.0e-11)

      quote_a.set_value(0.94)
      assert_false(@observe.LazyObjectBehavior::is_calculated(a))
      assert_true(@observe.LazyObjectBehavior::is_calculated(b))
      @testkit.assert_close_fraction(a.data()[1], 0.94, 1.0e-11)
      @testkit.assert_close_fraction(b.data()[2], 0.90, 1.0e-11)
    }
  })
}

///|
test "piecewise curve propagates checked guess errors and retries after a jump quote changes" {
  let start = @time.Date::new(2025, 1, 2)
  let first = @time.Date::new(2026, 1, 2)
  let last = @time.Date::new(2027, 1, 2)
  let jump = @quotes.SimpleQuote::new(Some(1.1))
  let first_helper = survival_quote_helper(
    first,
    first,
    @quotes.make_quote_handle(0.95),
  )
  let last_helper = survival_quote_helper(
    last,
    last,
    @quotes.make_quote_handle(0.85),
  )
  let curve = @credit.PiecewiseDefaultCurve::new(
    start,
    [first_helper, last_helper],
    @daycounters.Actual365Fixed::new().to_day_counter(),
    traits=SurvivalProbability,
    interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
    jumps=[@quotes.quote_handle(jump)],
    jump_dates=[first],
  )
  let result = Ok(curve.data()) catch { error => Err(error) }
  guard result is Err(@base.QlError::Requirement(message))
  assert_true(message.has_prefix("invalid 1st jump value"))
  jump.set_value(0.98)
  assert_eq(curve.max_date(), last)
  @testkit.assert_close_fraction(last_helper.implied_quote(), 0.85, 1.0e-11)
}

///|
struct UnrelatedCreditTestCurve(@curvebase.TermStructureBase)

///|
impl @observe.Observable for UnrelatedCreditTestCurve with fn node(self) {
  self.0.node
}

///|
impl @curvebase.TermStructure for UnrelatedCreditTestCurve with fn base(self) {
  self.0
}

///|
impl @curvebase.TermStructure for UnrelatedCreditTestCurve with fn max_date(_) {
  @time.Date::max_date()
}

///|
test "credit term structure recovery dispatches all three interpolated curves" {
  let dates = [@time.Date::new(2025, 1, 2), @time.Date::new(2026, 1, 2)]
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let structures : Array[&@curvebase.TermStructure] = []
  structures.push(
    @credit.InterpolatedSurvivalProbabilityCurve::new(dates, [1.0, 0.95], dc),
  )
  structures.push(
    @credit.InterpolatedHazardRateCurve::new(dates, [0.04, 0.04], dc),
  )
  structures.push(
    @credit.InterpolatedDefaultDensityCurve::new(dates, [0.03, 0.03], dc),
  )
  let unrelated = UnrelatedCreditTestCurve(
    @curvebase.TermStructureBase::with_reference_date(dates[0], day_counter=dc),
  )
  for structure in structures {
    guard @credit.as_default_probability_term_structure(structure)
      is Some(recovered)
    @curvebase.TermStructure::enable_extrapolation(recovered)
    assert_true(@curvebase.TermStructure::allows_extrapolation(structure))
    assert_true(
      @credit.as_default_probability_term_structure(unrelated) is None,
    )
    guard @credit.as_default_probability_term_structure(structure)
      is Some(recovered_again)
    @curvebase.TermStructure::disable_extrapolation(recovered_again)
    assert_false(@curvebase.TermStructure::allows_extrapolation(structure))
  }
}
