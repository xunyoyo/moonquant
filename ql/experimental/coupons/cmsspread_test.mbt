// Ported from QuantLib v1.44 test-suite/cmsspread.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Peter Caspers

///|
fn cms_spread_test_curve(
  today : @time.Date,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  curve.link_to(
    Some(
      @yield.FlatForward::with_rate(
        today,
        0.02,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  curve
}

///|
fn cms_spread_test_indexes(
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> (
  &@coupons_swaps.SwapIndex,
  &@coupons_swaps.SwapIndex,
  @coupons_swaps.SwapSpreadIndex,
) raise @base.QlError {
  let long : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
    @time.Period::new(10, Years),
    forwarding=curve,
    discounting=curve,
  )
  let short : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
    @time.Period::new(2, Years),
    forwarding=curve,
    discounting=curve,
  )
  (long, short, @coupons_swaps.SwapSpreadIndex::new("cms10y2y", long, short))
}

///|
fn cms_spread_vol_handle(
  surface : &@swaption.SwaptionVolatilityStructure,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let handle = @observe.Handle::new(v => @observe.Observable::node(v))
  handle.link_to(Some(surface))
  handle
}

///|
fn cms_spread_clear_fixings(
  long : &@coupons_swaps.SwapIndex,
  short : &@coupons_swaps.SwapIndex,
) -> Unit raise @base.QlError {
  @curvebase.Index::clear_fixings(long)
  @curvebase.Index::clear_fixings(short)
}

///|
fn assert_missing_spread_fixing(
  index : @coupons_swaps.SwapSpreadIndex,
  date : @time.Date,
) -> Unit raise {
  let result : Result[Double, @base.QlError] = Ok(
    @indexes.InterestRateIndex::fixing(index, date),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(_))
}

///|
test "cmsspread.cpp::testFixings" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 23)
    @observe.Settings::set(
      evaluation_date=Some(today),
      enforces_todays_historic_fixings=false,
    )
    let (long, short, spread) = cms_spread_test_indexes(
      cms_spread_test_curve(today),
    )
    cms_spread_clear_fixings(long, short)
    defer (cms_spread_clear_fixings(long, short) catch { _ => () })
    let check_spread : (@time.Date) -> Unit raise = date => {
      assert_eq(
        @indexes.InterestRateIndex::fixing(spread, date),
        @indexes.InterestRateIndex::fixing(long, date) -
        @indexes.InterestRateIndex::fixing(short, date),
      )
    }
    assert_missing_spread_fixing(spread, today.sub_days(1))
    ignore(@indexes.InterestRateIndex::fixing(spread, today))
    check_spread(today)
    @curvebase.Index::add_fixing(long, today, 0.05)
    check_spread(today)
    @curvebase.Index::add_fixing(short, today, 0.04)
    check_spread(today)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    check_spread(calendar.adjust(today.add_period(@time.Period::new(1, Years))))
    cms_spread_clear_fixings(long, short)
    @observe.Settings::set(enforces_todays_historic_fixings=true)
    assert_missing_spread_fixing(spread, today)
    @curvebase.Index::add_fixing(long, today, 0.05)
    assert_missing_spread_fixing(spread, today)
    @curvebase.Index::add_fixing(short, today, 0.04)
    check_spread(today)
  })
}

///|
fn cms_spread_mc_reference(
  first : &@coupons_swaps.FloatingRateCoupon,
  second : &@coupons_swaps.FloatingRateCoupon,
  vol : &@swaption.SwaptionVolatilityStructure,
  correlation : Double,
  bounds : Array[(Double, Double)],
) -> Array[Double] raise {
  let fixing1 = first.fixingDate()
  let fixing2 = second.fixingDate()
  let tenor1 = @indexes.InterestRateIndex::tenor(first.index())
  let tenor2 = @indexes.InterestRateIndex::tenor(second.index())
  let atm1 = first.indexFixing()
  let atm2 = second.indexFixing()
  let var1 = vol.black_variance_date_tenor(fixing1, tenor1, atm1)
  let var2 = vol.black_variance_date_tenor(fixing2, tenor2, atm2)
  let covariance = (var1 * var2).sqrt() * correlation
  let root = @optimization.pseudoSqrt(
    @linear_algebra.Matrix::from_rows([[var1, covariance], [covariance, var2]]),
  )
  let adjusted1 = first.adjustedFixing()
  let adjusted2 = second.adjustedFixing()
  let lognormal = vol.volatility_type() == @volatility.ShiftedLognormal
  let (shift1, shift2, mean1, mean2) = if lognormal {
    let shift1 = vol.shift_date_tenor(fixing1, tenor1)
    let shift2 = vol.shift_date_tenor(fixing2, tenor2)
    (
      shift1,
      shift2,
      @core_math.ln((adjusted1 + shift1) / (atm1 + shift1)) - 0.5 * var1,
      @core_math.ln((adjusted2 + shift2) / (atm2 + shift2)) - 0.5 * var2,
    )
  } else {
    (0.0, 0.0, adjusted1, adjusted2)
  }
  let c00 = root[(0, 0)]
  let c01 = root[(0, 1)]
  let c10 = root[(1, 0)]
  let c11 = root[(1, 1)]
  let inverse = @distributions.InverseCumulativeNormal::new()
  let sobol = @randomnumbers.SobolRsg::new(2, seed=42UL)
  let samples = 1000000
  let sums = Array::make(bounds.length(), 0.0)
  for _ in 0..<samples {
    let seq = sobol.nextSequence().value
    let w1 = inverse.evaluate(seq[0])
    let w2 = inverse.evaluate(seq[1])
    let z1 = c00 * w1 + c01 * w2 + mean1
    let z2 = c10 * w1 + c11 * w2 + mean2
    let spread = if lognormal {
      (atm1 + shift1) * @core_math.exp(z1) -
      shift1 -
      ((atm2 + shift2) * @core_math.exp(z2) - shift2)
    } else {
      z1 - z2
    }
    for i, (cap, floor) in bounds {
      sums[i] += spread.max(floor).min(cap)
    }
  }
  sums.map(sum => sum / samples.to_double())
}

