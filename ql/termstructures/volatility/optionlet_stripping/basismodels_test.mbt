// Ported from QuantLib v1.44 test-suite/basismodels.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Sebastian Schlenkrich

///|
let basis_discount_rates = [
  -0.00147407, -0.001761684, -0.001736745, -0.00119244, 0.000896055, 0.003537077,
  0.007213824, 0.011391278, 0.013334611, 0.013982809,
]

///|
let basis_projection_3m = [
  -0.000483439, -0.000578569, -0.000383832, 0.000272656, 0.002478699, 0.005100113,
  0.008750643, 0.012788095, 0.014534052, 0.014942896,
]

///|
let basis_projection_6m = [
  0.000233608, 0.000218862, 0.000504018, 0.001240556, 0.003554415, 0.006153921, 0.009688264,
  0.013521628, 0.015136391, 0.015377704,
]

///|
fn basis_years(years : Int32) -> @time.Period {
  @time.Period::new(years, @time.Years)
}

///|
fn basis_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn basis_today() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("test evaluation date not set")
  }
}

///|
fn basis_curve(
  rates : Array[Double],
  spread~ : Double = 0.0,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let today = basis_today()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let terms = [@time.Period::new(0, @time.Days)]
  for years in [1, 2, 3, 5, 7, 10, 15, 20, 61] {
    terms.push(basis_years(years))
  }
  let dates = terms.map(term => {
    calendar.advance_period(today, term, convention=@time.Unadjusted)
  })
  let cubic = @interpolations.Cubic::new()
  let curve : &@yield.YieldTermStructure = @yield.InterpolatedZeroCurve::with_calendar_interpolator(
    dates,
    rates.map(rate => rate + spread),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    calendar,
    @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
      cubic.interpolate(x, y, update~)
    }),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn basis_caplet_terms() -> Array[@time.Period] {
  [1, 2, 3, 5, 7, 10, 15, 20, 25, 30].map(basis_years)
}

///|
fn basis_caplet_strikes() -> Array[Double] {
  [-0.0050, 0.0000, 0.0050, 0.0100, 0.0150, 0.0200, 0.0300, 0.0500]
}

///|
fn basis_optionlet_surface() -> @observe.Handle[
  &@optionlet.OptionletVolatilityStructure,
] raise @base.QlError {
  let calendar = basis_calendar()
  let today = basis_today()
  let dates = basis_caplet_terms().map(term => {
    calendar.advance_period(today, term, convention=@time.Following)
  })
  let vols = [
    [
      0.003010094, 0.002628065, 0.00456118, 0.006731268, 0.008678572, 0.010570881,
      0.014149552, 0.021000638,
    ],
    [
      0.004173715, 0.003727039, 0.004180263, 0.005726083, 0.006905876, 0.008263514,
      0.010555395, 0.014976523,
    ],
    [
      0.005870143, 0.005334526, 0.005599775, 0.006633987, 0.007773317, 0.009036581,
      0.011474391, 0.016277549,
    ],
    [
      0.007458597, 0.007207522, 0.007263995, 0.007308727, 0.007813586, 0.008274858,
      0.009743988, 0.012555171,
    ],
    [
      0.007711531, 0.007608826, 0.007572816, 0.007684107, 0.007971932, 0.008283118,
      0.009268828, 0.011574083,
    ],
    [
      0.007619605, 0.007639059, 0.007719825, 0.007823373, 0.00800813, 0.008113384,
      0.008616374, 0.009785436,
    ],
    [
      0.007312199, 0.007352993, 0.007369116, 0.007468333, 0.007515657, 0.00767695,
      0.008020447, 0.009072769,
    ],
    [
      0.006905851, 0.006966315, 0.007056413, 0.007116494, 0.007259661, 0.00733308,
      0.007667563, 0.008419696,
    ],
    [
      0.006529553, 0.006630731, 0.006749022, 0.006858027, 0.007001959, 0.007139097,
      0.007390404, 0.008036255,
    ],
    [
      0.006225482, 0.006404012, 0.00651594, 0.006642273, 0.006640887, 0.006885713,
      0.007093024, 0.00767373,
    ],
  ]
  let quotes = vols.map(row => row.map(@quotes.make_quote_handle))
  let index = @ibor.Euribor3M::new(forwarding=basis_curve(basis_projection_3m)).as_ibor_index()
  let stripped = @optionlet_stripping.StrippedOptionlet::new(
    2U,
    calendar,
    @time.Following,
    index,
    dates,
    basis_caplet_strikes(),
    quotes,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    volatility_type=@volatility.Normal,
    displacement=0.0,
  )
  let adapter : &@optionlet.OptionletVolatilityStructure = @optionlet_stripping.StrippedOptionletAdapter::new(
    stripped,
  )
  let handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
  handle.link_to(Some(adapter))
  handle
}

