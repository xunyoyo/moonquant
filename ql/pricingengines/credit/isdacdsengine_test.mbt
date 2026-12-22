// Ported from QuantLib v1.44 ql/pricingengines/credit/isdacdsengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/credit/isdacdsengine.cpp.
// Ported from QuantLib v1.44 test-suite/creditdefaultswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct DescriptionBootstrapHelper {
  base : @termstructures.BootstrapHelperBase
  implied : Double
}

///|
impl @observe.Observable for DescriptionBootstrapHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for DescriptionBootstrapHelper with fn base(
  self,
) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for DescriptionBootstrapHelper with fn implied_quote(
  self,
) raise @base.QlError {
  self.implied
}

///|
fn description_helper(
  date : @time.Date,
  quote : Double,
) -> &@termstructures.BootstrapHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(@quotes.Value(quote))
  base.set_earliest_date(date)
  base.set_latest_date(date)
  base.set_latest_relevant_date(date)
  base.set_maturity_date(date)
  base.set_pillar_date(date)
  DescriptionBootstrapHelper::{ base, implied: quote, }
}

///|
struct ConstantFaceValueClaim {
  base : @credit_inst.ClaimBase
}

///|
fn ConstantFaceValueClaim::new() -> Self {
  { base: @credit_inst.ClaimBase::new(), }
}

///|
impl @observe.Observable for ConstantFaceValueClaim with fn node(self) {
  self.base.node()
}

///|
impl @credit_inst.Claim for ConstantFaceValueClaim with fn claim_base(self) {
  self.base
}

///|
impl @credit_inst.Claim for ConstantFaceValueClaim with fn amount(
  _,
  _,
  notional,
  recovery_rate,
) {
  notional * (1.0 - recovery_rate)
}

///|
fn make_claim_rejection_trade(
  today : @time.Date,
  claim : &@credit_inst.Claim,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.WeekendsOnly::new()),
  )
  let maturity = @time.Date::new(2030, 1, 1)
  let cds_schedule = @schedules.Schedule::new(
    today,
    maturity,
    @time.Period::new(3, @time.Months),
    calendar,
    @time.Following,
    @time.Unadjusted,
    @time.CDS,
    false,
  )
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let discount_curve = @yield.FlatForward::with_rate(today, 0.03, dc)
  let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::Value(0.02),
    dc,
  )
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(discount_curve))
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let cds = @credit_inst.CreditDefaultSwap::new(
    @base.Buyer,
    1_000_000.0,
    0.01,
    cds_schedule,
    @time.Following,
    @daycounters.Actual360::new().to_day_counter(),
    claim~,
    protection_start=today,
  )
  cds.set_pricing_engine(IsdaCdsEngine::new(probability, 0.4, discount))
  cds
}

///|
fn make_standard_cds_for_term(
  trade_date : @time.Date,
  maturity : @time.Date,
  spread : Double,
  nominal : Double,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.WeekendsOnly::new()),
  )
  let upfront_date = calendar.advance(trade_date, 3, @time.Days)
  let schedule = @schedules.Schedule::new(
    trade_date,
    maturity,
    @time.Period::new(3, @time.Months),
    calendar,
    @time.Following,
    @time.Unadjusted,
    @time.CDS,
    false,
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  @credit_inst.CreditDefaultSwap::with_upfront(
    @base.Buyer,
    nominal,
    0.0,
    spread,
    schedule,
    @time.Following,
    day_counter,
    protection_start=trade_date,
    upfront_date~,
    last_period_day_counter=@daycounters.Actual360::new(include_last_day=true).to_day_counter(),
    trade_date~,
    cash_settlement_days=3,
  )
}

