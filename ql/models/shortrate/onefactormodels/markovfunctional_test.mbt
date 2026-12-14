// Regression tests for Markov functional calibration and market updates.

///|
fn markov_test_index(
  tenor : @time.Period,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @indexes.IborIndex::new(
    "Markov test Ibor",
    tenor,
    0,
    @currencies.usd_currency(),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.Unadjusted,
    false,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding=curve,
  )
}

///|
test "Markov settings preserve QuantLib flag validation order" {
  let kahale = @onefactormodels.Adjustments::KahaleSmile.mask()
  let sabr = @onefactormodels.Adjustments::SabrSmile.mask()
  let custom = @onefactormodels.Adjustments::CustomSmile.mask()
  let interpolate = @onefactormodels.Adjustments::KahaleInterpolation.mask()
  let settings = @onefactormodels.ModelSettings::new(
    adjustments=interpolate | sabr,
  )
  // v1.44's disjunction accepts exactly two smile flags after adding Kahale.
  settings.validate()
  assert_eq(settings.adjustments, kahale | interpolate | sabr)
  ignore(settings.add_adjustment(custom))
  let validation = Ok(settings.validate()) catch { error => Err(error) }
  assert_true(
    validation is Err(@base.Requirement(message)) &&
    message.has_prefix("Only one"),
  )
}

///|
priv struct MarkovVolatilityHelper {
  model : @onefactormodels.MarkovFunctional
}

///|
impl @models.CalibrationHelper for MarkovVolatilityHelper with fn calibration_error(
  self,
) {
  self.model.volatility()[1] - 0.02
}

///|
priv struct MarkovCalibrationProbe {}

///|
impl @optimization.OptimizationMethod for MarkovCalibrationProbe with fn minimize(
  _,
  problem,
  _,
) raise {
  let params = problem.current_value()
  assert_eq(params.length(), 1)
  assert_eq(params[0], 0.01)
  params[0] = 0.02
  assert_true(problem.value(params).abs() < 1.0e-14)
  problem.set_current_value(params)
  @optimization.StationaryPoint
}

