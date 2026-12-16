// Ported from QuantLib v1.44 test-suite/gsr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "gsr.cpp::testGsrProcess" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve_value = @yield.FlatForward::with_rate(today, 0.0, day_counter)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))

    let reversion = 0.01
    let model_volatility = 0.01
    let step_dates : Array[@time.Date] = []
    for i in 1..<60 {
      step_dates.push(today.add_period(@time.Period::new(i * 6, @time.Months)))
    }
    let constant_volatilities = [model_volatility]
    let constant_reversions = [reversion]
    let stepped_volatilities = Array::make(
      step_dates.length() + 1,
      model_volatility,
    )
    let stepped_reversions = Array::make(step_dates.length() + 1, reversion)

    let tolerance = 1.0e-8
    for forward_measure_time in [10.0, 30.0] {
      let model = @gaussian.Gsr::with_reversions(
        curve,
        [],
        constant_volatilities,
        constant_reversions,
        numeraire_time=forward_measure_time,
      )
      let model_with_steps = @gaussian.Gsr::with_reversions(
        curve,
        step_dates,
        stepped_volatilities,
        stepped_reversions,
        numeraire_time=forward_measure_time,
      )
      let gaussian : &@gaussian.Gaussian1dModel = model
      let stepped_gaussian : &@gaussian.Gaussian1dModel = model_with_steps
      let process = gaussian.state_process()
      let process_with_steps = stepped_gaussian.state_process()
      let hull_white = @rates.HullWhiteForwardProcess::new(
        curve, reversion, model_volatility,
      )
      @rates.ForwardMeasureProcess1D::setForwardMeasureTime(
        hull_white, forward_measure_time,
      )

      let t_step = forward_measure_time / 20.0
      let last_t = 0.5 +
        ((forward_measure_time - 0.1 - 0.5) / t_step).floor() * t_step
      for t in [0.5, last_t] {
        let w_step = t / 5.0
        let last_w = ((t - 0.1) / w_step).floor() * w_step
        for w in [0.0, last_w] {
          for x in [-0.1, 0.1] {
            let dt = t - w
            let hull_white_mean = @processes.StochasticProcess1D::expectation(
              hull_white, w, x, dt,
            )
            let process_mean = @processes.StochasticProcess1D::expectation(
              process, w, x, dt,
            )
            let stepped_mean = @processes.StochasticProcess1D::expectation(
              process_with_steps, w, x, dt,
            )
            assert_true((hull_white_mean - process_mean).abs() <= tolerance)
            assert_true((hull_white_mean - stepped_mean).abs() <= tolerance)

            let hull_white_variance = @processes.StochasticProcess1D::variance(
              hull_white, w, x, dt,
            )
            let process_variance = @processes.StochasticProcess1D::variance(
              process, w, x, dt,
            )
            let stepped_variance = @processes.StochasticProcess1D::variance(
              process_with_steps, w, x, dt,
            )
            assert_true(
              (hull_white_variance - process_variance).abs() <= tolerance,
            )
            assert_true(
              (hull_white_variance - stepped_variance).abs() <= tolerance,
            )
          }
        }
      }
      let timing_start = @bench.monotonic_clock_start()
      let reference = @processes.StochasticProcess1D::expectation(
        hull_white, 0.0, 0.0, 0.5,
      )
      let hull_white_us = @bench.monotonic_clock_end(timing_start)
      let timing_start = @bench.monotonic_clock_start()
      let cold = @processes.StochasticProcess1D::expectation(
        process_with_steps,
        0.0,
        0.0,
        last_t - 0.01,
      )
      let gsr_cold_us = @bench.monotonic_clock_end(timing_start)
      let timing_start = @bench.monotonic_clock_start()
      let warm = @processes.StochasticProcess1D::expectation(
        process_with_steps,
        0.0,
        0.0,
        last_t - 0.01,
      )
      let gsr_warm_us = @bench.monotonic_clock_end(timing_start)
      assert_eq(cold, warm)
      assert_true(reference.is_finite())
      println(
        "GSR process T=\{forward_measure_time}: Hull–White \{hull_white_us} us, stepped GSR cold \{gsr_cold_us} us, warm \{gsr_warm_us} us",
      )
    }

    let times = @linear_algebra.QlArray::from_iter([1.0, 2.0].iter())
    let volatilities = @linear_algebra.QlArray::from_iter(
      [0.2, 0.3, 0.4].iter(),
    )
    let reversions = @linear_algebra.QlArray::from_iter([0.5, 0.8, 1.3].iter())
    let piecewise = @rates.GsrProcess::new(
      times,
      volatilities,
      reversions,
      forward_measure_time=10.0,
    )
    // Configure the horizon at construction until the process setter can return.
    assert_eq(
      @rates.ForwardMeasureProcess1D::getForwardMeasureTime(piecewise),
      10.0,
    )
  })
}