///|
fn basis_swaption_terms() -> Array[@time.Period] {
  [1, 5, 10, 20, 30].map(basis_years)
}

///|
fn basis_swaption_surface() -> @observe.Handle[
  &@swaption.SwaptionVolatilityStructure,
] raise @base.QlError {
  let vols = [
    [0.002616, 0.00468, 0.0056, 0.005852, 0.005823],
    [0.006213, 0.00643, 0.006622, 0.006124, 0.005958],
    [0.006658, 0.006723, 0.006602, 0.005802, 0.005464],
    [0.005728, 0.005814, 0.005663, 0.004689, 0.004276],
    [0.005041, 0.005059, 0.004746, 0.003927, 0.003608],
  ]
  let quotes = vols.map(row => row.map(@quotes.make_quote_handle))
  let surface : &@swaption.SwaptionVolatilityStructure = @swaption.SwaptionVolatilityMatrix::with_settlement_days_quote(
    basis_calendar(),
    @time.Following,
    basis_swaption_terms(),
    basis_swaption_terms(),
    quotes,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    flat_extrapolation=true,
    volatility_type=@volatility.Normal,
  )
  let handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
  handle.link_to(Some(surface))
  handle
}

///|
fn basis_test_cashflows(cont_tenor_spread : Bool) -> Unit raise {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2018, 1, 15)))
    let at_par = @coupons.usingAtParCoupons()
    let discount = basis_curve(basis_discount_rates)
    let projection = basis_curve(basis_projection_6m)
    let index = @ibor.Euribor6M::new(forwarding=projection).as_ibor_index()
    let calendar = basis_calendar()
    let start = calendar.advance_period(
      basis_today(),
      basis_years(5),
      convention=@time.Following,
    )
    let end = calendar.advance_period(
      start,
      basis_years(10),
      convention=@time.Following,
    )
    let exercise_date = calendar.advance(
      start,
      -2,
      @time.Days,
      convention=@time.Preceding,
    )
    let fixed = @schedules.Schedule::new(
      start,
      end,
      basis_years(1),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let floating = @schedules.Schedule::new(
      start,
      end,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let swap = @coupons.VanillaSwap::new(
      @swapbase.Payer,
      10000.0,
      fixed,
      0.03,
      dc,
      floating,
      index,
      0.0,
      @indexes.InterestRateIndex::day_counter(index),
    )
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=discount),
    )
    let swaption = @rates_options.Swaption::new(
      swap,
      @valuation.EuropeanExercise::new(exercise_date),
      delivery=@rates_options.Physical,
    )
    let flows = @basismodels.SwaptionCashFlows::new(
      swaption,
      discount,
      cont_tenor_spread~,
    )
    let exercise_time = @daycounters.Actual365Fixed::new()
      .to_day_counter()
      .year_fraction(
        @curvebase.TermStructure::reference_date(discount.get()),
        exercise_date,
      )
    assert_eq(exercise_time, flows.exerciseTimes()[0])
    let mut fixed_npv = 0.0
    for i, time in flows.fixedTimes() {
      fixed_npv += flows.fixedWeights()[i] * discount.get().discount_time(time)
    }
    @testkit.assert_golden(
      fixed_npv,
      -@swapbase.FixedVsFloatingSwap::fixed_leg_npv(swap),
      atol=1.0e-8,
      rtol=0.0,
    )
    let mut floating_npv = 0.0
    for i, time in flows.floatTimes() {
      floating_npv += flows.floatWeights()[i] *
        discount.get().discount_time(time)
    }
    @testkit.assert_golden(
      floating_npv,
      @swapbase.FixedVsFloatingSwap::floating_leg_npv(swap),
      atol=1.0e-8,
      rtol=0.0,
    )
    let single_curve = @basismodels.SwaptionCashFlows::new(
      swaption,
      projection,
      cont_tenor_spread~,
    )
    let weights = single_curve.floatWeights()
    let tolerance = if at_par { 1.0e-8 } else { 0.02 }
    for i in 1..<(weights.length() - 1) {
      @testkit.assert_golden(weights[i], 0.0, atol=tolerance, rtol=0.0)
    }
  })
}

///|
test "basismodels.cpp::testSwaptioncfsContCompSpread" {
  basis_test_cashflows(true)
}

///|
test "basismodels.cpp::testSwaptioncfsSimpleCompSpread" {
  basis_test_cashflows(false)
}

