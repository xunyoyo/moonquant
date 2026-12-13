// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Katiuscia Manzoni
// Copyright (C) 2015 Peter Caspers

///|
test "adapter interpolates distinct strike rows and rebuilds on quote updates" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, dc,
    )
    let forwarding = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    forwarding.link_to(Some(curve))
    let index = @ibor.Euribor3M::new(forwarding~).as_ibor_index()
    let quote = @quotes.SimpleQuote::new(Some(0.20))
    let last = today.add_days(730)
    let source = @optionlet_stripping.StrippedOptionlet::with_strikes(
      0U,
      calendar,
      @time.Unadjusted,
      index,
      [today.add_days(365), last],
      [[0.01, 0.02, 0.03], [0.02, 0.03, 0.04]],
      [
        [
          @quotes.quote_handle(quote),
          @quotes.make_quote_handle(0.24),
          @quotes.make_quote_handle(0.32),
        ],
        [
          @quotes.make_quote_handle(0.30),
          @quotes.make_quote_handle(0.36),
          @quotes.make_quote_handle(0.44),
        ],
      ],
      dc,
      volatility_type=@volatility.ShiftedLognormal,
      displacement=0.01,
    )
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    let vol : &@optionlet.OptionletVolatilityStructure = adapter
    assert_true(adapter.optionlet_stripper() is None)
    assert_eq(adapter.max_date_checked(), last)
    assert_eq(@curvebase.TermStructure::max_date(vol), last)
    assert_eq(@volatility.VolatilityTermStructure::min_strike(vol), 0.01)
    assert_eq(@volatility.VolatilityTermStructure::max_strike(vol), 0.03)

    @testkit.assert_golden(
      vol.volatility_time(1.5, 0.015),
      0.245,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      vol.volatility_time(2.5, 0.04, extrapolate=true),
      0.46,
      atol=1.0e-14,
      rtol=0.0,
    )
    let outside = Ok(vol.volatility_time(1.5, 0.04)) catch {
      error => Err(error)
    }
    assert_true(outside is Err(@base.Requirement(_)))
    let smile = vol.smile_section_time(1.0)
    assert_true(smile.volatility_type() == @volatility.ShiftedLognormal)
    assert_eq(smile.shift(), 0.01)
    let atm = Ok(smile.atm_level()) catch { error => Err(error) }
    assert_true(atm is Err(@base.Failure("invalid SimpleQuote")))
    assert_true(smile.day_counter().equal(dc))
    @testkit.assert_golden(
      smile.volatility(0.015),
      0.21625,
      atol=1.0e-14,
      rtol=0.0,
    )

    quote.reset()
    let invalid_date = Ok(vol.volatility_date(last, 0.015)) catch {
      error => Err(error)
    }
    let invalid_time = Ok(vol.volatility_time(1.5, 0.015)) catch {
      error => Err(error)
    }
    let invalid_smile = Ok(vol.smile_section_date(last)) catch {
      error => Err(error)
    }
    assert_true(invalid_date is Err(@base.Failure("invalid SimpleQuote")))
    assert_true(invalid_time is Err(@base.Failure("invalid SimpleQuote")))
    assert_true(invalid_smile is Err(@base.Failure("invalid SimpleQuote")))
    quote.set_value(0.24)
    @testkit.assert_golden(
      vol.volatility_time(1.5, 0.015),
      0.255,
      atol=1.0e-14,
      rtol=0.0,
    )
    @observe.LazyObjectBehavior::freeze(adapter)
    quote.set_value(0.25)
    assert_eq(source.optionlet_volatilities(0)[0], 0.25)
    assert_eq(vol.volatility_time(1.0, 0.01), 0.25)
    // The first interval still has the slope calculated from 0.24 and 0.24.
    assert_eq(vol.volatility_time(1.0, 0.015), 0.25)
    assert_eq(vol.smile_section_time(1.0).volatility(0.01), 0.25)
    @observe.LazyObjectBehavior::unfreeze(adapter)
    @testkit.assert_golden(
      vol.volatility_time(1.0, 0.015),
      0.245,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      smile.volatility(0.015),
      0.21625,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "adapter uses Lagrange boundaries for a four-point smile" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, dc,
    )
    let forwarding = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    forwarding.link_to(Some(curve))
    let index = @ibor.Euribor3M::new(forwarding~).as_ibor_index()
    let row = [0.20, 0.21, 0.28, 0.47].map(@quotes.make_quote_handle)
    let source = @optionlet_stripping.StrippedOptionlet::new(
      0U,
      calendar,
      @time.Unadjusted,
      index,
      [today.add_days(365), today.add_days(730)],
      [0.01, 0.02, 0.03, 0.04],
      [row, row],
      dc,
      volatility_type=@volatility.Normal,
    )
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    let smile = @optionlet.OptionletVolatilityStructure::smile_section_time(
      adapter, 1.0,
    )
    assert_true(smile.volatility_type() == @volatility.Normal)
    assert_eq(smile.shift(), 0.0)
    // The four samples lie on 0.20 + 0.01 * x^3 with x = 0, 1, 2, 3.
    @testkit.assert_golden(
      smile.volatility(0.015),
      0.20125,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
impl @optionlet_stripping.StrippedOptionletBase for TestStripper with fn as_optionlet_stripper(
  self,
) {
  Some(self)
}

///|
test "adapter recovers the original stripper through the parent trait" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let (fixed_surface, index, _, discount, quote) = stripper_market(
      today, today,
    )
    let fixed = TestStripper::new(
      @optionlet_stripping.OptionletStripperBase::new(
        fixed_surface,
        index,
        discount~,
      ),
      quote,
    )
    assert_stripper_error("settlement days not provided for this instance", () => {
      ignore(@optionlet_stripping.StrippedOptionletAdapter::new(fixed))
    })
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let handle = @quotes.quote_handle(quote)
    let surface = @capfloor_vol.CapFloorTermVolSurface::with_settlement_days_handles(
      0,
      calendar,
      @time.Following,
      [@time.Period::new(1, @time.Years), @time.Period::new(2, @time.Years)],
      [0.01, 0.04],
      [[handle, handle], [handle, handle]],
      day_counter=dc,
    )
    let state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      index,
      discount~,
    )
    let source : &@optionlet_stripping.StrippedOptionletBase = TestStripper::new(
      state, quote,
    )
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    guard adapter.optionlet_stripper() is Some(stripper) else {
      fail("expected the derived stripper")
    }
    assert_true(
      physical_equal(
        stripper.optionlet_stripper_base().optionlet_dates,
        state.optionlet_dates,
      ),
    )
    let vol : &@optionlet.OptionletVolatilityStructure = adapter
    adapter.perform_calculations()
    quote.reset()
    assert_stripper_error("invalid SimpleQuote", () => {
      adapter.perform_calculations()
    })
    assert_stripper_error("invalid SimpleQuote", () => {
      ignore(adapter.min_strike_checked())
    })
    assert_stripper_error("invalid SimpleQuote", () => {
      ignore(adapter.max_strike_checked())
    })
    assert_stripper_error("invalid SimpleQuote", () => {
      ignore(vol.smile_section_time(1.0, extrapolate=true))
    })
    quote.set_value(0.22)
    adapter.perform_calculations()
    assert_eq(source.optionlet_volatilities(0)[1], 0.22)
    for i in 0..<state.optionlet_times.length() {
      state.optionlet_times[i] = (i + 1).to_double()
    }
    state.optionlet_strikes[0].push(0.06)
    state.optionlet_volatilities[0].push(0.62)
    assert_eq(vol.volatility_time(1.0, 0.04, extrapolate=true), 0.22)
    @observe.LazyObjectBehavior::freeze(adapter)
    state.optionlet_strikes[0][1] = 0.03
    // The moved middle node selects the second segment, with its cached slope of 20.
    @testkit.assert_golden(
      vol.volatility_time(1.0, 0.035, extrapolate=true),
      0.32,
      atol=1.0e-14,
      rtol=0.0,
    )
    assert_eq(
      vol.smile_section_time(1.0, extrapolate=true).volatility(0.03),
      0.22,
    )
  })
}