///|
test "Markov caplet fit and parameter calibration update the same state process" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, day_counter,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let index = markov_test_index(
      @time.Period::new(3, @time.Months),
      curve_handle,
    )
    let vol_quote = @quotes.SimpleQuote::new(Some(0.20))
    let vol : &@optionlet.OptionletVolatilityStructure = @optionlet.ConstantOptionletVolatility::with_reference_date_quote(
      today,
      @indexes.InterestRateIndex::fixing_calendar(index),
      @time.Unadjusted,
      @quotes.quote_handle(vol_quote),
      day_counter,
    )
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let settings = @onefactormodels.ModelSettings::new()
    let concrete = @onefactormodels.MarkovFunctional::with_caplets(
      curve_handle,
      0.0,
      [expiry],
      [0.005, 0.01],
      vol_handle,
      [expiry],
      index,
      model_settings=settings,
    )
    let model : &@onefactormodels.Gaussian1dModel = concrete
    let process = model.state_process()
    assert_eq(concrete.numeraire_date(), @time.Date::new(2026, 4, 2))
    assert_true(
      (model.numeraire(0.0) - curve.discount(concrete.numeraire_date())).abs() <
      1.0e-14,
    )
    assert_true((model.zerobond(1.0) - curve.discount(expiry)).abs() < 1.0e-14)
    let region = concrete.arbitrage_indices()
    assert_eq(region.length(), 1)
    concrete.force_arbitrage_indices(region)
    assert_eq(concrete.arbitrage_indices(), region)
    let before = concrete.model_outputs()
    let atm_index = before.smile_strikes[0].search(before.atm[0]).unwrap()
    assert_true(
      (before.model_call_premium[0][atm_index] -
      before.market_call_premium[0][atm_index]).abs() <
      1.0e-5,
    )
    assert_true(
      (before.model_put_premium[0][atm_index] -
      before.market_put_premium[0][atm_index]).abs() <
      1.0e-5,
    )
    assert_true(before.format().contains("Volatility smile fit"))
    assert_eq(process.diffusion(1.25, 0.0), 0.01)
    let calibrated : &@models.CalibratedModel = concrete
    let helper : &@models.CalibrationHelper = MarkovVolatilityHelper::{
      model: concrete,
    }
    calibrated.calibrate(
      [helper],
      MarkovCalibrationProbe::{ },
      @optimization.EndCriteria::new(20, 5, 1.0e-6, 1.0e-6, 1.0e-6),
    )
    assert_eq(concrete.volatility()[0], 0.005)
    assert_eq(process.diffusion(1.25, 0.0), 0.02)
    assert_true(physical_equal(process, model.state_process()))
    vol_quote.set_value(0.25)
    let after = concrete.model_outputs()
    assert_true(
      after.market_call_premium[0][atm_index] >
      before.market_call_premium[0][atm_index],
    )
    // v1.44 appends these diagnostics after each dirty calculation.
    assert_eq(after.atm.length(), 2)
    assert_eq(after.annuity.length(), 2)
    assert_eq(before.atm.length(), 1)
    concrete.force_arbitrage_indices([])
    let new_reference = today.add_days(1)
    let relinked : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      new_reference, 0.04, day_counter,
    )
    let discount = relinked.discount(concrete.numeraire_date())
    let expected_variance = 0.02 * 0.02 * 0.001
    let discount_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    discount_handle.link_to(Some(curve))
    let queries : Array[() -> Unit raise] = [
      () => {
        let old_time = @curvebase.TermStructure::time_from_reference(
          curve,
          concrete.numeraire_date(),
        )
        assert_true(
          (concrete.numeraire_time() - old_time + 1.0 / 365.0).abs() < 1.0e-14,
        )
      },
      () => assert_true((model.numeraire(0.0) - discount).abs() < 1.0e-14),
      () => {
        assert_true(
          (model.numeraire_date(new_reference) - discount).abs() < 1.0e-14,
        )
      },
      () => {
        let end = @curvebase.TermStructure::time_from_reference(
          relinked,
          concrete.numeraire_date(),
        )
        assert_true(
          (model.numeraire(0.0, yts=discount_handle) - curve.discount_time(end)).abs() <
          1.0e-14,
        )
      },
      () => assert_eq(process.diffusion(0.999, 0.0), 0.02),
      () => {
        assert_true(
          (process.variance(0.999, 0.0, 0.001) - expected_variance).abs() <
          1.0e-14,
        )
      },
      () => {
        assert_true(
          (process.std_deviation(0.999, 0.0, 0.001) - expected_variance.sqrt()).abs() <
          1.0e-14,
        )
      },
    ]
    for query in queries {
      // Each query sees the relink first, with the old curve's state cached.
      curve_handle.link_to(Some(curve))
      ignore(concrete.arbitrage_indices())
      assert_eq(process.diffusion(0.999, 0.0), 0.005)
      curve_handle.link_to(Some(relinked))
      query()
    }
    let updated = concrete.model_outputs()
    assert_true((updated.market_zero_rate[0] - 0.04).abs() < 1.0e-12)
    assert_eq(process.diffusion(0.999, 0.0), 0.02)
    assert_true(
      (model.numeraire(0.0) - relinked.discount(concrete.numeraire_date())).abs() <
      1.0e-14,
    )
  })
}