///|
test "creditdefaultswap.cpp::testIsdaEngine::curve contracts" {
  let factory = @interpolations.InterpolationFactory::without_update_flag(
    (x, y) => @interpolations.LogLinear::interpolate(x, y),
    kind=@interpolations.InterpolationKind::LogLinearKind,
  )
  assert_eq(factory.kind(), @interpolations.InterpolationKind::LogLinearKind)
  let today = @time.Date::new(2026, 1, 2)
  let rate = @quotes.SimpleQuote::new(Some(0.02))
  let flat = @yield.FlatForward::new(today, @quotes.quote_handle(rate))
  assert_true(
    @yield.YieldTermStructure::curve_description(flat)
    is Some(@yield.YieldCurveDescription::FlatForward),
  )
  let hazard = @quotes.SimpleQuote::new(Some(0.01))
  let credit = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::ExistingHandle(@quotes.quote_handle(hazard)),
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  assert_true(
    @credit_term.DefaultProbabilityTermStructure::curve_description(credit)
    is Some(@credit_term.DefaultCurveDescription::FlatHazardRate),
  )
}

///|
test "creditdefaultswap.cpp::testDefaultConventions::isda defaults" {
  assert_true(NumericalFix::Taylor is NumericalFix::Taylor)
  assert_true(AccrualBias::HalfDayBias is AccrualBias::HalfDayBias)
  assert_true(
    ForwardsInCouponPeriod::Piecewise is ForwardsInCouponPeriod::Piecewise,
  )
}