///|
test "gsr.cpp::testGsrModel" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve_value = @yield.FlatForward::with_rate(today, 0.03, day_counter)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let reversion = 0.01
    let volatility = 0.01
    let step_dates : Array[@time.Date] = []
    for i in 1..<60 {
      step_dates.push(today.add_period(@time.Period::new(i * 6, @time.Months)))
    }
    let constant_vols = [volatility]
    let constant_reversions = [reversion]
    let stepped_vols = Array::make(step_dates.length() + 1, volatility)
    let stepped_reversions = Array::make(step_dates.length() + 1, reversion)
    let model = @gaussian.Gsr::with_reversions(
      curve,
      [],
      constant_vols,
      constant_reversions,
      numeraire_time=50.0,
    )
    let model_with_steps = @gaussian.Gsr::with_reversions(
      curve,
      step_dates,
      stepped_vols,
      stepped_reversions,
      numeraire_time=50.0,
    )
    let hull_white = @gaussian.HullWhite::new(
      curve,
      a=reversion,
      sigma=volatility,
    )
    let gaussian : &@gaussian.Gaussian1dModel = model
    let stepped_gaussian : &@gaussian.Gaussian1dModel = model_with_steps
    let tolerance = 1.0e-8
    for w in [0.1, 45.1] {
      let first_t = w + 0.1
      let last_t = first_t + ((50.0 - first_t) / 2.5).floor() * 2.5
      let process = gaussian.state_process()
      let mean = process.expectation(0.0, 0.0, w)
      let std_dev = process.std_deviation(0.0, 0.0, w)
      for t in [first_t, last_t] {
        for x in [-0.1, 0.1] {
          let y = (x - mean) / std_dev
          let params = @linear_algebra.QlArray::from_iter([x + 0.03].iter())
          let reference = @models.AffineModel::discount_bond(
            hull_white, w, t, params,
          )
          let price = gaussian.zerobond(t, time=w, y~)
          let stepped_price = stepped_gaussian.zerobond(t, time=w, y~)
          assert_true((price - reference).abs() <= tolerance)
          assert_true((stepped_price - reference).abs() <= tolerance)
        }
      }
    }

    let (expiry, underlying) = gsr_test_atm_swap(today, curve)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let swaption = @rates_options.Swaption::new(underlying, exercise)
    let nonstandard = @swaption_gaussian1d.NonstandardSwaption::from_swaption(
      swaption,
    )
    let standard_engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=64,
      std_devs=7.0,
      extrapolate_payoff=true,
      flat_payoff_extrapolation=false,
    )
    let nonstandard_engine = @swaption_gaussian1d.Gaussian1dNonstandardSwaptionEngine::new(
      model,
      integration_points=64,
      std_devs=7.0,
      extrapolate_payoff=true,
      flat_payoff_extrapolation=false,
    )
    let swap_calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let swap_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
      @time.Period::new(10, @time.Years),
      forwarding=curve,
    )
    let volatility : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      swap_calendar,
      @time.ModifiedFollowing,
      0.20,
      day_counter,
    )
    swaption.set_pricing_engine(
      @swaption_models.JamshidianSwaptionEngine::new(
        hull_white,
        term_structure=curve,
      ),
    )
    let reference = @valuation.Instrument::npv(swaption)
    swaption.set_pricing_engine(standard_engine)
    nonstandard.set_pricing_engine(nonstandard_engine)
    let object_engine_basket = nonstandard.calibrationBasket(
      swap_index, volatility,
    )
    assert_eq(object_engine_basket.length(), 1)
    let model_handle : @observe.Handle[&@gaussian.Gaussian1dModel] = @observe.Handle::new(gaussian_model => {
        @observe.Observable::node(gaussian_model)
      },
    )
    model_handle.link_to(Some(model))
    let handle_engine = @swaption_gaussian1d.Gaussian1dNonstandardSwaptionEngine::with_handle(
      model_handle,
      integration_points=64,
      std_devs=7.0,
      extrapolate_payoff=true,
      flat_payoff_extrapolation=false,
    )
    nonstandard.set_pricing_engine(handle_engine)
    let handle_engine_basket = nonstandard.calibrationBasket(
      swap_index, volatility,
    )
    assert_eq(handle_engine_basket.length(), 1)
    let standard_value = @valuation.Instrument::npv(swaption)
    let nonstandard_value = @valuation.Instrument::npv(nonstandard)
    swaption.set_pricing_engine(
      @swaption_gaussian1d.Gaussian1dJamshidianSwaptionEngine::new(model),
    )
    let jamshidian_value = @valuation.Instrument::npv(swaption)
    @testkit.assert_golden(nonstandard_value, reference, atol=5.0e-5, rtol=0.0)
    @testkit.assert_golden(standard_value, reference, atol=5.0e-5, rtol=0.0)
    @testkit.assert_golden(jamshidian_value, reference, atol=5.0e-5, rtol=0.0)
  })
}

///|
fn gsr_test_atm_swap(
  today : @time.Date,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> (@time.Date, @coupons_swaps.VanillaSwap) raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let expiry = calendar.advance(today, 5, @time.Years)
  let tenor = @time.Period::new(10, @time.Years)
  let swap_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
    tenor,
    forwarding=curve,
  )
  let ibor = match swap_index.iborIndex() {
    Some(index) => index
    None => @base.ql_fail("expected Euribor on the swap index")
  }
  let forward = @curvebase.Index::fixing(swap_index, expiry)
  let swap = @coupons_swaps.MakeVanillaSwap::new(tenor, ibor)
    .with_fixed_rate(forward)
    .with_effective_date(
      @indexes.InterestRateIndex::value_date(swap_index, expiry),
    )
    .with_fixed_leg_calendar(@curvebase.Index::fixing_calendar(swap_index))
    .with_fixed_leg_day_count(
      @indexes.InterestRateIndex::day_counter(swap_index),
    )
    .with_fixed_leg_tenor(swap_index.fixedLegTenor())
    .with_fixed_leg_convention(swap_index.fixedLegConvention())
    .with_fixed_leg_termination_date_convention(swap_index.fixedLegConvention())
    .build()
  (expiry, swap)
}