///|
test "basismodels.cpp::testTenoroptionletvts" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2018, 1, 15)))
    let spread = 0.01
    let _discount = basis_curve(basis_discount_rates)
    let projection3 = basis_curve(basis_projection_3m)
    let projection6 = basis_curve(basis_projection_3m, spread~)
    // K0078: both conversion indexes are Euribor6M in the source, despite
    // the euribor3m variable name. The input surface above uses Euribor3M.
    let index3 = @ibor.Euribor6M::new(forwarding=projection3).as_ibor_index()
    let index6 = @ibor.Euribor6M::new(forwarding=projection6).as_ibor_index()
    let original = basis_optionlet_surface()
    let last_date = @curvebase.TermStructure::max_date(original.get())
    let query_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
      original.get(),
      basis_years(30),
    )
    assert_eq(last_date, @time.Date::new(2048, 1, 15))
    assert_eq(query_date, @time.Date::new(2048, 1, 17))
    let unchecked_smile = Ok(original.get().smile_section_date(query_date)) catch {
      error => Err(error)
    }
    assert_true(unchecked_smile is Err(@base.Requirement(_)))
    for (rho, beta) in [(0.3, 0.9), (0.0, 0.0)] {
      let correlation = @basismodels.TwoParameterCorrelation::new(
        @interpolations.LinearInterpolation::new([0.0, 50.0], [rho, rho]),
        @interpolations.LinearInterpolation::new([0.0, 50.0], [beta, beta]),
      )
      let converted : &@optionlet.OptionletVolatilityStructure = @basismodels.TenorOptionletVTS::new(
        original, index3, index6, correlation,
      )
      // The converted curve calls its own smileSection(time) without a flag.
      // Its source still requires explicit extrapolation for the 30Y fixing.
      @curvebase.TermStructure::enable_extrapolation(converted)
      for i, term in basis_caplet_terms() {
        for strike in basis_caplet_strikes() {
          let vol3 = original
            .get()
            .volatility_period(term, strike, extrapolate=true)
          let _vol6 = converted.volatility_period(
            term,
            strike,
            extrapolate=true,
          )
          let shifted = converted.volatility_period(
            term,
            strike + spread,
            extrapolate=true,
          )
          if rho == 0.3 {
            assert_true(shifted - vol3 <= 0.0001)
          } else {
            let tolerance = if i < 3 { 0.001 } else { 0.0001 }
            @testkit.assert_golden(shifted, vol3, atol=tolerance, rtol=0.0)
          }
        }
      }
    }
  })
}

///|
test "basismodels.cpp::testTenorswaptionvts" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2018, 1, 15)))
    let discount = basis_curve(basis_discount_rates)
    let projection3 = basis_curve(basis_projection_3m)
    let projection6 = basis_curve(basis_projection_3m, spread=0.01)
    // K0078: preserve the original's two Euribor6M bindings.
    let index3 = @ibor.Euribor6M::new(forwarding=projection3).as_ibor_index()
    let index6 = @ibor.Euribor6M::new(forwarding=projection6).as_ibor_index()
    let original = basis_swaption_surface()
    let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let lower : &@swaption.SwaptionVolatilityStructure = @basismodels.TenorSwaptionVTS::new(
      original,
      discount,
      index6,
      index3,
      basis_years(1),
      basis_years(1),
      dc,
      dc,
    )
    let same : &@swaption.SwaptionVolatilityStructure = @basismodels.TenorSwaptionVTS::new(
      original,
      discount,
      index6,
      index6,
      basis_years(1),
      basis_years(1),
      dc,
      dc,
    )
    let lower_handle = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    })
    lower_handle.link_to(Some(lower))
    let roundtrip : &@swaption.SwaptionVolatilityStructure = @basismodels.TenorSwaptionVTS::new(
      lower_handle,
      discount,
      index3,
      index6,
      basis_years(1),
      basis_years(1),
      dc,
      dc,
    )
    for expiry in basis_swaption_terms() {
      for tenor in basis_swaption_terms() {
        let vol6 = original
          .get()
          .volatility_period_tenor(expiry, tenor, 0.01, extrapolate=true)
        let vol3 = lower.volatility_period_tenor(
          expiry,
          tenor,
          0.01,
          extrapolate=true,
        )
        assert_true(vol3 <= vol6)
        let unchanged = same.volatility_period_tenor(
          expiry,
          tenor,
          0.01,
          extrapolate=true,
        )
        @testkit.assert_golden(unchanged, vol6, atol=1.0e-8, rtol=0.0)
        let restored = roundtrip.volatility_period_tenor(
          expiry,
          tenor,
          0.01,
          extrapolate=true,
        )
        @testkit.assert_golden(restored, vol6, atol=1.0e-8, rtol=0.0)
      }
    }
  })
}