///|
test "cmsspread.cpp::testCouponPricing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 23)
    @observe.Settings::set(
      evaluation_date=Some(today),
      enforces_todays_historic_fixings=false,
    )
    let curve = cms_spread_test_curve(today)
    let (long, short, spread_index) = cms_spread_test_indexes(curve)
    cms_spread_clear_fixings(long, short)
    defer (cms_spread_clear_fixings(long, short) catch { _ => () })
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let actual365 = @daycounters.Actual365Fixed::new().to_day_counter()
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let value_date = @indexes.InterestRateIndex::value_date(spread_index, today)
    let pay_date = value_date.add_period(@time.Period::new(1, Years))
    let today_first = @coupons_swaps.CmsCouponBase::new(
      pay_date,
      10000.0,
      value_date,
      pay_date,
      @indexes.InterestRateIndex::fixing_days(long),
      long,
      day_counter=actual360,
    )
    let today_second = @coupons_swaps.CmsCouponBase::new(
      pay_date,
      10000.0,
      value_date,
      pay_date,
      @indexes.InterestRateIndex::fixing_days(short),
      short,
      day_counter=actual360,
    )
    let today_spread = @coupons_swaps.CmsSpreadCoupon::new(
      pay_date,
      10000.0,
      value_date,
      pay_date,
      @indexes.InterestRateIndex::fixing_days(spread_index),
      spread_index,
      day_counter=actual360,
    )
    assert_eq(
      @coupons_swaps.FloatingRateCoupon::fixingDate(today_spread),
      today,
    )
    let start = @time.Date::new(2028, 2, 23)
    let end = @time.Date::new(2029, 2, 23)
    let first = @coupons_swaps.CmsCouponBase::new(
      end,
      10000.0,
      start,
      end,
      2,
      long,
      day_counter=actual360,
    )
    let second = @coupons_swaps.CmsCouponBase::new(
      end,
      10000.0,
      start,
      end,
      2,
      short,
      day_counter=actual360,
    )
    let no_strike : Double = @base.null()
    let maximum = @base.QL_MAX_REAL
    let strikes = [
      (no_strike, no_strike),
      (0.03, no_strike),
      (no_strike, 0.01),
      (0.03, 0.01),
    ]
    let bounds = [
      (maximum, -maximum),
      (0.03, -maximum),
      (maximum, 0.01),
      (0.03, 0.01),
    ]
    let coupons = []
    for (cap, floor) in strikes {
      let underlying = @coupons_swaps.CmsSpreadCoupon::new(
        end,
        10000.0,
        start,
        end,
        2,
        spread_index,
        day_counter=actual360,
      )
      coupons.push(
        @coupons_swaps.CappedFlooredCmsSpreadCoupon::new(
          underlying,
          cap~,
          floor~,
        ),
      )
    }
    let reversion = @quotes.make_quote_handle(0.01)
    let correlation = @quotes.make_quote_handle(0.6)
    let models = [
      (@volatility.ShiftedLognormal, 0.20, 0.0),
      (@volatility.ShiftedLognormal, 0.10, 0.01),
      (@volatility.Normal, 0.0075, 0.01),
    ]
    for row, (model, sigma, shift) in models {
      let surface = @swaption.ConstantSwaptionVolatility::with_reference_date(
        today,
        calendar,
        Following,
        sigma,
        actual365,
        volatility_type=model,
        shift~,
      )
      let cms = @cms_pricers.LinearTsrPricer::new(
        cms_spread_vol_handle(surface),
        reversion,
        coupon_discount_curve=curve,
      )
      let pricer = @coupons.LognormalCmsSpreadPricer::new(
        cms,
        correlation,
        coupon_discount_curve=curve,
        integration_points=32,
      )
      if row == 0 {
        @coupons_swaps.FloatingRateCoupon::setPricer(today_first, cms)
        @coupons_swaps.FloatingRateCoupon::setPricer(today_second, cms)
        @coupons_swaps.FloatingRateCoupon::setPricer(today_spread, pricer)
        let check_today = () => {
          @testkit.assert_close_percent(
            @coupons_swaps.FloatingRateCoupon::rate(today_spread),
            @coupons_swaps.FloatingRateCoupon::rate(today_first) -
            @coupons_swaps.FloatingRateCoupon::rate(today_second),
            100.0 * @base.QL_EPSILON,
          )
        }
        check_today()
        @curvebase.Index::add_fixing(long, today, 0.05)
        check_today()
        @curvebase.Index::add_fixing(short, today, 0.03)
        check_today()
        cms_spread_clear_fixings(long, short)
      }
      @coupons_swaps.FloatingRateCoupon::setPricer(first, cms)
      @coupons_swaps.FloatingRateCoupon::setPricer(second, cms)
      for coupon in coupons {
        @coupons_swaps.FloatingRateCoupon::setPricer(coupon, pricer)
      }
      // Every original payoff restarts the Sobol sequence with the same seed.
      // Reuse each draw across all four payoff accumulators.
      let expected = cms_spread_mc_reference(
        first,
        second,
        surface,
        correlation.get().value(),
        bounds,
      )
      for i, coupon in coupons {
        @testkit.assert_golden(
          @coupons_swaps.FloatingRateCoupon::rate(coupon),
          expected[i],
          atol=1.0e-6,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "CMS spread pricer converts cube smiles and requires inheritance for ATM surfaces" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 23)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = cms_spread_test_curve(today)
    let (long, short, index) = cms_spread_test_indexes(curve)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let atm = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      calendar,
      Following,
      0.20,
      day_counter,
    )
    let tenor1 = @time.Period::new(10, Years)
    let tenor2 = @time.Period::new(2, Years)
    let cube = @swaption_cube.InterpolatedSwaptionVolatilityCube::new(
      cms_spread_vol_handle(atm),
      [@time.Period::new(1, Years), @time.Period::new(3, Years)],
      [tenor2, tenor1],
      [-0.005, 0.0, 0.005],
      Array::makei(4, _ => [0.01, 0.0, 0.01].map(@quotes.make_quote_handle)),
      long,
      short,
      false,
    )
    assert_true(@swaption_cube.as_swaption_volatility_cube(cube) is Some(_))
    assert_true(@swaption_cube.as_swaption_volatility_cube(atm) is None)
    let start = @time.Date::new(2020, 2, 25)
    let end = @time.Date::new(2021, 2, 25)
    let spread = @coupons_swaps.CmsSpreadCoupon::new(
      end,
      10000.0,
      start,
      end,
      2,
      index,
      day_counter~,
    )
    let reversion = @quotes.make_quote_handle(0.01)
    let correlation = @quotes.make_quote_handle(0.6)
    let atm_cms = @cms_pricers.LinearTsrPricer::new(
      cms_spread_vol_handle(atm),
      reversion,
      coupon_discount_curve=curve,
    )
    let atm_pricer = @coupons.LognormalCmsSpreadPricer::new(
      atm_cms,
      correlation,
      coupon_discount_curve=curve,
      volatility_type=@volatility.Normal,
    )
    let result = Ok(
      @coupons_swaps.FloatingRateCouponPricer::initialize(atm_pricer, spread),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(_))
    let cms = @cms_pricers.LinearTsrPricer::new(
      cms_spread_vol_handle(cube),
      reversion,
      coupon_discount_curve=curve,
    )
    let pricer = @coupons.LognormalCmsSpreadPricer::new(
      cms,
      correlation,
      coupon_discount_curve=curve,
      volatility_type=@volatility.Normal,
    )
    @coupons_swaps.FloatingRateCouponPricer::initialize(pricer, spread)
    let fixing = @coupons_swaps.FloatingRateCoupon::fixingDate(spread)
    let vol1 = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
      cube, fixing, tenor1,
    ).volatility_as(
      @indexes.InterestRateIndex::fixing(long, fixing),
      @volatility.Normal,
    )
    let vol2 = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
      cube, fixing, tenor2,
    ).volatility_as(
      @indexes.InterestRateIndex::fixing(short, fixing),
      @volatility.Normal,
    )
    let time = @curvebase.TermStructure::time_from_reference(cube, fixing)
    let forward = @coupons_swaps.FloatingRateCouponPricer::swapletRate(pricer)
    let strike = 0.002
    let expected = @formulas.bachelier_black_formula(
      @valuation.Call,
      strike,
      forward,
      (time * (vol1 * vol1 + vol2 * vol2 - 2.0 * 0.6 * vol1 * vol2)).sqrt(),
    )
    @testkit.assert_golden(
      @coupons_swaps.FloatingRateCouponPricer::capletRate(pricer, strike),
      expected,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}