///|
test "gsr.cpp::testGsrProcessWithPathGenerator" {
  @observe.with_saved_settings(fn() raise {
    let process = @rates.GsrProcess::new(
      @linear_algebra.QlArray::from_iter([1.0].iter()),
      @linear_algebra.QlArray::from_iter([0.005, 0.005].iter()),
      @linear_algebra.QlArray::from_iter([0.03].iter()),
    )
    let process_1d : &@processes.StochasticProcess1D = process
    let process_view : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
    let sequence = @montecarlo.SingleVariate::pseudo_random().make_sequence_generator(
      4, 42UL,
    )
    let generator = @montecarlo.PathGenerator::new(
      process_view, 2.0, 4, sequence, false,
    )
    let first = generator.next().value
    assert_eq(first.length(), 5)
    assert_eq(first[0], 0.0)
    for index in 0..<first.length() {
      assert_true(first[index].is_finite())
    }
    for path_index in 0..<10 {
      let path = generator.next().value
      for index in 0..<path.length() {
        assert_true(
          path[index].is_finite(),
          msg="Path \\{path_index} value at index \\{index} must be finite",
        )
      }
    }
  })
}

///|
test "gsr.cpp::testGsrModelQuoteUpdate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let quote = @quotes.SimpleQuote::new(Some(0.03))
    let quote_handle = @quotes.quote_handle(quote)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve_value = @yield.FlatForward::with_settlement_days(
      0,
      @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
      quote_handle,
      day_counter,
    )
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let model = @gaussian.Gsr::new(curve, [], [0.01], 0.01, numeraire_time=50.0)
    let (expiry, underlying) = gsr_test_atm_swap(today, curve)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let swaption = @rates_options.Swaption::new(underlying, exercise)
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=64,
      std_devs=7.0,
      extrapolate_payoff=true,
      flat_payoff_extrapolation=false,
    )
    swaption.set_pricing_engine(engine)
    let before = @valuation.Instrument::npv(swaption)
    quote.set_value(0.04)
    let after = @valuation.Instrument::npv(swaption)
    assert_true((before - after).abs() > 0.01)
  })
}

///|
test "gsr.cpp::testSofrSwaptionObservationConventions" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let dates = [today]
    let rates = [0.02]
    for year in 1..<=12 {
      dates.push(today.add_period(@time.Period::new(year, @time.Years)))
      rates.push(0.02 + 0.015 * (1.0 - @math.exp(-year.to_double() / 3.0)))
    }
    let curve_value = @yield.InterpolatedZeroCurve::new(
      dates, rates, day_counter,
    )
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let sofr = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @curvebase.Index::fixing_calendar(sofr)
    let model = @gaussian.Gsr::new(
      curve,
      [],
      [0.008],
      0.03,
      numeraire_time=12.0,
    )
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
    )
    let expiry = calendar.adjust(
      today.add_period(@time.Period::new(2, @time.Years)),
    )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    for gap_days in [2, 5] {
      let start = calendar.advance(expiry, gap_days, @time.Days)
      let end = calendar.advance(start, 5, @time.Years)
      let schedule = @schedules.Schedule::new(
        start,
        end,
        @time.Period::new(1, @time.Years),
        calendar,
        @time.ModifiedFollowing,
        @time.ModifiedFollowing,
        @time.Forward,
        false,
      )
      let plain_swap = @coupons_swaps.OvernightIndexedSwap::new(
        @swapbase.Payer,
        1.0,
        schedule,
        0.03,
        day_counter,
        sofr,
        spread=0.0,
        lookback_days=0,
        observation_shift=false,
      )
      let shifted_swap = @coupons_swaps.OvernightIndexedSwap::new(
        @swapbase.Payer,
        1.0,
        schedule,
        0.03,
        day_counter,
        sofr,
        spread=0.0,
        lookback_days=5,
        observation_shift=true,
      )
      let plain_swaption = @rates_options.Swaption::new(plain_swap, exercise)
      let shifted_swaption = @rates_options.Swaption::new(
        shifted_swap, exercise,
      )
      plain_swaption.set_pricing_engine(engine)
      shifted_swaption.set_pricing_engine(engine)
      let shifted_cashflows = shifted_swap.overnight_leg()
      let shifted_coupon = match
        @coupons_swaps.as_overnight_indexed_coupon(shifted_cashflows[0]) {
        Some(coupon) => coupon
        None => fail("expected overnight coupon")
      }
      let value_dates = shifted_coupon.valueDates()
      assert_true(
        value_dates[0] < @core.Coupon::accrual_start_date(shifted_coupon),
      )
      assert_true(value_dates[0] <= expiry)
      let plain_value = @valuation.Instrument::npv(plain_swaption)
      let shifted_value = @valuation.Instrument::npv(shifted_swaption)
      assert_true(plain_value > 0.0)
      assert_true(shifted_value > 0.0)
      assert_true((shifted_value - plain_value).abs() > 1.0e-8)

      for
        (lookback, lockout, observation_shift) in [(5, 0, false), (5, 2, true)] {
        let swap = @coupons_swaps.OvernightIndexedSwap::new(
          @swapbase.Payer,
          1.0,
          schedule,
          0.03,
          day_counter,
          sofr,
          spread=0.0,
          lookback_days=lookback,
          lockout_days=lockout,
          observation_shift~,
        )
        let swaption = @rates_options.Swaption::new(swap, exercise)
        swaption.set_pricing_engine(engine)
        let value = @valuation.Instrument::npv(swaption)
        assert_true(value.is_finite())
        assert_true(value > 0.0)
      }
    }
  })
}