///|
test "a failed base settlement read stops the derived accessor" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let (surface, index, _, discount, quote) = stripper_market(today, today)
    let source = TestStripper::new(
      @optionlet_stripping.OptionletStripperBase::new(surface, index, discount~),
      quote,
    )
    assert_stripper_error("settlement days not provided for this instance", () => {
      ignore(@optionlet_stripping.StrippedOptionletAdapter::new(source))
    })
    assert_eq(source.settlement_reads, 0)
  })
}

///|
test "failed strike reads leave the derived row cache untouched" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let (fixed, index, _, discount, quote) = stripper_market(today, today)
    let handle = @quotes.quote_handle(quote)
    let surface = @capfloor_vol.CapFloorTermVolSurface::with_settlement_days_handles(
      0,
      @curvebase.TermStructure::calendar(fixed),
      @time.Following,
      fixed.option_tenors(),
      [0.01, 0.04],
      [[handle, handle], [handle, handle]],
      day_counter=@curvebase.TermStructure::day_counter(fixed),
    )
    let state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      index,
      discount~,
    )
    let derived = TestStripper::new(state, quote)
    let source : &@optionlet_stripping.StrippedOptionletBase = derived
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    let vol : &@optionlet.OptionletVolatilityStructure = adapter
    let date = today.add_days(365)
    assert_eq(derived.settlement_reads, 1)
    for i in 0..<state.n_optionlet_tenors {
      state.optionlet_times[i] = (i + 1).to_double()
      state.optionlet_dates[i] = today.add_days(365 * (i + 1))
    }
    adapter.perform_calculations()
    assert_eq(derived.cached_rows.length(), state.n_optionlet_tenors)
    quote.reset()
    let queries : Array[() -> Unit raise] = [
      () => ignore(source.checked_optionlet_strikes(0)),
      () => adapter.perform_calculations(),
      () => ignore(adapter.min_strike_checked()),
      () => ignore(adapter.max_strike_checked()),
      () => ignore(vol.volatility_time(1.0, 0.02)),
      () => ignore(vol.volatility_date(date, 0.02)),
      () => ignore(vol.volatility_time(1.0, 0.02, extrapolate=true)),
      () => ignore(vol.volatility_date(date, 0.02, extrapolate=true)),
      () => ignore(vol.smile_section_time(1.0, extrapolate=true)),
      () => ignore(vol.smile_section_date(date, extrapolate=true)),
    ]
    let writes = []
    for query in queries {
      let before = derived.cached_rows.length()
      assert_stripper_error("invalid SimpleQuote", query)
      writes.push(derived.cached_rows.length() - before)
    }
    quote.set_value(0.22)
    let before = derived.cached_rows.length()
    adapter.perform_calculations()
    assert_eq(derived.cached_rows.length() - before, state.n_optionlet_tenors)
    assert_eq(source.optionlet_volatilities(0)[1], 0.22)
    assert_eq(writes, Array::make(queries.length(), 0))
  })
}