///|
test "Markov frozen recalculation refreshes step times on an unobserved moving curve" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0, calendar, 0.03, dc,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve), register_as_observer=false)
    let index = markov_test_index(
      @time.Period::new(3, @time.Months),
      curve_handle,
    )
    let vol : &@optionlet.OptionletVolatilityStructure = @optionlet.ConstantOptionletVolatility::with_reference_date(
      today,
      calendar,
      @time.Unadjusted,
      0.20,
      dc,
    )
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let build = fn() raise {
      @onefactormodels.MarkovFunctional::with_caplets(
        curve_handle,
        0.0,
        [expiry],
        [0.005, 0.02],
        vol_handle,
        [expiry],
        index,
      )
    }
    let concrete = build()
    let model : &@onefactormodels.Gaussian1dModel = concrete
    let lazy_model : &@observe.LazyObjectBehavior = concrete
    ignore(concrete.arbitrage_indices())
    let process = model.state_process()
    assert_eq(process.diffusion(0.999, 0.0), 0.005)
    lazy_model.freeze()
    let handle_node = @observe.Observable::node(curve_handle)
    let revision = handle_node.verify()
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    lazy_model.recalculate()
    assert_eq(handle_node.verify(), revision)
    let step = 364.0 / 365.0
    assert_eq(process.diffusion(step - @base.QL_EPSILON, 0.0), 0.005)
    assert_eq(process.diffusion(step, 0.0), 0.02)
    assert_eq(process.diffusion(0.999, 0.0), 0.02)
    assert_true((process.variance(0.999, 0.0, 0.001) - 4.0e-7).abs() < 1.0e-14)
    let rebuilt : &@onefactormodels.Gaussian1dModel = build()
    assert_eq(
      model.zerobond(1.0, time=0.999, y=0.5),
      rebuilt.zerobond(1.0, time=0.999, y=0.5),
    )
  })
}