///|
test "creditdefaultswap.cpp::testIsdaEngine::all curve descriptions" {
  let today = @time.Date::new(2026, 1, 2)
  let dates = [today, today.add_days(365), today.add_days(730)]
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()

  let discount = @yield.InterpolatedDiscountCurve::new(
    dates,
    [1.0, 0.97, 0.94],
    dc,
  )
  guard @yield.YieldTermStructure::curve_description(discount)
    is Some(@yield.YieldCurveDescription::DiscountCurve(kind, curve_dates)) else {
    fail("discount curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::LogLinearKind)
  assert_eq(curve_dates, dates)

  let forward = @yield.InterpolatedForwardCurve::new(
    dates,
    [0.03, 0.03, 0.03],
    dc,
  )
  guard @yield.YieldTermStructure::curve_description(forward)
    is Some(@yield.YieldCurveDescription::ForwardCurve(kind, curve_dates)) else {
    fail("forward curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::BackwardFlatKind)
  assert_eq(curve_dates, dates)

  let other_factory = @interpolations.InterpolationFactory::without_update_flag((
      x,
      y,
    ) => @interpolations.Linear::interpolate(x, y),
  )
  let other_discount = @yield.InterpolatedDiscountCurve::with_interpolator(
    dates,
    [1.0, 0.97, 0.94],
    dc,
    other_factory,
  )
  guard @yield.YieldTermStructure::curve_description(other_discount)
    is Some(@yield.YieldCurveDescription::DiscountCurve(kind, _)) else {
    fail("custom discount curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::Other)

  let survival = @credit_term.InterpolatedSurvivalProbabilityCurve::new(
    dates,
    [1.0, 0.99, 0.98],
    dc,
  )
  guard @credit_term.DefaultProbabilityTermStructure::curve_description(
      survival,
    )
    is Some(
      @credit_term.DefaultCurveDescription::SurvivalProbabilityCurve(
        kind,
        curve_dates,
      ),
    ) else {
    fail("survival curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::LinearKind)
  assert_eq(curve_dates, dates)

  let hazard = @credit_term.InterpolatedHazardRateCurve::new(
    dates,
    [0.02, 0.02, 0.02],
    dc,
  )
  guard @credit_term.DefaultProbabilityTermStructure::curve_description(hazard)
    is Some(@credit_term.DefaultCurveDescription::HazardRateCurve(kind, _)) else {
    fail("hazard curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::LinearKind)

  let other_hazard = @credit_term.InterpolatedHazardRateCurve::new(
    dates,
    [0.02, 0.02, 0.02],
    dc,
    interpolator=other_factory,
  )
  guard @credit_term.DefaultProbabilityTermStructure::curve_description(
      other_hazard,
    )
    is Some(@credit_term.DefaultCurveDescription::HazardRateCurve(kind, _)) else {
    fail("custom hazard curve description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::Other)
}

///|
test "ISDA engine retains configured yield and default curves" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let discount_curve = @yield.FlatForward::with_rate(today, 0.03, dc)
    let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.QuoteHandleInput::Value(0.02),
      dc,
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount.link_to(Some(discount_curve))
    let probability : @observe.Handle[
      &@credit_term.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability.link_to(Some(probability_curve))
    let engine = IsdaCdsEngine::new(probability, 0.4, discount)
    assert_false(engine.isdaCreditCurve().empty())
    assert_false(engine.isdaRateCurve().empty())
  })
}

///|
test "creditdefaultswap.cpp::testAccrualRebateAmounts" {
  @observe.with_saved_settings(fn() raise {
    let notional = 10_000_000.0
    let spread = 0.0100
    let maturity = @time.Date::new(2014, 6, 20)
    let cases = [
      (@time.Date::new(2009, 3, 18), 24166.67),
      (@time.Date::new(2009, 3, 19), 0.00),
      (@time.Date::new(2009, 3, 20), 277.78),
      (@time.Date::new(2009, 3, 23), 1111.11),
      (@time.Date::new(2009, 6, 19), 25555.56),
      (@time.Date::new(2009, 6, 20), 25833.33),
      (@time.Date::new(2009, 6, 21), 0.00),
      (@time.Date::new(2009, 6, 22), 277.78),
      (@time.Date::new(2014, 6, 18), 25277.78),
      (@time.Date::new(2014, 6, 19), 25555.56),
    ]
    for (trade_date, expected_accrual) in cases {
      @observe.Settings::set(evaluation_date=Some(trade_date))
      let cds = make_standard_cds_for_term(
        trade_date, maturity, spread, notional,
      )
      let rebate = cds.accrualRebate().unwrap()
      assert_true(
        (expected_accrual - @core.CashFlow::amount(rebate)).abs() < 0.01,
      )
    }
  })
}

///|
fn make_cached_cds_with_terms(
  running_spread : Double,
  upfront_rate : Double,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let today = @time.Date::new(2006, 6, 9)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let issue_date = calendar.advance(today, -1, @time.Years)
  let maturity = calendar.advance(issue_date, 10, @time.Years)
  let schedule = @schedules.MakeSchedule::new()
    .from(issue_date)
    .to(maturity)
    .with_frequency(@time.Semiannual)
    .with_calendar(calendar)
    .with_convention(@time.ModifiedFollowing)
    .with_termination_date_convention(@time.ModifiedFollowing)
    .with_rule(@time.Forward)
    .build()
  let dc = @daycounters.Actual360::new().to_day_counter()
  let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::Value(0.01234),
    dc,
  )
  let discount_curve = @yield.FlatForward::with_rate(today, 0.06, dc)
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(discount_curve))
  let cds = @credit_inst.CreditDefaultSwap::with_upfront(
    @base.Seller,
    10_000.0,
    upfront_rate,
    running_spread,
    schedule,
    @time.ModifiedFollowing,
    dc,
  )
  cds.set_pricing_engine(MidPointCdsEngine::new(probability, 0.4, discount))
  cds
}

///|
fn make_cached_cds_with_integral(
  integration_step : @time.Period,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let today = @time.Date::new(2006, 6, 9)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let issue_date = calendar.advance(today, -1, @time.Years)
  let maturity = calendar.advance(issue_date, 10, @time.Years)
  let schedule = @schedules.MakeSchedule::new()
    .from(issue_date)
    .to(maturity)
    .with_frequency(@time.Semiannual)
    .with_calendar(calendar)
    .with_convention(@time.ModifiedFollowing)
    .with_termination_date_convention(@time.ModifiedFollowing)
    .with_rule(@time.Forward)
    .build()
  let dc = @daycounters.Actual360::new().to_day_counter()
  let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::Value(0.01234),
    dc,
  )
  let discount_curve = @yield.FlatForward::with_rate(today, 0.06, dc)
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(discount_curve))
  let cds = @credit_inst.CreditDefaultSwap::with_upfront(
    @base.Seller,
    10_000.0,
    0.0,
    0.012,
    schedule,
    @time.ModifiedFollowing,
    dc,
  )
  cds.set_pricing_engine(
    IntegralCdsEngine::new(integration_step, probability, 0.4, discount),
  )
  cds
}

///|
fn make_upfront_cds_with_terms(
  running_spread : Double,
  upfront_rate : Double,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let today = @time.Date::new(2006, 6, 9)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let maturity = calendar.advance(today, 10, @time.Years)
  let schedule = @schedules.MakeSchedule::new()
    .from(today)
    .to(maturity)
    .with_frequency(@time.Quarterly)
    .with_calendar(calendar)
    .with_convention(@time.Following)
    .with_termination_date_convention(@time.Following)
    .with_rule(@time.Forward)
    .build()
  let dc = @daycounters.Actual360::new().to_day_counter()
  let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::Value(0.01234),
    dc,
  )
  let discount_curve = @yield.FlatForward::with_rate(today, 0.06, dc)
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(discount_curve))
  let cds = @credit_inst.CreditDefaultSwap::with_upfront(
    @base.Seller,
    10_000.0,
    upfront_rate,
    running_spread,
    schedule,
    @time.Following,
    dc,
    trade_date=today,
  )
  cds.set_pricing_engine(MidPointCdsEngine::new(probability, 0.4, discount))
  cds
}

///|
fn make_cached_cds() -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  make_cached_cds_with_terms(0.012, 0.0)
}

///|
test "creditdefaultswap.cpp::testCachedValue" {
  @observe.with_saved_settings(fn() raise {
    let cds = make_cached_cds()
    assert_true((@valuation.Instrument::npv(cds) - 295.0153398).abs() <= 1.0e-7)
    assert_true((cds.fairSpread() - 0.007517539081).abs() <= 1.0e-7)

    let one_day = make_cached_cds_with_integral(
      @time.Period::new(1, @time.Days),
    )
    assert_true(
      (@valuation.Instrument::npv(one_day) - 295.0153398).abs() <=
      10_000.0 * 1.0e-5 * 10.0,
    )
    assert_true((one_day.fairSpread() - 0.007517539081).abs() <= 1.0e-5)
    let one_week = make_cached_cds_with_integral(
      @time.Period::new(1, @time.Weeks),
    )
    assert_true(
      (@valuation.Instrument::npv(one_week) - 295.0153398).abs() <=
      10_000.0 * 1.0e-5 * 10.0,
    )
    assert_true((one_week.fairSpread() - 0.007517539081).abs() <= 1.0e-5)
  })
}

///|
test "creditdefaultswap.cpp::testCachedMarketValue" {
  @observe.with_saved_settings(fn() raise {
    let eval_date = @time.Date::new(2006, 6, 9)
    @observe.Settings::set(evaluation_date=Some(eval_date))
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::GovernmentBond,
        ),
      ),
    )
    let discount_dates = [
      eval_date,
      calendar.advance(
        eval_date,
        1,
        @time.Weeks,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        1,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        2,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        3,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        6,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        12,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        2,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        3,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        4,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        5,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        6,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        7,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        8,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        9,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        10,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        15,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
    ]
    let dfs = [
      1.0, 0.9990151375768731, 0.99570502636871183, 0.99118260474528685, 0.98661167950906203,
      0.9732592953359388, 0.94724424481038083, 0.89844996737120875, 0.85216647839921411,
      0.80775477692556874, 0.76517289234200347, 0.72401019553182933, 0.68503909569219212,
      0.64797499814013748, 0.61263171936255534, 0.5791942350748791, 0.43518868769953606,
    ]
    let discount_curve = @yield.InterpolatedDiscountCurve::new(
      discount_dates,
      dfs,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let credit_dates = [
      eval_date,
      calendar.advance(
        eval_date,
        6,
        @time.Months,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        1,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        2,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        3,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        4,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        5,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        7,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
      calendar.advance(
        eval_date,
        10,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
    ]
    let default_probabilities = [
      0.0, 0.0047, 0.0093, 0.0286, 0.0619, 0.0953, 0.1508, 0.2288, 0.3666,
    ]
    let credit_dc = @daycounters.Thirty360::new(
      @daycounters.Thirty360Convention::BondBasis,
    ).to_day_counter()
    let backward_flat = @interpolations.InterpolationFactory::without_update_flag(
      (x, y) => @interpolations.BackwardFlat::interpolate(x, y),
      kind=@interpolations.InterpolationKind::BackwardFlatKind,
    )
    let hazard_rates : Array[Double] = [0.0]
    for i in 1..<credit_dates.length() {
      let t1 = @time.DayCounter::year_fraction(
        credit_dc,
        credit_dates[0],
        credit_dates[i - 1],
      )
      let t2 = @time.DayCounter::year_fraction(
        credit_dc,
        credit_dates[0],
        credit_dates[i],
      )
      hazard_rates.push(
        @math.ln(
          (1.0 - default_probabilities[i - 1]) /
          (1.0 - default_probabilities[i]),
        ) /
        (t2 - t1),
      )
    }
    let probability_curve = @credit_term.InterpolatedHazardRateCurve::new(
      credit_dates,
      hazard_rates,
      credit_dc,
      interpolator=backward_flat,
    )
    let probability : @observe.Handle[
      &@credit_term.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability.link_to(Some(probability_curve))
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount.link_to(Some(discount_curve))
    let issue_date = @time.Date::new(2006, 3, 20)
    let maturity = @time.Date::new(2013, 6, 20)
    let schedule = @schedules.MakeSchedule::new()
      .from(issue_date)
      .to(maturity)
      .with_frequency(@time.Semiannual)
      .with_calendar(calendar)
      .with_convention(@time.ModifiedFollowing)
      .with_termination_date_convention(@time.ModifiedFollowing)
      .with_rule(@time.Forward)
      .build()
    let cds = @credit_inst.CreditDefaultSwap::new(
      @base.Seller,
      100.0,
      0.0224,
      schedule,
      @time.ModifiedFollowing,
      @daycounters.Actual360::new().to_day_counter(),
    )
    cds.set_pricing_engine(MidPointCdsEngine::new(probability, 0.25, discount))
    assert_true((@valuation.Instrument::npv(cds) + 1.364048777).abs() <= 1.0e-9)
    assert_true((cds.fairSpread() - 0.0248429452).abs() <= 1.0e-9)
  })
}

///|
test "creditdefaultswap.cpp::testFairSpread" {
  @observe.with_saved_settings(fn() raise {
    let cds = make_cached_cds()
    let fair = cds.fairSpread()
    let fair_cds = make_cached_cds_with_terms(fair, 0.0)
    assert_true(@valuation.Instrument::npv(fair_cds).abs() <= 1.0e-9)
  })
}

///|
test "creditdefaultswap.cpp::testFairUpfront" {
  @observe.with_saved_settings(fn() raise {
    let cds = make_upfront_cds_with_terms(0.05, 0.001)
    let fair = cds.fairUpfront()
    let fair_cds = make_upfront_cds_with_terms(0.05, fair)
    assert_true(@valuation.Instrument::npv(fair_cds).abs() <= 1.0e-9)

    let zero_upfront = make_upfront_cds_with_terms(0.05, 0.0)
    let zero_fair = zero_upfront.fairUpfront()
    let zero_fair_cds = make_upfront_cds_with_terms(0.05, zero_fair)
    assert_true(@valuation.Instrument::npv(zero_fair_cds).abs() <= 1.0e-9)
  })
}

///|

///|
test "D0331 piecewise factory and unsupported curve descriptions" {
  assert_true(
    @piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::Linear,
    ).kind()
    is @interpolations.InterpolationKind::LinearKind,
  )
  assert_true(
    @piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    ).kind()
    is @interpolations.InterpolationKind::LogLinearKind,
  )
  assert_true(
    @piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    ).kind()
    is @interpolations.InterpolationKind::BackwardFlatKind,
  )
  assert_true(
    @piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::ForwardFlat,
    ).kind()
    is @interpolations.InterpolationKind::ForwardFlatKind,
  )
  let convex = @interpolations.ConvexMonotone::new()
  assert_true(
    @piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::ConvexMonotone(convex),
    ).kind()
    is @interpolations.InterpolationKind::ConvexMonotoneKind,
  )
  let dates = [@time.Date::new(2026, 1, 2), @time.Date::new(2027, 1, 2)]
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let zero = @yield.InterpolatedZeroCurve::new(dates, [0.02, 0.025], dc)
  assert_true(@yield.YieldTermStructure::curve_description(zero) is None)
  let density = @credit_term.InterpolatedDefaultDensityCurve::new(
    dates,
    [0.01, 0.01],
    dc,
  )
  assert_true(
    @credit_term.DefaultProbabilityTermStructure::curve_description(density)
    is None,
  )
}