///|
test "gsr.cpp::testOvernightIndexUnderlyingWithIborCoupons" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve_value = @yield.FlatForward::with_rate(today, 0.03, day_counter)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @curvebase.Index::fixing_calendar(overnight)
    let expiry = calendar.adjust(
      today.add_period(@time.Period::new(2, @time.Years)),
    )
    let start = calendar.advance(expiry, 2, @time.Days)
    let end = calendar.advance(start, 5, @time.Years)
    let schedule = @schedules.Schedule::new(
      start,
      end,
      @time.Period::new(1, @time.Years),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let model = @gaussian.Gsr::new(
      curve,
      [],
      [0.008],
      0.03,
      numeraire_time=12.0,
    )
    let overnight_underlying = @coupons_swaps.VanillaSwap::new(
      @swapbase.Payer,
      1.0,
      schedule,
      0.03,
      day_counter,
      schedule,
      overnight.as_ibor_index(),
      0.0,
      day_counter,
    )
    assert_true(
      @coupons_swaps.as_overnight_indexed_coupon(
        @swapbase.FixedVsFloatingSwap::floating_leg(overnight_underlying)[0],
      )
      is None,
    )
    let one_day_index = @indexes.IborIndex::new(
      "SOFR-like",
      @time.Period::new(1, @time.Days),
      @indexes.InterestRateIndex::fixing_days(overnight),
      @indexes.InterestRateIndex::currency(overnight),
      calendar,
      @time.Following,
      false,
      @indexes.InterestRateIndex::day_counter(overnight),
      forwarding=curve,
    )
    let reference_underlying = @coupons_swaps.VanillaSwap::new(
      @swapbase.Payer,
      1.0,
      schedule,
      0.03,
      day_counter,
      schedule,
      one_day_index,
      0.0,
      day_counter,
    )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let overnight_swaption = @rates_options.Swaption::new(
      overnight_underlying, exercise,
    )
    let reference_swaption = @rates_options.Swaption::new(
      reference_underlying, exercise,
    )
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
    )
    overnight_swaption.set_pricing_engine(engine)
    reference_swaption.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(overnight_swaption)
    let reference = @valuation.Instrument::npv(reference_swaption)
    assert_true((value - reference).abs() < 1.0e-10)
  })
}

///|
test "gsr.cpp::testSofrSwaptionPaymentLag" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let dates = [today]
    let rates = [0.025]
    for year in 1..<=12 {
      dates.push(today.add_period(@time.Period::new(year, @time.Years)))
      rates.push(0.025 + 0.01 * (1.0 - @math.exp(-year.to_double() / 3.0)))
    }
    let curve_value = @yield.InterpolatedZeroCurve::new(
      dates, rates, day_counter,
    )
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @curvebase.Index::fixing_calendar(overnight)
    let expiry = calendar.adjust(
      today.add_period(@time.Period::new(3, @time.Years)),
    )
    let start = calendar.advance(expiry, 2, @time.Days)
    let end = calendar.advance(start, 5, @time.Years)
    let schedule = @schedules.Schedule::new(
      start,
      end,
      @time.Period::new(1, @time.Years),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let swap = @coupons_swaps.OvernightIndexedSwap::new(
      @swapbase.Payer,
      1.0,
      schedule,
      0.03,
      day_counter,
      overnight,
      spread=0.0,
      payment_lag=2,
      payment_adjustment=@time.Following,
      payment_calendar=calendar,
    )
    for cashflow in swap.overnight_leg() {
      let coupon = match @coupons_swaps.as_overnight_indexed_coupon(cashflow) {
        Some(coupon) => coupon
        None => fail("expected overnight coupon")
      }
      let expected_payment = calendar.advance(
        @core.Coupon::accrual_end_date(coupon),
        2,
        @time.Days,
        convention=@time.Following,
      )
      assert_eq(@core.Coupon::date(coupon), expected_payment)
      assert_true(
        @core.Coupon::date(coupon) > @core.Coupon::accrual_end_date(coupon),
      )
    }
    let model = @gaussian.Gsr::new(
      curve,
      [],
      [0.008],
      0.03,
      numeraire_time=12.0,
    )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let swaption = @rates_options.Swaption::new(swap, exercise)
    let standard_engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
    )
    swaption.set_pricing_engine(standard_engine)
    let standard_value = @valuation.Instrument::npv(swaption)
    assert_true(standard_value.is_finite())
    let nonstandard_swap = @swaps.NonstandardSwap::from_vanilla(swap)
    assert_eq(nonstandard_swap.paymentLag(), 2)
    let nonstandard_swaption = @swaption_gaussian1d.NonstandardSwaption::new(
      nonstandard_swap, exercise,
    )
    let nonstandard_engine = @swaption_gaussian1d.Gaussian1dNonstandardSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
      extrapolate_payoff=true,
      flat_payoff_extrapolation=false,
      discount_curve=curve,
    )
    nonstandard_swaption.set_pricing_engine(nonstandard_engine)
    let nonstandard_value = @valuation.Instrument::npv(nonstandard_swaption)
    assert_true(nonstandard_value.is_finite())
    assert_true(
      (nonstandard_value - standard_value).abs() <= 0.002 * standard_value.abs(),
    )
  })
}