///|
priv struct DerivedGridStripper {
  state : @optionlet_stripping.OptionletStripperBase
  strikes : Array[Double]
}

///|
impl @optionlet_stripping.OptionletStripper for DerivedGridStripper with fn optionlet_stripper_base(
  self,
) {
  self.state
}

///|
impl @observe.Observable for DerivedGridStripper with fn node(self) {
  self.state.stripped_optionlet_base.lazy_base.node()
}

///|
impl @observe.LazyObjectBehavior for DerivedGridStripper with fn base(self) {
  self.state.stripped_optionlet_base.lazy_base
}

///|
impl @observe.LazyObjectBehavior for DerivedGridStripper with fn perform_calculations(
  _self,
) {
  ()
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn as_optionlet_stripper(
  self,
) {
  Some(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn stripped_optionlet_base(
  self,
) {
  self.state.stripped_optionlet_base
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn checked_optionlet_strikes(
  self,
  _index,
) {
  self.strikes.exact_view()
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn checked_settlement_days(
  _self,
) {
  2U
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn optionlet_volatilities(
  self,
  index,
) {
  @optionlet_stripping.OptionletStripper::optionlet_volatilities_base(
    self, index,
  )
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn optionlet_fixing_dates(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_fixing_dates_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn optionlet_fixing_times(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_fixing_times_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn optionlet_maturities(
  self,
) {
  @optionlet_stripping.OptionletStripper::optionlet_maturities_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn atm_optionlet_rates(
  self,
) {
  @optionlet_stripping.OptionletStripper::atm_optionlet_rates_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn day_counter(
  self,
) {
  @optionlet_stripping.OptionletStripper::day_counter_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn calendar(
  self,
) {
  @optionlet_stripping.OptionletStripper::calendar_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn business_day_convention(
  self,
) {
  @optionlet_stripping.OptionletStripper::business_day_convention_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn volatility_type(
  self,
) {
  @optionlet_stripping.OptionletStripper::volatility_type_base(self)
}

///|
impl @optionlet_stripping.StrippedOptionletBase for DerivedGridStripper with fn displacement(
  self,
) {
  @optionlet_stripping.OptionletStripper::displacement_base(self)
}

///|
test "adapter dispatches both checked accessors to the derived stripper" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let (market, index, _, discount, quote) = stripper_market(today, today)
    let handle = @quotes.quote_handle(quote)
    let surface = @capfloor_vol.CapFloorTermVolSurface::with_reference_date_handles(
      today,
      @curvebase.TermStructure::calendar(market),
      @time.Following,
      [@time.Period::new(12, @time.Months), @time.Period::new(18, @time.Months)],
      [0.01, 0.02],
      [[handle, handle], [handle, handle]],
      day_counter=@curvebase.TermStructure::day_counter(market),
    )
    let state = @optionlet_stripping.OptionletStripperBase::new(
      surface,
      index,
      discount~,
    )
    let reference = today.add_days(2)
    assert_eq(state.n_optionlet_tenors, 2)
    for i in 0..<2 {
      state.optionlet_times[i] = (i + 1).to_double()
      state.optionlet_dates[i] = reference.add_days(365 * (i + 1))
      state.optionlet_volatilities[i][0] = 0.20
      state.optionlet_volatilities[i][1] = 0.30
    }
    let derived = DerivedGridStripper::{ state, strikes: [0.02, 0.03], }
    let source : &@optionlet_stripping.StrippedOptionletBase = derived
    assert_true(source.as_optionlet_stripper() is Some(_))
    for i in 0..<2 {
      assert_eq(state.optionlet_strikes[i], [0.01, 0.02])
      assert_eq(source.checked_optionlet_strikes(i).to_owned(), [0.02, 0.03])
      assert_eq(source.optionlet_strikes(i).to_owned(), [0.02, 0.03])
    }
    assert_eq(source.checked_settlement_days(), 2U)
    assert_eq(source.settlement_days(), 2U)
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    let vol : &@optionlet.OptionletVolatilityStructure = adapter
    assert_eq(@curvebase.TermStructure::settlement_days(vol), 2)
    assert_eq(@curvebase.TermStructure::reference_date(vol), reference)
    assert_eq(adapter.min_strike_checked(), 0.02)
    assert_eq(adapter.max_strike_checked(), 0.03)
    for i in 0..<2 {
      let time = state.optionlet_times[i]
      let date = state.optionlet_dates[i]
      for extrapolate in [false, true] {
        @testkit.assert_golden(
          vol.volatility_time(time, 0.025, extrapolate~),
          0.25,
          atol=1.0e-14,
          rtol=0.0,
        )
        @testkit.assert_golden(
          vol.volatility_date(date, 0.025, extrapolate~),
          0.25,
          atol=1.0e-14,
          rtol=0.0,
        )
      }
      for smile in [vol.smile_section_time(time), vol.smile_section_date(date)] {
        assert_eq(smile.min_strike(), 0.02)
        assert_eq(smile.max_strike(), 0.03)
        @testkit.assert_golden(
          smile.volatility(0.025),
          0.25,
          atol=1.0e-14,
          rtol=0.0,
        )
      }
    }
  })
}