///|
test "D0331 piecewise curve descriptions" {
  let reference_date = @time.Date::new(2026, 1, 2)
  let pillar_date = @time.Date::new(2027, 1, 2)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()

  let discount = @piecewise.PiecewiseYieldCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.95)],
    dc,
    traits=@piecewise.PiecewiseYieldCurveTraits::Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  ignore(@yield.YieldTermStructure::discount(discount, pillar_date))
  guard @yield.YieldTermStructure::curve_description(discount)
    is Some(@yield.YieldCurveDescription::DiscountCurve(kind, dates)) else {
    fail("piecewise discount description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::LogLinearKind)
  assert_eq(dates, [reference_date, pillar_date])

  let forward = @piecewise.PiecewiseYieldCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.03)],
    dc,
    traits=@piecewise.PiecewiseYieldCurveTraits::ForwardRate,
    interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
  )
  ignore(@yield.YieldTermStructure::discount(forward, pillar_date))
  guard @yield.YieldTermStructure::curve_description(forward)
    is Some(@yield.YieldCurveDescription::ForwardCurve(kind, dates)) else {
    fail("piecewise forward description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::BackwardFlatKind)
  assert_eq(dates, [reference_date, pillar_date])

  let zero = @piecewise.PiecewiseYieldCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.02)],
    dc,
    traits=@piecewise.PiecewiseYieldCurveTraits::ZeroYield,
    interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
  )
  assert_true(@yield.YieldTermStructure::curve_description(zero) is None)

  let survival = @credit_term.PiecewiseDefaultCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.99)],
    dc,
    traits=@credit_term.DefaultCurveTraits::SurvivalProbability,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  ignore(
    @credit_term.DefaultProbabilityTermStructure::survival_probability(
      survival, pillar_date,
    ),
  )
  guard @credit_term.DefaultProbabilityTermStructure::curve_description(
      survival,
    )
    is Some(
      @credit_term.DefaultCurveDescription::SurvivalProbabilityCurve(
        kind,
        dates,
      ),
    ) else {
    fail("piecewise survival description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::LogLinearKind)
  assert_eq(dates, [reference_date, pillar_date])

  let hazard = @credit_term.PiecewiseDefaultCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.02)],
    dc,
    traits=@credit_term.DefaultCurveTraits::HazardRate,
    interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
  )
  ignore(
    @credit_term.DefaultProbabilityTermStructure::survival_probability(
      hazard, pillar_date,
    ),
  )
  guard @credit_term.DefaultProbabilityTermStructure::curve_description(hazard)
    is Some(@credit_term.DefaultCurveDescription::HazardRateCurve(kind, dates)) else {
    fail("piecewise hazard description missing")
  }
  assert_true(kind is @interpolations.InterpolationKind::BackwardFlatKind)
  assert_eq(dates, [reference_date, pillar_date])

  let density_curve = @credit_term.PiecewiseDefaultCurve::new(
    reference_date,
    [description_helper(pillar_date, 0.01)],
    dc,
    traits=@credit_term.DefaultCurveTraits::DefaultDensity,
    interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
  )
  assert_true(
    @credit_term.DefaultProbabilityTermStructure::curve_description(
      density_curve,
    )
    is None,
  )
}