///|
test "gsr.cpp::testSofrSwaptionObservationShiftNormalization" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let dates = [today]
    let rates = [0.02]
    for year in 1..<=12 {
      dates.push(today.add_period(@time.Period::new(year, @time.Years)))
      rates.push(0.02 + 0.015 * (1.0 - @math.exp(-year.to_double() / 3.0)))
    }
    let curve_value = @yield.InterpolatedZeroCurve::new(
      dates, rates, day_counter,
    )
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(curve_value))
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @curvebase.Index::fixing_calendar(overnight)
    let model = @gaussian.Gsr::new(
      curve,
      [],
      [0.008],
      0.03,
      numeraire_time=12.0,
    )
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
    )
    let strike = 0.03
    let lookback = 5
    let mut found = false
    let mut expiry = today
    let mut start = today
    let mut end = today
    let mut bug_magnitude = 0.0
    let mut week = 26
    while week < 130 && !found {
      let candidate_start = calendar.advance(today, week, @time.Weeks)
      let candidate_end = calendar.advance(candidate_start, 3, @time.Months)
      let candidate_expiry = calendar.advance(candidate_start, -3, @time.Weeks)
      let schedule = @schedules.Schedule::new(
        candidate_start,
        candidate_end,
        @time.Period::new(3, @time.Months),
        calendar,
        @time.ModifiedFollowing,
        @time.ModifiedFollowing,
        @time.Forward,
        false,
      )
      let swap = @coupons_swaps.OvernightIndexedSwap::new(
        @swapbase.Payer,
        1.0,
        schedule,
        strike,
        day_counter,
        overnight,
        spread=0.0,
        lookback_days=lookback,
        observation_shift=true,
      )
      let coupon = match
        @coupons_swaps.as_overnight_indexed_coupon(swap.overnight_leg()[0]) {
        Some(coupon) => coupon
        None => fail("expected overnight coupon")
      }
      let value_dates = coupon.valueDates()
      let accrual_period = @core.Coupon::accrual_period(coupon)
      let observation_period = day_counter.year_fraction(
        value_dates[0],
        value_dates[value_dates.length() - 1],
      )
      if (accrual_period - observation_period).abs() > 1.0e-3 &&
        value_dates[0] > candidate_expiry {
        let compounded = curve.get().discount(value_dates[0]) /
          curve.get().discount(value_dates[value_dates.length() - 1]) -
          1.0
        bug_magnitude = (compounded *
        (1.0 - accrual_period / observation_period) *
        curve.get().discount(@core.Coupon::date(coupon))).abs()
        expiry = candidate_expiry
        start = candidate_start
        end = candidate_end
        found = true
      }
      week += 1
    }
    assert_true(found)
    assert_true(bug_magnitude > 5.0e-5)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let schedule = @schedules.Schedule::new(
      start,
      end,
      @time.Period::new(3, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let forward_swap = @coupons_swaps.OvernightIndexedSwap::new(
      @swapbase.Payer,
      1.0,
      schedule,
      strike,
      day_counter,
      overnight,
      spread=0.0,
      lookback_days=lookback,
      observation_shift=true,
    )
    let reference = @core.CashFlows::npv(
        @swapbase.FixedVsFloatingSwap::floating_leg(forward_swap),
        curve.get(),
      ) -
      @core.CashFlows::npv(
        @swapbase.FixedVsFloatingSwap::fixed_leg(forward_swap),
        curve.get(),
      )
    let payer = @rates_options.Swaption::new(forward_swap, exercise)
    let receiver_swap = @coupons_swaps.OvernightIndexedSwap::new(
      @swapbase.Receiver,
      1.0,
      schedule,
      strike,
      day_counter,
      overnight,
      spread=0.0,
      lookback_days=lookback,
      observation_shift=true,
    )
    let receiver = @rates_options.Swaption::new(receiver_swap, exercise)
    payer.set_pricing_engine(engine)
    receiver.set_pricing_engine(engine)
    let parity = @valuation.Instrument::npv(payer) -
      @valuation.Instrument::npv(receiver)
    assert_true((parity - reference).abs() < 1.0e-5)
  })
}