///|
test "Markov freeze pins the tabulated times and process until unfreeze" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let new_reference = today.add_days(1)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, day_counter,
    )
    let moved_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      new_reference, 0.03, day_counter,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let tenor = @time.Period::new(3, @time.Months)
    let index = markov_test_index(tenor, curve_handle)
    let vol : &@optionlet.OptionletVolatilityStructure = @optionlet.ConstantOptionletVolatility::with_reference_date(
      today,
      calendar,
      @time.Unadjusted,
      0.20,
      day_counter,
    )
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let concrete = @onefactormodels.MarkovFunctional::with_caplets(
      curve_handle,
      0.0,
      [expiry],
      [0.005, 0.02],
      vol_handle,
      [expiry],
      index,
    )
    let model : &@onefactormodels.Gaussian1dModel = concrete
    let lazy_model : &@observe.LazyObjectBehavior = concrete
    let process = model.state_process()
    let t = 0.999
    let dt = 1.0 - t
    let y = 0.5
    let old_grid = model.y_grid(3.0, 4, maturity=1.0, time=t, y~)
    let old_bond = model.zerobond(1.0, time=t, y~)
    let old_numeraire = model.numeraire(t, y~)
    let old_time = 455.0 / 365.0
    let new_time = 454.0 / 365.0
    let frozen_numeraire = curve.discount_time(old_time)
    let discount_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    discount_handle.link_to(Some(curve))
    let swap_index : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
      "Markov test swap",
      tenor,
      0,
      @currencies.usd_currency(),
      calendar,
      tenor,
      @time.Unadjusted,
      day_counter,
      index,
    )
    let overnight = @indexes.OvernightIndex::new(
      "Markov test overnight",
      0,
      @currencies.usd_currency(),
      calendar,
      day_counter,
      forwarding=curve_handle,
    )
    let end = expiry.add_period(tenor)
    let date_queries : Array[
      (@time.Date, @time.Date, @time.Date) -> Double raise,
    ] = [
      (reference, _, maturity) => {
        model.zerobond_date(maturity, reference_date=reference, y~)
      },
      (reference, fixing, maturity) => {
        model.zerobond_option(
          @valuation.Call,
          fixing,
          fixing,
          maturity,
          0.99,
          reference_date=reference,
          y~,
          y_grid_points=4,
        )
      },
      (reference, fixing, _) => {
        model.forward_rate(
          fixing,
          reference_date=reference,
          y~,
          ibor_index=index,
        )
      },
      (reference, fixing, maturity) => {
        let coupon = @coupons_swaps.OvernightIndexedCoupon::new(
          maturity,
          1.0,
          fixing,
          maturity,
          overnight,
          rounding_precision=None,
        )
        model.compounded_rate(coupon, reference_date=reference, y~)
      },
      (reference, fixing, _) => {
        model.swap_rate(
          fixing,
          tenor,
          reference_date=reference,
          y~,
          swap_index~,
        )
      },
      (reference, fixing, _) => {
        model.swap_annuity(
          fixing,
          tenor,
          reference_date=reference,
          y~,
          swap_index~,
        )
      },
    ]
    let reference = expiry.sub_days(1)
    let before = date_queries.map(query => query(reference, expiry, end))
    let lazy_base = lazy_model.base()
    lazy_base.freeze()
    curve_handle.link_to(Some(moved_curve))
    // The curve's calendar origin moves, while calculated times stay fixed.
    assert_true((concrete.numeraire_time() - old_time).abs() < 1.0e-14)
    assert_true((concrete.numeraire_time_checked() - old_time).abs() < 1.0e-14)
    assert_eq(model.numeraire(0.0), frozen_numeraire)
    assert_eq(model.numeraire(1.0e-17), frozen_numeraire)
    assert_eq(model.numeraire_date(new_reference), frozen_numeraire)
    assert_eq(model.numeraire(0.0, yts=discount_handle), frozen_numeraire)
    assert_eq(model.numeraire(t, y~), old_numeraire)
    assert_eq(model.zerobond(1.0, time=t, y~), old_bond)
    assert_eq(process.diffusion(t, 0.0), 0.005)
    let old_variance = 0.005 * 0.005 * dt
    assert_true((process.variance(t, 0.0, dt) - old_variance).abs() < 1.0e-14)
    assert_true(
      (process.std_deviation(t, 0.0, dt) - old_variance.sqrt()).abs() < 1.0e-14,
    )
    assert_true(
      (process.evolve(t, y, dt, 0.75) - (y + 0.75 * old_variance.sqrt())).abs() <
      1.0e-14,
    )
    let frozen_grid = model.y_grid(3.0, 4, maturity=1.0, time=t, y~)
    for i in 0..<old_grid.length() {
      assert_eq(frozen_grid[i], old_grid[i])
    }
    // Shift the input dates with the curve's reference date to keep the
    // queried model times and accrual lengths identical.
    let moved_reference = reference.add_days(1)
    let moved_expiry = expiry.add_days(1)
    let moved_end = end.add_days(1)
    for i, query in date_queries {
      assert_true(
        (query(moved_reference, moved_expiry, moved_end) - before[i]).abs() <
        1.0e-12,
      )
    }
    let output = concrete.model_outputs()
    check_frozen_markov_premiums(concrete, output, moved_curve, 0, state => {
      let annuity = model.zerobond_date(end, reference_date=expiry, y=state) *
        day_counter.year_fraction(expiry, end)
      let rate = model.forward_rate(
        expiry,
        reference_date=expiry,
        y=state,
        ibor_index=index,
      )
      (annuity, rate)
    })
    let moved_model = @onefactormodels.MarkovFunctional::with_caplets(
      curve_handle,
      0.0,
      [expiry],
      [0.005, 0.02],
      vol_handle,
      [expiry],
      index,
    )
    let fresh : &@onefactormodels.Gaussian1dModel = moved_model
    lazy_model.unfreeze()
    assert_true((concrete.numeraire_time() - new_time).abs() < 1.0e-14)
    assert_eq(process.diffusion(t, 0.0), 0.02)
    assert_eq(model.numeraire(0.0), moved_curve.discount_time(new_time))
    assert_eq(model.zerobond(1.0, time=t, y~), fresh.zerobond(1.0, time=t, y~))

    lazy_model.freeze()
    curve_handle.link_to(Some(curve))
    lazy_model.recalculate()
    assert_true((concrete.numeraire_time() - old_time).abs() < 1.0e-14)
    curve_handle.link_to(Some(moved_curve))
    assert_eq(process.diffusion(t, 0.0), 0.005)
    assert_eq(model.zerobond(1.0, time=t, y~), old_bond)
    lazy_base.unfreeze()
    assert_eq(process.diffusion(t, 0.0), 0.02)
    assert_eq(model.zerobond(1.0, time=t, y~), fresh.zerobond(1.0, time=t, y~))
  })
}