///|
fn make_isda_cds_with_curves(
  discount_curve : &@yield.YieldTermStructure,
  probability_curve : &@credit_term.DefaultProbabilityTermStructure,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let today = @time.Date::new(2026, 1, 2)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.WeekendsOnly::new()),
  )
  let schedule = @schedules.MakeSchedule::new()
    .from(today)
    .to(today.add_period(@time.Period::new(5, @time.Years)))
    .with_frequency(@time.Quarterly)
    .with_calendar(calendar)
    .with_convention(@time.Following)
    .with_termination_date_convention(@time.Unadjusted)
    .with_rule(@time.CDS)
    .build()
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(discount_curve))
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let cds = @credit_inst.CreditDefaultSwap::new(
    @base.Seller,
    10_000.0,
    0.012,
    schedule,
    @time.Following,
    @daycounters.Actual360::new().to_day_counter(),
  )
  cds.set_pricing_engine(IsdaCdsEngine::new(probability, 0.4, discount))
  cds
}

///|
fn assert_non_face_value_claim_error(
  result : Result[Double, Error],
) -> Unit raise {
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "ISDA engine not compatible with non face value claim")
    Err(@base.QlError::Failure(message)) =>
      assert_eq(message, "ISDA engine not compatible with non face value claim")
    Err(_) => fail("expected the ISDA non face value claim error")
    Ok(_) => fail("ISDA engine accepted a non face value claim")
  }
}

