///|
priv struct TestYoYInflationCurve {
  state : @inflation_term.InflationTermStructureBase
  last_date : @time.Date
  rate : Double
}

///|
impl @observe.Observable for TestYoYInflationCurve with fn node(self) {
  self.state.term_structure().node
}

///|
impl @curvebase.TermStructure for TestYoYInflationCurve with fn base(self) {
  self.state.term_structure()
}

///|
impl @curvebase.TermStructure for TestYoYInflationCurve with fn max_date(self) {
  self.last_date
}

///|
impl @inflation_term.InflationTermStructure for TestYoYInflationCurve with fn inflation_base(
  self,
) {
  self.state
}

///|
impl @inflation_term.YoYInflationTermStructure for TestYoYInflationCurve with fn yoy_rate_impl(
  self,
  _,
) {
  self.rate
}

///|
fn constant_yoy_volatility(
  volatility : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface] raise @base.QlError {
  let implementation : &@time.CalendarImpl? = Some(@time.NullCalendar::new())
  let calendar = @time.Calendar::new(implementation~)
  let surface = @inflation_vol.ConstantYoYOptionletVolatility::new(
    volatility,
    0,
    calendar,
    @time.Unadjusted,
    day_counter,
    @time.Period::new(0, @time.Days),
    @time.Monthly,
    false,
  )
  let handle : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  handle.link_to(Some(surface))
  handle
}

///|
test "YoY cap, floor, and collar price fixed and future optionlets" {
  @observe.with_saved_settings(() => {
    let settlement = @time.Date::new(2025, 1, 1)
    let future = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_lag = @time.Period::new(0, @time.Days)
    let curve = TestYoYInflationCurve::{
      state: @inflation_term.InflationTermStructureBase::with_reference_date(
        settlement,
        settlement,
        @time.Monthly,
        day_counter~,
        base_rate=0.03,
      ),
      last_date: future,
      rate: 0.03,
    }
    let forwarding : @observe.Handle[&@inflation_term.YoYInflationTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    forwarding.link_to(Some(curve))
    let index = @inflation_term.YoYInflationIndex::new(
      "YoY engine test",
      @indexes.EURegion,
      false,
      @time.Monthly,
      zero_lag,
      @currencies.eur_currency(),
      term_structure=forwarding,
    )
    let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    discounting.link_to(
      Some(@yield.FlatForward::with_rate(settlement, 0.0, day_counter)),
    )
    let volatility = constant_yoy_volatility(0.02, day_counter)
    let black = @inflation.YoYInflationBlackCapFloorEngine::new(
      index, volatility, discounting,
    )
    let displaced = @inflation.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      index, volatility, discounting,
    )
    let normal = @inflation.YoYInflationBachelierCapFloorEngine::new(
      index, volatility, discounting,
    )
    let previous = @time.Date::new(2024, 1, 1)
    let coupon = (payment, start, end) => {
      @inflation_cashflows.YoYInflationCouponBase::new(
        payment,
        100.0,
        start,
        end,
        0,
        index,
        zero_lag,
        @inflation_term.AsIndex,
        day_counter,
        gearing=2.0,
        spread=0.01,
      )
    }
    let leg : Array[&@core.CashFlow] = [
      coupon(settlement, previous, settlement),
      coupon(settlement.add_days(1), settlement.sub_days(365), settlement),
      coupon(future, settlement, future),
    ]
    let cap = @rates_options.YoYInflationCap::new(leg, [0.05])
    let floor = @rates_options.YoYInflationFloor::new(leg, [0.09])
    let collar = @rates_options.YoYInflationCollar::new(leg, [0.05], [0.09])
    cap.set_pricing_engine(black)
    floor.set_pricing_engine(displaced)
    collar.set_pricing_engine(normal)
    let black_call = @formulas.black_formula(
      @valuation.Call,
      0.02,
      0.03,
      0.02,
      discount=200.0,
    )
    let displaced_put = @formulas.black_formula(
      @valuation.Put,
      1.04,
      1.03,
      0.02,
      discount=200.0,
    )
    let normal_call = @formulas.bachelier_black_formula(
      @valuation.Call,
      0.02,
      0.03,
      0.02,
      discount=200.0,
    )
    let normal_put = @formulas.bachelier_black_formula(
      @valuation.Put,
      0.04,
      0.03,
      0.02,
      discount=200.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(cap),
      2.0 + black_call,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(floor),
      2.0 + displaced_put,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(collar),
      normal_call - normal_put,
      atol=1.0e-12,
      rtol=0.0,
    )
    let cap_results = @valuation.Instrument::additional_results(cap)
    guard cap_results.get("optionletsPrice") is Some(Vector(prices))
    guard cap_results.get("optionletsAtmForward") is Some(Vector(forwards))
    guard cap_results.get("optionletsStdDev") is Some(Vector(std_devs))
    assert_eq(prices.length(), 3)
    assert_eq(prices[0], 0.0)
    @testkit.assert_golden(prices[1], 2.0, atol=1.0e-12, rtol=0.0)
    assert_eq(forwards, [0.0, 0.03, 0.03])
    assert_eq(std_devs, [0.0, 0.0, 0.02])
    assert_true(
      @valuation.Instrument::additional_results(collar).get("optionletsStdDev")
      is None,
    )

    let replacement = constant_yoy_volatility(0.2, day_counter)
    let engine : &@inflation.YoYInflationCapFloorEngine = black
    let engine_node = @observe.Observable::node(engine)
    let revision = engine_node.verify()
    engine.setVolatility(replacement)
    assert_true(engine_node.verify() > revision)
    assert_true(
      physical_equal(
        @observe.Observable::node(engine.volatility()),
        @observe.Observable::node(replacement),
      ),
    )
    let new_call = @formulas.black_formula(
      @valuation.Call,
      0.02,
      0.03,
      0.2,
      discount=200.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(cap),
      2.0 + new_call,
      atol=1.0e-12,
      rtol=0.0,
    )
    let revision = engine_node.verify()
    @observe.Observable::node(volatility).touch()
    assert_eq(engine_node.verify(), revision)
    @observe.Observable::node(replacement).touch()
    assert_true(engine_node.verify() > revision)
  })
}