///|
test "Markov swaption calibration adds intermediate payment dates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let annual = @time.Period::new(1, @time.Years)
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, counter,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let ibor = markov_test_index(annual, curve_handle)
    let calendar = @indexes.InterestRateIndex::fixing_calendar(ibor)
    let index : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
      "Markov test swap",
      annual,
      0,
      @currencies.usd_currency(),
      calendar,
      annual,
      @time.Unadjusted,
      counter,
      ibor,
    )
    let vol : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      calendar,
      @time.Unadjusted,
      0.20,
      counter,
    )
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let settings = @onefactormodels.ModelSettings::new(
      adjustments=@onefactormodels.Adjustments::AdjustDigitals.mask() |
        @onefactormodels.Adjustments::AdjustYts.mask(),
    )
    let model = @onefactormodels.MarkovFunctional::new(
      curve_handle,
      0.01,
      [],
      [0.01],
      vol_handle,
      [expiry],
      [@time.Period::new(2, @time.Years)],
      index,
      model_settings=settings,
    )
    ignore(model.arbitrage_indices())
    let lazy_model : &@observe.LazyObjectBehavior = model
    lazy_model.freeze()
    let moved_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today.add_days(1),
      0.03,
      counter,
    )
    curve_handle.link_to(Some(moved_curve))
    let frozen = model.model_outputs()
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let tenor = @time.Period::new(2, @time.Years)
    check_frozen_markov_premiums(model, frozen, moved_curve, 0, state => {
      let annuity = gaussian.swap_annuity(
        expiry,
        tenor,
        reference_date=expiry,
        y=state,
        swap_index=index,
      )
      let rate = gaussian.swap_rate(
        expiry,
        tenor,
        reference_date=expiry,
        y=state,
        swap_index=index,
      )
      (annuity, rate)
    })
    curve_handle.link_to(Some(curve))
    lazy_model.unfreeze()
    let outputs = model.model_outputs()
    assert_eq(outputs.expiries, [expiry, @time.Date::new(2027, 1, 2)])
    assert_eq(model.numeraire_date(), @time.Date::new(2028, 1, 2))
    for i in 0..<outputs.expiries.length() {
      assert_true(
        (outputs.market_zero_rate[i] - outputs.model_zero_rate[i]).abs() <
        1.0e-9,
      )
      assert_true(outputs.digitals_adjustment_factors[i] > 0.0)
    }
    assert_true(model.arbitrage_indices().is_empty())
  })
}