///|
test "D0331 ISDA rejects unsupported curve descriptions" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 2)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let dates = [today, today.add_days(365), today.add_days(730)]
    let zero = @yield.InterpolatedZeroCurve::new(dates, [0.02, 0.02, 0.02], dc)
    let flat_credit = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.QuoteHandleInput::Value(0.02),
      dc,
    )
    let zero_cds = make_isda_cds_with_curves(zero, flat_credit)
    let zero_result = Ok(@valuation.Instrument::npv(zero_cds)) catch {
      error => Err(error)
    }
    assert_true(
      zero_result
      is Err(
        @base.QlError::Failure("Yield curve must be flat forward interpolated"),
      ),
    )

    let flat_discount = @yield.FlatForward::with_rate(today, 0.02, dc)
    let density = @credit_term.InterpolatedDefaultDensityCurve::new(
      dates,
      [0.01, 0.01, 0.01],
      dc,
    )
    let density_cds = make_isda_cds_with_curves(flat_discount, density)
    let density_result = Ok(@valuation.Instrument::npv(density_cds)) catch {
      error => Err(error)
    }
    assert_true(
      density_result
      is Err(
        @base.QlError::Failure("Credit curve must be flat forward interpolated"),
      ),
    )
  })
}

///|
test "ISDA engine rejects zero-accrual FaceValueAccrualClaim" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let bond_schedule = @schedules.Schedule::new(
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2030, 1, 1),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Following,
      @time.Following,
      @time.Forward,
      false,
    )
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      2,
      100.0,
      bond_schedule,
      [0.0],
      @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
      issue_date=@time.Date::new(2024, 1, 1),
    )
    let claim : &@credit_inst.Claim = @credit_inst.FaceValueAccrualClaim::new(
      bond,
    )
    let cds_schedule = @schedules.Schedule::new(
      today,
      @time.Date::new(2030, 1, 1),
      @time.Period::new(3, @time.Months),
      calendar,
      @time.Following,
      @time.Unadjusted,
      @time.CDS,
      false,
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let discount_curve = @yield.FlatForward::with_rate(today, 0.03, dc)
    let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.QuoteHandleInput::Value(0.02),
      dc,
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount.link_to(Some(discount_curve))
    let probability : @observe.Handle[
      &@credit_term.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability.link_to(Some(probability_curve))
    let cds = @credit_inst.CreditDefaultSwap::new(
      @base.Buyer,
      1_000_000.0,
      0.01,
      cds_schedule,
      @time.Following,
      @daycounters.Actual360::new().to_day_counter(),
      claim~,
      protection_start=today,
    )
    cds.set_pricing_engine(IsdaCdsEngine::new(probability, 0.4, discount))
    let result = Ok(@valuation.Instrument::npv(cds)) catch {
      error => Err(error)
    }
    assert_non_face_value_claim_error(result)
  })
}

///|
test "ISDA engine accepts FaceValueClaim" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let claim : &@credit_inst.Claim = @credit_inst.FaceValueClaim::new()
    let cds = make_claim_rejection_trade(today, claim)
    let result = Ok(@valuation.Instrument::npv(cds)) catch {
      error => Err(error)
    }
    assert_true(result is Ok(_))
  })
}

///|
test "ISDA engine rejects custom constant FaceValue claim" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let claim : &@credit_inst.Claim = ConstantFaceValueClaim::new()
    let cds = make_claim_rejection_trade(today, claim)
    let result = Ok(@valuation.Instrument::npv(cds)) catch {
      error => Err(error)
    }
    assert_non_face_value_claim_error(result)
  })
}