///|
fn gsr_test_mc_curve(
  today : @time.Date,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let dates = [today]
  let rates = [0.02]
  for year in 1..<=15 {
    dates.push(today.add_period(@time.Period::new(year, @time.Years)))
    rates.push(0.02 + 0.015 * (1.0 - @math.exp(-year.to_double() / 4.0)))
  }
  let curve = @yield.InterpolatedZeroCurve::new(
    dates,
    rates,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn gsr_test_hw_discount_bond(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
  maturity : Double,
  x : Double,
  reversion : Double,
  volatility : Double,
) -> Double raise @base.QlError {
  let loading = (1.0 - @math.exp(-reversion * (maturity - t))) / reversion
  let shift = volatility *
    volatility /
    (2.0 * reversion * reversion) *
    (1.0 - @math.exp(-reversion * t)) *
    (1.0 - @math.exp(-reversion * t))
  let variance = volatility *
    volatility /
    (4.0 * reversion) *
    (1.0 - @math.exp(-2.0 * reversion * t))
  @yield.YieldTermStructure::discount_time(curve.get(), maturity) /
  @yield.YieldTermStructure::discount_time(curve.get(), t) *
  @math.exp(-loading * x - loading * shift - loading * loading * variance)
}

///|
priv struct GsrTestCashflows {
  fixed_amounts : Array[Double]
  fixed_base_bonds : Array[Double]
  fixed_loadings : Array[Double]
  floating_rate_amounts : Array[Double]
  floating_spread_amounts : Array[Double]
  floating_rate_start_bases : Array[Double]
  floating_rate_start_loadings : Array[Double]
  floating_rate_end_bases : Array[Double]
  floating_rate_end_loadings : Array[Double]
  floating_accrual_times : Array[Double]
  floating_pay_bases : Array[Double]
  floating_pay_loadings : Array[Double]
  swap_sign : Double
}

///|
fn gsr_test_bond_coefficients(
  curve : &@yield.YieldTermStructure,
  t : Double,
  maturity : Double,
  reversion : Double,
  volatility : Double,
) -> (Double, Double) raise @base.QlError {
  let loading = (1.0 - @math.exp(-reversion * (maturity - t))) / reversion
  let shift = volatility *
    volatility /
    (2.0 * reversion * reversion) *
    (1.0 - @math.exp(-reversion * t)) *
    (1.0 - @math.exp(-reversion * t))
  let variance = volatility *
    volatility /
    (4.0 * reversion) *
    (1.0 - @math.exp(-2.0 * reversion * t))
  let base = @yield.YieldTermStructure::discount_time(curve, maturity) /
    @yield.YieldTermStructure::discount_time(curve, t) *
    @math.exp(-loading * shift - loading * loading * variance)
  (base, loading)
}

///|
fn gsr_test_prepare_cashflows(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  swap : &@swapbase.FixedVsFloatingSwap,
  expiry : @time.Date,
  expiry_time : Double,
  reversion : Double,
  volatility : Double,
) -> GsrTestCashflows raise @base.QlError {
  let fixed_amounts : Array[Double] = []
  let fixed_base_bonds : Array[Double] = []
  let fixed_loadings : Array[Double] = []
  for cashflow in @swapbase.FixedVsFloatingSwap::fixed_leg(swap) {
    let coupon = match @core.as_fixed_rate_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("unsupported fixed cashflow")
    }
    @base.ql_require(
      @core.Coupon::accrual_start_date(coupon) >= expiry,
      "fixed coupon starts before exercise",
    )
    let pay_time = @curvebase.TermStructure::time_from_reference(
      curve.get(),
      @core.Coupon::date(coupon),
    )
    let (base, loading) = gsr_test_bond_coefficients(
      curve.get(),
      expiry_time,
      pay_time,
      reversion,
      volatility,
    )
    fixed_amounts.push(coupon.amount())
    fixed_base_bonds.push(base)
    fixed_loadings.push(loading)
  }

  let floating_rate_amounts : Array[Double] = []
  let floating_spread_amounts : Array[Double] = []
  let floating_rate_start_bases : Array[Double] = []
  let floating_rate_start_loadings : Array[Double] = []
  let floating_rate_end_bases : Array[Double] = []
  let floating_rate_end_loadings : Array[Double] = []
  let floating_accrual_times : Array[Double] = []
  let floating_pay_bases : Array[Double] = []
  let floating_pay_loadings : Array[Double] = []
  let forwarding_curve = @indexes.ForwardingTermStructure::get(
    @indexes.IborIndex::forwarding_term_structure(
      @swapbase.FixedVsFloatingSwap::ibor_index(swap),
    ),
  )
  for cashflow in @swapbase.FixedVsFloatingSwap::floating_leg(swap) {
    let coupon = match @coupons_swaps.as_floating_rate_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("unsupported floating cashflow")
    }
    @base.ql_require(
      @core.Coupon::accrual_start_date(coupon) >= expiry,
      "floating coupon starts before exercise",
    )
    let (start_date, end_date, accrual_time) = match
      @coupons_swaps.as_overnight_indexed_coupon(cashflow) {
      Some(overnight) => {
        let use_shifted_dates = overnight.applyObservationShift() &&
          @coupons_swaps.FloatingRateCoupon::fixingDays(overnight) > 0
        let start_dates = if use_shifted_dates {
          overnight.valueDates()
        } else {
          overnight.interestDates()
        }
        let day_counter = @indexes.InterestRateIndex::day_counter(
          @coupons_swaps.FloatingRateCoupon::index(overnight),
        )
        let start_date = start_dates[0]
        let end_date = start_dates[start_dates.length() - 1]
        (start_date, end_date, day_counter.year_fraction(start_date, end_date))
      }
      None => {
        let ibor = match @coupons_swaps.as_ibor_coupon(cashflow) {
          Some(ibor) => ibor
          None => @base.ql_fail("unsupported floating coupon")
        }
        let start_date = @coupons_swaps.IborCoupon::fixingValueDate(ibor)
        let end_date = @coupons_swaps.IborCoupon::fixingMaturityDate(ibor)
        (
          start_date,
          end_date,
          @coupons_swaps.IborCoupon::spanningTimeIndexMaturity(ibor),
        )
      }
    }
    let start_time = @curvebase.TermStructure::time_from_reference(
      curve.get(),
      start_date,
    )
    let end_time = @curvebase.TermStructure::time_from_reference(
      curve.get(),
      end_date,
    )
    let pay_time = @curvebase.TermStructure::time_from_reference(
      curve.get(),
      @core.Coupon::date(coupon),
    )
    let (start_base, start_loading) = gsr_test_bond_coefficients(
      forwarding_curve, expiry_time, start_time, reversion, volatility,
    )
    let (end_base, end_loading) = gsr_test_bond_coefficients(
      forwarding_curve, expiry_time, end_time, reversion, volatility,
    )
    let (pay_base, pay_loading) = gsr_test_bond_coefficients(
      curve.get(),
      expiry_time,
      pay_time,
      reversion,
      volatility,
    )
    let amount_factor = @core.Coupon::nominal(coupon) *
      @core.Coupon::accrual_period(coupon)
    floating_rate_amounts.push(
      amount_factor * @coupons_swaps.FloatingRateCoupon::gearing(coupon),
    )
    floating_spread_amounts.push(
      amount_factor * @coupons_swaps.FloatingRateCoupon::spread(coupon),
    )
    floating_rate_start_bases.push(start_base)
    floating_rate_start_loadings.push(start_loading)
    floating_rate_end_bases.push(end_base)
    floating_rate_end_loadings.push(end_loading)
    floating_accrual_times.push(accrual_time)
    floating_pay_bases.push(pay_base)
    floating_pay_loadings.push(pay_loading)
  }
  {
    fixed_amounts,
    fixed_base_bonds,
    fixed_loadings,
    floating_rate_amounts,
    floating_spread_amounts,
    floating_rate_start_bases,
    floating_rate_start_loadings,
    floating_rate_end_bases,
    floating_rate_end_loadings,
    floating_accrual_times,
    floating_pay_bases,
    floating_pay_loadings,
    swap_sign: if @swapbase.FixedVsFloatingSwap::type_(swap) == @swapbase.Payer {
      1.0
    } else {
      -1.0
    },
  }
}