///|
fn check_frozen_markov_premiums(
  model : @onefactormodels.MarkovFunctional,
  outputs : @onefactormodels.ModelOutputs,
  curve : &@yield.YieldTermStructure,
  row : Int32,
  cashflows : (Double) -> (Double, Double) raise,
) -> Unit raise {
  let settings = model.model_settings()
  let gaussian : &@onefactormodels.Gaussian1dModel = model
  let expiry = outputs.expiries[row]
  let fixing_time = @curvebase.TermStructure::time_from_reference(curve, expiry)
  let z = gaussian
    .y_grid(settings.y_std_devs, settings.y_grid_points)
    .iter()
    .collect()
  let states = gaussian.y_grid(
    settings.y_std_devs,
    settings.y_grid_points,
    maturity=fixing_time,
  )
  let strike_index = outputs.smile_strikes[row]
    .search(outputs.atm[row])
    .unwrap()
  let strike = outputs.smile_strikes[row][strike_index]
  let actual = [
    outputs.model_call_premium[row][strike_index],
    outputs.model_put_premium[row][strike_index],
  ]
  for option, sign in [1.0, -1.0] {
    let values = states
      .iter()
      .collect()
      .map(state => {
        let (annuity, rate) = cashflows(state)
        annuity *
        (sign * (rate - strike)).max(0.0) /
        gaussian.numeraire_date(expiry, y=state)
      })
    let spline = @interpolations.CubicInterpolation::new(
      z,
      values,
      approximation=@interpolations.Spline,
      monotonic=true,
      left_condition=@interpolations.Lagrange,
      right_condition=@interpolations.Lagrange,
    )
    let a = spline.a_coefficients()
    let b = spline.b_coefficients()
    let c = spline.c_coefficients()
    let integrate = fn(i, lower, upper) {
      @onefactormodels.gaussian_shifted_polynomial_integral(
        0.0,
        c[i],
        b[i],
        a[i],
        values[i],
        z[i],
        lower,
        upper,
      )
    }
    let last = z.length() - 1
    let mut premium = 0.0
    for i in 0..<last {
      premium += integrate(i, z[i], z[i + 1])
    }
    premium += if sign > 0.0 {
      integrate(last - 1, z[last], 100.0)
    } else {
      integrate(0, -100.0, z[0])
    }
    assert_true(
      (actual[option] - gaussian.numeraire(0.0) * premium).abs() < 1.0e-12,
    )
  }
}

///|
priv struct CustomNormalSmile {
  source : &@volatility.SmileSection
  atm : Double
}

///|
priv struct NormalCapletVolatility {
  base : @optionlet.OptionletVolatilityStructureBase
  day_counter : @time.DayCounter
  volatility : Double
}

///|
impl @observe.Observable for NormalCapletVolatility with fn node(self) {
  self.base.volatility_base().term_structure().node
}

