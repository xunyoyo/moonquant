// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Katiuscia Manzoni
// Copyright (C) 2015 Peter Caspers

///|
priv struct TestStripper {
  state : @optionlet_stripping.OptionletStripperBase
  market_quote : @quotes.SimpleQuote
  mut settlement_reads : Int32
  cached_rows : Array[Array[Double]]
}

///|
fn TestStripper::new(
  state : @optionlet_stripping.OptionletStripperBase,
  market_quote : @quotes.SimpleQuote,
) -> TestStripper {
  { state, market_quote, settlement_reads: 0, cached_rows: [], }
}

///|
impl @optionlet_stripping.OptionletStripper for TestStripper with fn optionlet_stripper_base(
  self,
) {
  self.state
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn stripped_optionlet_base(
  self,
) {
  self.state.stripped_optionlet_base
}

///|
impl @observe.Observable for TestStripper with fn node(self) {
  self.state.stripped_optionlet_base.lazy_base.node()
}

///|
impl @observe.LazyObjectBehavior for TestStripper with fn base(self) {
  self.state.stripped_optionlet_base.lazy_base
}

///|
impl @observe.LazyObjectBehavior for TestStripper with fn perform_calculations(
  self,
) {
  self.state.optionlet_volatilities[0][1] = @quotes.Quote::value(
    self.market_quote,
  )
  self.state.optionlet_strikes[0][0] = 0.015
  self.state.optionlet_volatilities[0][0] += 1.0
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn checked_optionlet_strikes(
  self,
  index,
) {
  let row = @optionlet_stripping.OptionletStripper::optionlet_strikes_checked(
    self, index,
  )
  self.cached_rows.push(row.to_owned())
  row
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn optionlet_volatilities(
  self,
  index,
) {
  @optionlet_stripping.OptionletStripper::optionlet_volatilities_base(
    self, index,
  )
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn optionlet_fixing_dates(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_fixing_dates_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn optionlet_fixing_times(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_fixing_times_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn optionlet_maturities(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_maturities_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn atm_optionlet_rates(
  self,
) {
  @optionlet_stripping.OptionletStripper::atm_optionlet_rates_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn day_counter(
  self,
) {
  @optionlet_stripping.OptionletStripper::day_counter_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn calendar(
  self,
) {
  @optionlet_stripping.OptionletStripper::calendar_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn checked_settlement_days(
  self,
) {
  let days = @optionlet_stripping.OptionletStripper::settlement_days_checked(
    self,
  )
  self.settlement_reads += 1
  days
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn business_day_convention(
  self,
) {
  @optionlet_stripping.OptionletStripper::business_day_convention_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn volatility_type(
  self,
) {
  @optionlet_stripping.OptionletStripper::volatility_type_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn displacement(
  self,
) {
  @optionlet_stripping.OptionletStripper::displacement_base(self)
}

///|
fn stripper_market(
  today : @time.Date,
  surface_reference : @time.Date,
) -> (
  @capfloor_vol.CapFloorTermVolSurface,
  @indexes.IborIndex,
  @indexes.OvernightIndex,
  @observe.Handle[&@yield.YieldTermStructure],
  @quotes.SimpleQuote,
) raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(today, 0.03, day_counter)
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  discount.link_to(Some(curve))
  let quote = @quotes.SimpleQuote::new(Some(0.20))
  let vol = @quotes.quote_handle(quote)
  let surface = @capfloor_vol.CapFloorTermVolSurface::with_reference_date_handles(
    surface_reference,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Years), @time.Period::new(2, @time.Years)],
    [0.01, 0.04],
    [[vol, vol], [vol, vol]],
    day_counter~,
  )
  let ibor = @indexes.IborIndex::new(
    "Stripper Ibor",
    @time.Period::new(6, @time.Months),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    false,
    day_counter,
    forwarding=discount,
  )
  let overnight = @indexes.OvernightIndex::new(
    "Stripper Overnight",
    0,
    @currencies.eur_currency(),
    calendar,
    day_counter,
    forwarding=discount,
  )
  (surface, ibor, overnight, discount, quote)
}

///|
fn assert_stripper_error(
  expected : String,
  action : () -> Unit raise,
) -> Unit raise {
  action() catch {
    @base.QlError::_ as error => {
      assert_eq(error.message(), expected)
      return
    }
    error => raise error
  }
  fail("expected a QuantLib error")
}

///|
test "stripper buffers calculate through the parent interface and track dependencies" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let (surface, ibor, _, discount, quote) = stripper_market(today, today)
    let state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      ibor,
      discount~,
    )
    let stripper = TestStripper::new(state, quote)
    let source : &@optionlet_stripping.StrippedOptionletBase = stripper
    let tenors = @optionlet_stripping.OptionletStripper::optionlet_fixing_tenors(
      stripper,
    )
    assert_eq(source.optionlet_maturities(), 3)
    assert_eq(tenors[0].length(), 6)
    assert_eq(state.cap_floor_lengths()[2].length(), 24)
    tenors[0].mul_assign(2)
    assert_eq(
      @optionlet_stripping.OptionletStripper::optionlet_fixing_tenors(stripper)[0].length(),
      6,
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(source))

    assert_eq(source.optionlet_strikes(0)[0], 0.015)
    assert_eq(source.optionlet_strikes(1)[0], 0.01)
    assert_eq(source.optionlet_volatilities(0)[0], 1.0)
    assert_eq(source.optionlet_volatilities(1)[0], 0.0)
    assert_stripper_error(
      "index (-1) must be less than optionletStrikes size (3)",
      () => {
        ignore(
          @optionlet_stripping.OptionletStripper::optionlet_strikes_checked(
            stripper, -1,
          ),
        )
      },
    )
    assert_stripper_error(
      "index (3) must be less than optionletVolatilities size (3)",
      () => ignore(source.optionlet_volatilities(3)),
    )
    assert_stripper_error("settlement days not provided for this instance", () => {
      ignore(
        @optionlet_stripping.OptionletStripper::settlement_days_checked(
          stripper,
        ),
      )
    })

    quote.set_value(0.21)
    assert_eq(source.optionlet_volatilities(0)[0], 2.0)
    @curvebase.Index::update(ibor)
    assert_eq(source.optionlet_volatilities(0)[0], 3.0)
    discount.reset()
    assert_eq(source.optionlet_volatilities(0)[0], 4.0)
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    assert_eq(source.optionlet_volatilities(0)[0], 5.0)
  })
}

///|
fn assert_stripper_cap(
  state : @optionlet_stripping.OptionletStripperBase,
  leg : @cashflows.Leg,
  quote : @observe.Handle[&@quotes.Quote],
  reference_date : @time.Date,
  input_volatility : Double,
) -> Unit raise {
  let cap = @capfloor_engine.CapFloor::with_strikes(@capfloor_engine.Cap, leg, [
    0.03,
  ])
  let engine = state.make_cap_floor_pricing_engine_with_quote(
    state.discount,
    quote,
  )
  cap.set_pricing_engine(engine)
  assert_true(@valuation.Instrument::npv(cap) > 0.0)
  guard @valuation.Instrument::result(cap, "optionletsStdDev")
    is @valuation.Vector(std_devs) else {
    fail("expected optionlet standard deviations")
  }
  guard @coupons.as_floating_rate_coupon(leg[0]) is Some(coupon) else {
    fail("expected a floating-rate coupon")
  }
  let fixing_date = @coupons.FloatingRateCoupon::fixingDate(coupon)
  let time = fixing_date.days_since(reference_date).to_double() / 365.0
  assert_true((std_devs[0] - input_volatility * time.sqrt()).abs() < 1.0e-12)
}

///|
test "stripper builds Ibor and overnight legs with their respective volatility reference dates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 6)
    let surface_reference = today.add_days(3)
    @observe.Settings::set(evaluation_date=Some(today))
    let (surface, ibor, overnight, discount, quote) = stripper_market(
      today, surface_reference,
    )
    let year = @time.Period::new(1, @time.Years)
    let ibor_state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      ibor,
      discount~,
      displacement=0.01,
      payment_lag=2U,
    )
    let ibor_leg = ibor_state.make_cap_floor_leg(year)
    assert_eq(ibor_leg.length(), 1)
    assert_eq(@observe.Event::date(ibor_leg[0]), @time.Date::new(2026, 1, 10))
    assert_stripper_cap(
      ibor_state,
      ibor_leg,
      @quotes.quote_handle(quote),
      today,
      0.20,
    )
    assert_stripper_error(
      "cap/floor length 6M does not contain any optionlets",
      () => {
        ignore(
          ibor_state.make_cap_floor_leg(@time.Period::new(6, @time.Months)),
        )
      },
    )

    let overnight_index = overnight.as_ibor_index()
    assert_stripper_error(
      "an optionlet frequency is required when using an overnight index",
      () => {
        ignore(
          @optionlet_stripping.OptionletStripperBase::new(
            surface, overnight_index,
          ),
        )
      },
    )
    let frequency = @time.Period::new(6, @time.Months)
    assert_stripper_error(
      "non-null displacement is not allowed with Normal model",
      () => {
        ignore(
          @optionlet_stripping.OptionletStripperBase::new(
            surface,
            overnight_index,
            volatility_type=@volatility.Normal,
            displacement=0.01,
            optionlet_frequency=frequency,
          ),
        )
      },
    )
    assert_stripper_error("too short (2Y) capfloor term vol termVolSurface", () => {
      ignore(
        @optionlet_stripping.OptionletStripperBase::new(
          surface,
          ibor,
          optionlet_frequency=@time.Period::new(2, @time.Years),
        ),
      )
    })
    let overnight_state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      overnight_index,
      discount~,
      volatility_type=@volatility.Normal,
      optionlet_frequency=frequency,
      payment_lag=2U,
    )
    assert_true(overnight_state.is_overnight_index())
    assert_eq(overnight_state.cap_floor_lengths()[0].length(), 6)
    assert_eq(overnight_state.n_optionlet_tenors, 4)
    frequency.mul_assign(2)
    let overnight_leg = overnight_state.make_cap_floor_leg(year)
    assert_eq(overnight_leg.length(), 2)
    assert_eq(
      @observe.Event::date(overnight_leg[0]),
      @time.Date::new(2025, 7, 11),
    )
    let normal_quote = @quotes.make_quote_handle(0.01)
    assert_stripper_cap(
      overnight_state, overnight_leg, normal_quote, surface_reference, 0.01,
    )
  })
}