///|
fn gsr_test_prepared_payoff(
  prepared : GsrTestCashflows,
  x : Double,
  path_discount : Double,
) -> Double {
  let mut fixed_npv = 0.0
  for index in 0..<prepared.fixed_amounts.length() {
    fixed_npv += prepared.fixed_amounts[index] *
      prepared.fixed_base_bonds[index] *
      @math.exp(-prepared.fixed_loadings[index] * x)
  }
  let mut floating_npv = 0.0
  for index in 0..<prepared.floating_rate_amounts.length() {
    let start_bond = prepared.floating_rate_start_bases[index] *
      @math.exp(-prepared.floating_rate_start_loadings[index] * x)
    let end_bond = prepared.floating_rate_end_bases[index] *
      @math.exp(-prepared.floating_rate_end_loadings[index] * x)
    let rate = (start_bond / end_bond - 1.0) /
      prepared.floating_accrual_times[index]
    let amount = prepared.floating_rate_amounts[index] * rate +
      prepared.floating_spread_amounts[index]
    let pay_bond = prepared.floating_pay_bases[index] *
      @math.exp(-prepared.floating_pay_loadings[index] * x)
    floating_npv += amount * pay_bond
  }
  let exercise_value = prepared.swap_sign * (floating_npv - fixed_npv)
  path_discount * (if exercise_value > 0.0 { exercise_value } else { 0.0 })
}

///|
fn gsr_test_hull_white_monte_carlo(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  reversion : Double,
  volatility : Double,
  swap : &@swapbase.FixedVsFloatingSwap,
  expiry : @time.Date,
  sample_pairs~ : Int32 = 65536,
) -> Double raise @base.QlError {
  let expiry_time = @curvebase.TermStructure::time_from_reference(
    curve.get(),
    expiry,
  )
  let variance_x = volatility *
    volatility /
    (2.0 * reversion) *
    (1.0 - @math.exp(-2.0 * reversion * expiry_time))
  let variance_integral = volatility *
    volatility /
    (reversion * reversion) *
    (
      expiry_time -
      2.0 * (1.0 - @math.exp(-reversion * expiry_time)) / reversion +
      (1.0 - @math.exp(-2.0 * reversion * expiry_time)) / (2.0 * reversion)
    )
  let covariance = volatility *
    volatility /
    (2.0 * reversion * reversion) *
    (1.0 - @math.exp(-reversion * expiry_time)) *
    (1.0 - @math.exp(-reversion * expiry_time))
  let std_dev_x = variance_x.sqrt()
  let integral_loading = covariance / std_dev_x
  let residual_std_dev = (variance_integral -
  integral_loading * integral_loading).sqrt()
  let prepared = gsr_test_prepare_cashflows(
    curve, swap, expiry, expiry_time, reversion, volatility,
  )
  let initial_discount = @yield.YieldTermStructure::discount_time(
    curve.get(),
    expiry_time,
  )
  let sobol = @randomnumbers.SobolRsg::new(
    2,
    seed=42UL,
    direction_integers=@randomnumbers.JoeKuoD7,
  )
  let inverse_normal = @distributions.InverseCumulativeNormal::new()
  let mut sum = 0.0
  for _ in 0..<sample_pairs {
    let sequence = sobol.nextSequence().value
    let z1 = inverse_normal.evaluate(sequence[0])
    let z2 = inverse_normal.evaluate(sequence[1])
    let x = std_dev_x * z1
    let integral = integral_loading * z1 + residual_std_dev * z2
    let path_discount = initial_discount *
      @math.exp(-integral - 0.5 * variance_integral)
    sum += gsr_test_prepared_payoff(prepared, x, path_discount)
    sum += gsr_test_prepared_payoff(
      prepared,
      -x,
      initial_discount * @math.exp(integral - 0.5 * variance_integral),
    )
  }
  sum / (2.0 * sample_pairs.to_double())
}

///|
fn gsr_test_coupon_date(
  cashflow : &@core.CashFlow,
) -> @time.Date raise @base.QlError {
  let coupon = match @core.CashFlow::as_coupon(cashflow) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected coupon cashflow")
  }
  @core.Coupon::date(coupon)
}