///|
impl @curvebase.TermStructure for NormalCapletVolatility with fn base(self) {
  self.base.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for NormalCapletVolatility with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @volatility.VolatilityTermStructure for NormalCapletVolatility with fn volatility_base(
  self,
) {
  self.base.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for NormalCapletVolatility with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
impl @volatility.VolatilityTermStructure for NormalCapletVolatility with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
impl @optionlet.OptionletVolatilityStructure for NormalCapletVolatility with fn optionlet_base(
  self,
) {
  self.base
}

///|
impl @optionlet.OptionletVolatilityStructure for NormalCapletVolatility with fn volatility_type(
  _,
) {
  @volatility.Normal
}

///|
impl @optionlet.OptionletVolatilityStructure for NormalCapletVolatility with fn volatility_impl_time(
  self,
  _,
  _,
) {
  self.volatility
}

///|
impl @optionlet.OptionletVolatilityStructure for NormalCapletVolatility with fn smile_section_impl_time(
  self,
  time,
) raise {
  @volatility.FlatSmileSection::with_exercise_time(
    time,
    self.volatility,
    self.day_counter,
    volatility_type=@volatility.Normal,
  )
}

///|
impl @observe.Observable for CustomNormalSmile with fn node(self) {
  @observe.Observable::node(self.source)
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn base(self) {
  self.source.base()
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn atm_level(self) {
  self.atm
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn min_strike(self) {
  self.source.min_strike()
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn max_strike(self) {
  self.source.max_strike()
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn volatility_impl(
  self,
  strike,
) raise {
  self.source.volatility(strike)
}

///|
impl @volatility.SmileSection for CustomNormalSmile with fn vega(
  self,
  strike,
  discount?,
) raise {
  // The base SmileSection supports only shifted-lognormal vega in v1.44.
  let d = (self.atm - strike) / self.source.variance(strike).sqrt()
  let density = @distributions.NormalDistribution::new().evaluate(d)
  discount.unwrap_or(1.0) * density * self.source.exercise_time().sqrt() * 0.01
}

///|
impl @onefactormodels.CustomSmileSection for CustomNormalSmile with fn inverse_digital_call(
  self,
  price,
  discount~ = 1.0,
) raise {
  let probability = (1.0 - price / discount).clamp(
    min=1.0e-14,
    max=1.0 - 1.0e-14,
  )
  let z = @distributions.InverseCumulativeNormal::standard_value(probability)
  self.atm + self.source.variance(self.atm).sqrt() * z
}

///|
priv struct CustomNormalSmileFactory {
  created : Ref[Int32]
  reject_smile : Ref[Bool]
}

///|
impl @onefactormodels.CustomSmileFactory for CustomNormalSmileFactory with fn smile_section(
  self,
  source,
  atm,
) raise {
  @base.ql_require(!self.reject_smile.val, "replacement smile rejected")
  self.created.val += 1
  CustomNormalSmile::{ source, atm, }
}

///|
test "Markov custom smile inverts market digitals across package boundaries" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, -0.02, day_counter,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let index = markov_test_index(
      @time.Period::new(3, @time.Months),
      curve_handle,
    )
    // ConstantOptionletVolatility returns a shifted-lognormal smile in v1.44.
    let vol : &@optionlet.OptionletVolatilityStructure = NormalCapletVolatility::{
      base: @optionlet.OptionletVolatilityStructureBase::with_reference_date(
        today,
        @indexes.InterestRateIndex::fixing_calendar(index),
        @time.Unadjusted,
        day_counter~,
      ),
      day_counter,
      volatility: 0.01,
    }
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let created = Ref(0)
    let reject_smile = Ref(false)
    let settings = @onefactormodels.ModelSettings::new(
      adjustments=@onefactormodels.Adjustments::CustomSmile.mask(),
      custom_smile_factory=CustomNormalSmileFactory::{ created, reject_smile, },
    )
    let model = @onefactormodels.MarkovFunctional::with_caplets(
      curve_handle,
      0.0,
      [],
      [0.01],
      vol_handle,
      [expiry],
      index,
      model_settings=settings,
    )
    let outputs = model.model_outputs()
    assert_eq(created.val, 1)
    assert_eq(model.arbitrage_indices(), [(@base.null(), @base.null())])
    assert_eq(outputs.atm.length(), 1)
    assert_eq(outputs.annuity.length(), 1)
    assert_true(outputs.atm[0] < 0.0)
    let atm_index = outputs.smile_strikes[0].search(outputs.atm[0]).unwrap()
    assert_true(outputs.market_vega[0][atm_index] > 0.0)
    assert_true(
      (outputs.model_call_premium[0][atm_index] -
      outputs.market_call_premium[0][atm_index]).abs() <
      1.0e-5,
    )
    let calibrated : &@models.CalibratedModel = model
    calibrated.generate_arguments()
    assert_eq(created.val, 1)
    let replacement : &@optionlet.OptionletVolatilityStructure = NormalCapletVolatility::{
      base: @optionlet.OptionletVolatilityStructureBase::with_reference_date(
        today,
        @indexes.InterestRateIndex::fixing_calendar(index),
        @time.Unadjusted,
        day_counter~,
      ),
      day_counter,
      volatility: 0.012,
    }
    reject_smile.val = true
    vol_handle.link_to(Some(replacement))
    let generated = Ok(model.generate_arguments_checked()) catch {
      error => Err(error)
    }
    assert_true(
      generated is Err(@base.Requirement(message)) &&
      message == "replacement smile rejected",
    )
    let parameters = model.volatility()
    parameters[0] = 0.02
    let set = Ok(calibrated.set_params(parameters)) catch {
      error => Err(error)
    }
    assert_true(
      set is Err(@base.Requirement(message)) &&
      message == "replacement smile rejected",
    )
    assert_eq(model.volatility()[0], 0.01)
    reject_smile.val = false
    calibrated.generate_arguments()
    assert_eq(created.val, 2)
    assert_true(
      model.model_outputs().market_call_premium[0][atm_index] >
      outputs.market_call_premium[0][atm_index],
    )
  })
}

///|
test "Markov failed frozen recalculation retains the refreshed timing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @time.Date::new(2026, 1, 2)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, dc,
    )
    let moved_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today.add_days(1),
      0.03,
      dc,
    )
    let curve_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let index = markov_test_index(
      @time.Period::new(3, @time.Months),
      curve_handle,
    )
    let vol : &@optionlet.OptionletVolatilityStructure = NormalCapletVolatility::{
      base: @optionlet.OptionletVolatilityStructureBase::with_reference_date(
        today,
        @indexes.InterestRateIndex::fixing_calendar(index),
        @time.Unadjusted,
        day_counter=dc,
      ),
      day_counter: dc,
      volatility: 0.01,
    }
    let vol_handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
    vol_handle.link_to(Some(vol))
    let reject_smile = Ref(false)
    let settings = @onefactormodels.ModelSettings::new(
      adjustments=@onefactormodels.Adjustments::CustomSmile.mask(),
      custom_smile_factory=CustomNormalSmileFactory::{
        created: Ref(0),
        reject_smile,
      },
    )
    let concrete = @onefactormodels.MarkovFunctional::with_caplets(
      curve_handle,
      0.0,
      [expiry],
      [0.005, 0.02],
      vol_handle,
      [expiry],
      index,
      model_settings=settings,
    )
    ignore(concrete.arbitrage_indices())
    let model : &@onefactormodels.Gaussian1dModel = concrete
    let process = model.state_process()
    let lazy_model : &@observe.LazyObjectBehavior = concrete
    lazy_model.base().freeze()
    curve_handle.link_to(Some(moved_curve))
    reject_smile.val = true
    let failed = Ok(lazy_model.recalculate()) catch { error => Err(error) }
    assert_true(
      failed is Err(@base.Requirement(message)) &&
      message == "replacement smile rejected",
    )
    let end = 454.0 / 365.0
    let t = 0.999
    let dt = 1.0 - t
    let y = 0.5
    let variance = 0.02 * 0.02 * dt
    assert_true((concrete.numeraire_time() - end).abs() < 1.0e-14)
    assert_eq(model.numeraire(0.0), moved_curve.discount_time(end))
    assert_eq(process.diffusion(t, 0.0), 0.02)
    assert_true((process.variance(t, 0.0, dt) - variance).abs() < 1.0e-14)
    assert_true(
      (process.std_deviation(t, 0.0, dt) - variance.sqrt()).abs() < 1.0e-14,
    )
    assert_true(
      (process.evolve(t, y, dt, 0.75) - (y + 0.75 * variance.sqrt())).abs() <
      1.0e-14,
    )
    let grid = model.y_grid(3.0, 4, maturity=1.0, time=t, y~)
    let step = 364.0 / 365.0
    let sd_at_t = (0.005 * 0.005 * step + 0.02 * 0.02 * (t - step)).sqrt()
    let sd_at_one = (sd_at_t * sd_at_t + variance).sqrt()
    assert_true(
      (grid[0] - (y * sd_at_t - 3.0 * variance.sqrt()) / sd_at_one).abs() <
      1.0e-14,
    )
    let bond = model.zerobond(1.0, time=t, y~)
    assert_true(bond > 0.0 && bond.is_finite())
    curve_handle.link_to(Some(curve))
    assert_eq(process.diffusion(t, 0.0), 0.02)
    assert_eq(model.zerobond(1.0, time=t, y~), bond)
    reject_smile.val = false
    lazy_model.unfreeze()
    ignore(concrete.arbitrage_indices())
    assert_eq(process.diffusion(t, 0.0), 0.005)
  })
}