///|
fn gsr_test_fair_rate(
  swap : &@swapbase.FixedVsFloatingSwap,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Double raise @base.QlError {
  let mut floating_value = 0.0
  for cashflow in @swapbase.FixedVsFloatingSwap::floating_leg(swap) {
    floating_value += @core.CashFlow::amount(cashflow) *
      @yield.YieldTermStructure::discount(
        curve.get(),
        gsr_test_coupon_date(cashflow),
      )
  }
  let mut fixed_annuity = 0.0
  for cashflow in @swapbase.FixedVsFloatingSwap::fixed_leg(swap) {
    let coupon = match cashflow.as_coupon() {
      Some(coupon) => coupon
      None => @base.ql_fail("unsupported fixed cashflow")
    }
    fixed_annuity += @core.Coupon::nominal(coupon) *
      @core.Coupon::accrual_period(coupon) *
      @yield.YieldTermStructure::discount(
        curve.get(),
        gsr_test_coupon_date(cashflow),
      )
  }
  floating_value / fixed_annuity
}

///|
fn gsr_test_check_ibor_swaption_mc() -> Unit raise {
  let today = @time.Date::new(2025, 6, 30)
  @observe.Settings::set(evaluation_date=Some(today))
  let curve = gsr_test_mc_curve(today)
  let reversion = 0.03
  let volatility = 0.009
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let index = @indexes.IborIndex::new(
    "Euribor",
    @time.Period::new(6, @time.Months),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    true,
    @daycounters.Actual360::new().to_day_counter(),
    forwarding=curve,
  )
  let expiry = calendar.adjust(
    today.add_period(@time.Period::new(2, @time.Years)),
  )
  let start = calendar.advance(expiry, 2, @time.Days)
  let end = calendar.advance(start, 5, @time.Years)
  let fixed_schedule = @schedules.Schedule::new(
    start,
    end,
    @time.Period::new(1, @time.Years),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
  let floating_schedule = @schedules.Schedule::new(
    start,
    end,
    @time.Period::new(6, @time.Months),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
  let fixed_day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let floating_day_counter = @daycounters.Actual360::new().to_day_counter()
  let probe = @coupons_swaps.VanillaSwap::new(
    @swapbase.Payer,
    1.0,
    fixed_schedule,
    0.0,
    fixed_day_counter,
    floating_schedule,
    index,
    0.0,
    floating_day_counter,
  )
  let fixed_rate = gsr_test_fair_rate(probe, curve)
  let swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.Payer,
    1.0,
    fixed_schedule,
    fixed_rate,
    fixed_day_counter,
    floating_schedule,
    index,
    0.0,
    floating_day_counter,
  )
  let model = @gaussian.Gsr::new(
    curve,
    [],
    [volatility],
    reversion,
    numeraire_time=12.0,
  )
  let exercise = @valuation.EuropeanExercise::new(expiry)
  let swaption = @rates_options.Swaption::new(swap, exercise)
  let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
    model,
    integration_points=128,
    std_devs=8.0,
  )
  swaption.set_pricing_engine(engine)
  let calculated = @valuation.Instrument::npv(swaption)
  let expected = gsr_test_hull_white_monte_carlo(
    curve, reversion, volatility, swap, expiry,
  )
  assert_true((calculated - expected).abs() < 2.0e-6)
}

///|
fn gsr_test_check_sofr_swaption_mc(
  payment_lag : Int32,
  lookback_days : Int32,
  apply_observation_shift : Bool,
) -> Unit raise {
  let today = @time.Date::new(2025, 6, 30)
  @observe.Settings::set(evaluation_date=Some(today))
  let curve = gsr_test_mc_curve(today)
  let reversion = 0.03
  let volatility = 0.009
  let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
  let calendar = @curvebase.Index::fixing_calendar(overnight)
  let expiry = calendar.adjust(
    today.add_period(@time.Period::new(2, @time.Years)),
  )
  let start = calendar.advance(expiry, 10, @time.Days)
  let end = calendar.advance(start, 5, @time.Years)
  let schedule = @schedules.Schedule::new(
    start,
    end,
    @time.Period::new(1, @time.Years),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let probe = @coupons_swaps.OvernightIndexedSwap::new(
    @swapbase.Payer,
    1.0,
    schedule,
    0.0,
    day_counter,
    overnight,
    spread=0.0,
    payment_lag~,
    payment_adjustment=@time.Following,
    payment_calendar=calendar,
    averaging_method=@core.Compound,
    lookback_days~,
    observation_shift=apply_observation_shift,
  )
  let fixed_rate = gsr_test_fair_rate(probe, curve)
  let swap = @coupons_swaps.OvernightIndexedSwap::new(
    @swapbase.Payer,
    1.0,
    schedule,
    fixed_rate,
    day_counter,
    overnight,
    spread=0.0,
    payment_lag~,
    payment_adjustment=@time.Following,
    payment_calendar=calendar,
    averaging_method=@core.Compound,
    lookback_days~,
    observation_shift=apply_observation_shift,
  )
  let first_coupon = match
    @coupons_swaps.as_overnight_indexed_coupon(swap.overnight_leg()[0]) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected overnight coupon")
  }
  @base.ql_require(
    first_coupon.valueDates()[0] > expiry,
    "observation period must start after exercise",
  )
  let expected_rate_start = if lookback_days == 0 {
    @core.Coupon::accrual_start_date(first_coupon)
  } else {
    calendar.advance(
      @core.Coupon::accrual_start_date(first_coupon),
      -lookback_days,
      @time.Days,
    )
  }
  let expected_payment = calendar.advance(
    @core.Coupon::accrual_end_date(first_coupon),
    payment_lag,
    @time.Days,
    convention=@time.Following,
  )
  assert_eq(first_coupon.valueDates()[0], expected_rate_start)
  assert_eq(@core.Coupon::date(first_coupon), expected_payment)

  let model = @gaussian.Gsr::new(
    curve,
    [],
    [volatility],
    reversion,
    numeraire_time=12.0,
  )
  let exercise = @valuation.EuropeanExercise::new(expiry)
  let swaption = @rates_options.Swaption::new(swap, exercise)
  swaption.set_pricing_engine(
    @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=128,
      std_devs=8.0,
    ),
  )
  let calculated = @valuation.Instrument::npv(swaption)
  let expected = gsr_test_hull_white_monte_carlo(
    curve, reversion, volatility, swap, expiry,
  )
  assert_true((calculated - expected).abs() < 2.0e-6)
}

///|
test "gsr.cpp::testGsrIborSwaptionAgainstMonteCarlo" {
  @observe.with_saved_settings(fn() raise { gsr_test_check_ibor_swaption_mc() })
}

///|
test "gsr.cpp::testGsrSofrSwaptionAgainstMonteCarlo" {
  @observe.with_saved_settings(fn() raise {
    gsr_test_check_sofr_swaption_mc(0, 0, false)
  })
}

///|
test "gsr.cpp::testGsrSofrPaymentLagSwaptionAgainstMonteCarlo" {
  @observe.with_saved_settings(fn() raise {
    gsr_test_check_sofr_swaption_mc(2, 0, false)
  })
}

///|
test "gsr.cpp::testGsrSofrObservationLagSwaptionAgainstMonteCarlo" {
  @observe.with_saved_settings(fn() raise {
    gsr_test_check_sofr_swaption_mc(0, 5, true)
  })
}

///|
test "gsr.cpp::testGsrSofrPaymentAndObservationLagSwaptionAgainstMonteCarlo" {
  @observe.with_saved_settings(fn() raise {
    gsr_test_check_sofr_swaption_mc(2, 5, true)
  })
}
