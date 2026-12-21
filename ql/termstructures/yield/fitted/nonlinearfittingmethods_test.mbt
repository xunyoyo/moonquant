// Ported from QuantLib v1.44 test-suite/fittedbonddiscountcurve.cpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/nonlinearfittingmethods.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 StatPro Italia srl
// Copyright (C) 2007 Allen Kuo
// Copyright (C) 2010 Alessandro Roveda
// Copyright (C) 2015 Andres Hernandez

///|
fn target_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn zero_coupon_helpers(
  today : @time.Date,
  calendar : @time.Calendar,
  maturities_and_prices : ArrayView[(Int32, Double)],
) -> Array[&@helpers.BondHelperBehavior] raise @base.QlError {
  let helpers : Array[&@helpers.BondHelperBehavior] = []
  for row in maturities_and_prices {
    let (years, price) = row
    let maturity = today.add_period(@time.Period::new(years, @time.Years))
    let bond = @bonds.ZeroCouponBond::new(3, calendar, 100.0, maturity)
    helpers.push(
      @helpers.BondHelper::new(@quotes.make_quote_handle(price), bond),
    )
  }
  helpers
}

///|
fn assert_discount_requirement(
  curve : @fitted.FittedBondDiscountCurve,
  t : Double,
  expected_message : String,
) -> Unit raise {
  let result = Ok(curve.discount_time(t)) catch { error => Err(error) }
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_true(message.contains(expected_message), msg=message)
    _ => fail("expected discount requirement containing '\{expected_message}'")
  }
}

///|
test "fittedbonddiscountcurve.cpp::testEvaluation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2019, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let max_date = today.add_period(@time.Period::new(10, @time.Years))
    let fitting = @fitted.ExponentialSplinesFitting::new()
    let parameters = @linear_algebra.QlArray::from_buffer([
      -51293.44, -212240.36, 168668.51, 88792.74, 120712.13, -34332.83, -66479.66,
      13605.17, 0.0,
    ])
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve1 = @fitted.FittedBondDiscountCurve::with_parameters(
      today, fitting, parameters, max_date, day_counter,
    )
    let curve2 = @fitted.FittedBondDiscountCurve::with_settlement_days_parameters(
      0,
      target_calendar(),
      fitting,
      parameters,
      max_date,
      day_counter,
    )
    ignore(curve1.discount_time(3.0))
    ignore(curve2.discount_time(3.0))
    assert_discount_requirement(curve1, 12.0, "past max curve time")
    assert_discount_requirement(curve2, 12.0, "past max curve time")
  })
}

///|
test "fittedbonddiscountcurve.cpp::testFlatExtrapolation" {
  @observe.with_saved_settings(() => {
    let asof = @time.Date::new(2019, 7, 15)
    @observe.Settings::set(evaluation_date=Some(asof))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.Canada::new()),
    )
    let tenor = @time.Period::new(6, @time.Months)
    let coupon_day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let data = [
      // EJ5346956
      (
        @time.Date::new(2013, 2, 1),
        @time.Date::new(2020, 2, 3),
        @time.Date::new(2013, 8, 3),
        0.046,
        101.2100,
      ),
      // EK9689119
      (
        @time.Date::new(2015, 6, 12),
        @time.Date::new(2020, 6, 12),
        @time.Date::new(2015, 12, 12),
        0.0295,
        100.6270,
      ),
      // AQ1410069
      (
        @time.Date::new(2017, 11, 24),
        @time.Date::new(2020, 11, 24),
        @time.Date::new(2018, 5, 24),
        0.02689,
        99.9210,
      ),
      // AM5387676
      (
        @time.Date::new(2017, 2, 21),
        @time.Date::new(2022, 2, 21),
        @time.Date::new(2017, 8, 21),
        0.0338,
        101.6700,
      ),
    ]
    let bonds : Array[&@bonds.Bond] = []
    let helpers : Array[&@helpers.BondHelperBehavior] = []
    for row in data {
      let (start, end, first_date, coupon, price) = row
      let schedule = @schedules.Schedule::new(
        start,
        end,
        tenor,
        calendar,
        @time.Following,
        @time.Following,
        @time.DateGeneration::Forward,
        false,
        first_date~,
      )
      let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
        2,
        100.0,
        schedule,
        [coupon],
        coupon_day_counter,
      )
      bonds.push(bond)
      helpers.push(
        @helpers.BondHelper::new(@quotes.make_quote_handle(price), bond),
      )
    }

    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let method1 = @fitted.NelsonSiegelFitting::new()
    let method2 = @fitted.NelsonSiegelFitting::new(
      min_cutoff_time=day_counter.year_fraction(asof, bonds[0].maturity_date()),
      max_cutoff_time=day_counter.year_fraction(asof, bonds[3].maturity_date()),
    )
    let guess = @linear_algebra.QlArray::from_buffer([
      0.0317, 5.0, -3.6796, 24.1703,
    ])
    let curve1 = @fitted.FittedBondDiscountCurve::new(
      asof,
      helpers,
      day_counter,
      method1,
      accuracy=1.0e-10,
      max_evaluations=10000,
      guess~,
    )
    let curve2 = @fitted.FittedBondDiscountCurve::new(
      asof,
      helpers,
      day_counter,
      method2,
      accuracy=1.0e-10,
      max_evaluations=10000,
      guess~,
    )
    @curvebase.TermStructure::enable_extrapolation(curve1)
    @curvebase.TermStructure::enable_extrapolation(curve2)

    let handle1 : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let handle2 : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle1.link_to(Some(curve1))
    handle2.link_to(Some(curve2))
    let engine1 = @bonds.DiscountingBondEngine::new(discount_curve=handle1)
    let engine2 = @bonds.DiscountingBondEngine::new(discount_curve=handle2)
    let model_prices1 = []
    let model_prices2 = []
    for bond in bonds {
      @bonds.set_bond_pricing_engine(bond, engine1)
      model_prices1.push(
        @bonds.BondPrice::new(bond.clean_price(), @bonds.Clean),
      )
      @bonds.set_bond_pricing_engine(bond, engine2)
      model_prices2.push(
        @bonds.BondPrice::new(bond.clean_price(), @bonds.Clean),
      )
    }

    assert_true(
      curve1.fitResults().errorCode() is @optimization.Type::MaxIterations,
    )
    let cost1 = curve1.fitResults().minimumCostValue().sqrt()
    let cost2 = curve2.fitResults().minimumCostValue().sqrt()
    @testkit.assert_golden(cost1 - cost2, 0.0, atol=1.0e-3, rtol=0.0)

    for i, bond in bonds {
      let t = @curvebase.TermStructure::time_from_reference(
        curve1,
        bond.maturity_date(),
      )
      let model_yield2 = bond.yield_from_price(
        model_prices2[i],
        day_counter,
        @curvebase.Continuous,
        @time.NoFrequency,
      )
      let curve_yield1 = @yield.YieldTermStructure::zero_rate(
        curve1,
        t,
        @curvebase.Continuous,
      ).rate()
      let curve_yield2 = @yield.YieldTermStructure::zero_rate(
        curve2,
        t,
        @curvebase.Continuous,
      ).rate()
      assert_false(
        curve_yield1 < 1.0,
        msg="Expecting huge yield; the test premise might be outdated",
      )
      @testkit.assert_close_percent(model_yield2, curve_yield2, 1.0)
    }

    curve1.resetGuess(
      @linear_algebra.QlArray::from_buffer([0.02, 0.0, 0.0, 0.0]),
    )
    assert_true(
      curve1.fitResults().errorCode() is @optimization.Type::StationaryPoint,
    )
    for i, bond in bonds {
      let t = @curvebase.TermStructure::time_from_reference(
        curve1,
        bond.maturity_date(),
      )
      let model_yield1 = bond.yield_from_price(
        model_prices1[i],
        day_counter,
        @curvebase.Continuous,
        @time.NoFrequency,
      )
      let curve_yield1 = @yield.YieldTermStructure::zero_rate(
        curve1,
        t,
        @curvebase.Continuous,
      ).rate()
      @testkit.assert_close_percent(model_yield1, curve_yield1, 6.0)
    }
  })
}

///|
test "fittedbonddiscountcurve.cpp::testRequiredGuess" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2019, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = target_calendar()
    let helpers = zero_coupon_helpers(today, calendar, [
      (1, 99.0),
      (2, 98.0),
      (5, 95.0),
      (10, 90.0),
    ])
    let fitting = @fitted.NelsonSiegelFitting::new(
      l2=@linear_algebra.QlArray::from_buffer([0.25, 0.25, 0.25, 0.25]),
    )
    let curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      helpers,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      fitting,
      accuracy=1.0e-10,
      max_evaluations=10000,
    )
    assert_discount_requirement(curve, 3.0, "L2 penalty requires a guess")
  })
}

///|
test "fittedbonddiscountcurve.cpp::testGuessSize" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2019, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = target_calendar()
    let helpers = zero_coupon_helpers(today, calendar, [
      (1, 99.0),
      (2, 98.0),
      (5, 95.0),
      (10, 90.0),
    ])
    let curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      helpers,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      @fitted.NelsonSiegelFitting::new(),
      accuracy=1.0e-10,
      max_evaluations=10000,
      guess=@linear_algebra.QlArray::from_buffer([0.01, 0.0, 0.0]),
    )
    assert_discount_requirement(curve, 3.0, "wrong size for guess")
  })
}

///|
struct FlatZero {
  state : @fitted.FittingMethodBase
}

///|
impl @fitted.FittingMethod for FlatZero with fn base(self) {
  self.state
}

///|
impl @fitted.FittingMethod for FlatZero with fn size(_) {
  1
}

///|
impl @fitted.FittingMethod for FlatZero with fn clone(self) {
  FlatZero::{ state: self.state.copy(), }
}

///|
impl @fitted.FittingMethod for FlatZero with fn discount_function(_, x, t) {
  @math.exp(-x[0] * t)
}

///|
test "fittedbonddiscountcurve.cpp::testConstraint" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2019, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = target_calendar()
    let helpers = zero_coupon_helpers(today, calendar, [(1, 101.0), (2, 102.0)])
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let guess = @linear_algebra.QlArray::from_buffer([0.01])
    let unconstrained = FlatZero::{ state: @fitted.FittingMethodBase::new(), }
    let unconstrained_curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      helpers,
      day_counter,
      unconstrained,
      accuracy=1.0e-10,
      max_evaluations=10000,
      guess~,
    )
    assert_true(unconstrained_curve.fitResults().solution()[0] < 0.0)

    let positive = FlatZero::{
      state: @fitted.FittingMethodBase::new(
        constraint=@optimization.PositiveConstraint::new(),
      ),
    }
    let positive_curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      helpers,
      day_counter,
      positive,
      accuracy=1.0e-10,
      max_evaluations=10000,
      guess~,
    )
    assert_true(positive_curve.fitResults().solution()[0] > 0.0)
  })
}

///|
test "exponential splines use the v1.44 parameter count and sum in all four modes" {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let reference = @time.Date::new(2019, 7, 15)
  let max_date = @time.Date::new(2029, 7, 15)
  let exp1 = @math.exp(-0.5)
  let exp2 = @math.exp(-1.0)
  let exp3 = @math.exp(-1.5)
  // At t=2, the exponential factors are exp(-i/2) for kappa=0.25.
  let cases : Array[(Bool, Double, FixedArray[Double], Double, Double)] = [
    (false, 0.25, [0.3, 0.2, 0.9], 0.3 * exp1 + 0.2 * exp2 + 0.9 * exp3, 1.4),
    (true, 0.25, [0.3, 0.9], 0.3 * exp2 + 0.9 * exp3 - 0.2 * exp1, 1.0),
    (
      false,
      @base.null(),
      [0.3, 0.2, 0.9, 0.25],
      0.3 * exp1 + 0.2 * exp2 + 0.9 * exp3,
      1.4,
    ),
    (
      true,
      @base.null(),
      [0.3, 0.2, 0.25],
      0.3 * exp2 + 0.2 * exp3 + 0.5 * exp1,
      1.0,
    ),
  ]
  for row in cases {
    let (constrain_at_zero, fixed_kappa, parameters, expected, at_zero) = row
    let fitting : &@fitted.FittingMethod = @fitted.ExponentialSplinesFitting::new(
      constrain_at_zero~,
      num_coeffs=3,
      fixed_kappa~,
    )
    let x = @linear_algebra.QlArray::from_buffer(parameters)
    assert_eq(fitting.size(), x.length())
    @testkit.assert_golden(
      fitting.discount(x, 0.0),
      at_zero,
      atol=1.0e-15,
      rtol=0.0,
    )
    @testkit.assert_golden(
      fitting.discount(x, 2.0),
      expected,
      atol=1.0e-15,
      rtol=0.0,
    )
    let curve = @fitted.FittedBondDiscountCurve::with_parameters(
      reference, fitting, x, max_date, day_counter,
    )
    @testkit.assert_golden(
      curve.discount_time(2.0),
      expected,
      atol=1.0e-15,
      rtol=0.0,
    )
    if !@base.is_null(fixed_kappa) {
      x[x.length() - 1] = -0.4
      curve.resetGuess(x)
      let changed_expected = if constrain_at_zero {
        0.3 * exp2 - 0.4 * exp3 + 1.1 * exp1
      } else {
        0.3 * exp1 + 0.2 * exp2 - 0.4 * exp3
      }
      @testkit.assert_golden(
        curve.discount_time(2.0),
        changed_expected,
        atol=1.0e-15,
        rtol=0.0,
      )
    }
  }
}

///|
test "cubic B-spline basis and constrained discount survive cloning" {
  let too_few = Ok(@fitted.CubicBSplinesFitting::new([0.0, 1.0][:])) catch {
    error => Err(error)
  }
  assert_true(
    too_few is Err(@base.QlError::Requirement("At least 8 knots are required")),
  )
  let too_few_after_spline = Ok(
    @fitted.CubicBSplinesFitting::new([0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0][:]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    too_few_after_spline
    is Err(@base.QlError::Requirement("At least 8 knots are required")),
  )
  let knots = [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0]
  let fitting = @fitted.CubicBSplinesFitting::new(knots[:])
  knots[3] = 0.25
  @testkit.assert_golden(
    fitting.basisFunction(1, 0.0),
    2.0 / 3.0,
    atol=1.0e-15,
    rtol=0.0,
  )
  let original : &@fitted.FittingMethod = fitting
  let cloned = fitting.clone()
  @fitted.FittingMethod::base(cloned).set_constrain_at_zero(false)
  assert_true(original.constrainAtZero())
  assert_false(cloned.constrainAtZero())
  let x = @linear_algebra.QlArray::from_buffer([0.2, 0.3, 0.4])
  @testkit.assert_golden(original.discount(x, 0.0), 1.0, atol=1.0e-15, rtol=0.0)
  @testkit.assert_golden(
    original.discount(x, 1.0),
    (1.375 + 4.0 * 0.3 + 0.4) / 6.0,
    atol=1.0e-15,
    rtol=0.0,
  )
}

///|
test "natural spline sorts and deduplicates knots before interpolating and clamping" {
  let fitting : &@fitted.FittingMethod = @fitted.NaturalCubicFitting::new(
    [2.0, 1.0, 0.0, 1.0 + 1.0e-15][:],
  )
  let x = @linear_algebra.QlArray::from_buffer([0.94, 0.88])
  assert_eq(fitting.size(), 2)
  assert_eq(fitting.discount(x, 0.0), 1.0)
  @testkit.assert_golden(fitting.discount(x, 0.5), 0.97, atol=1.0e-15, rtol=0.0)
  @testkit.assert_golden(fitting.discount(x, 3.0), 0.88, atol=1.0e-15, rtol=0.0)
  let short = Ok(
    fitting.discount(@linear_algebra.QlArray::from_buffer([0.88]), 1.0),
  ) catch {
    error => Err(error)
  }
  assert_true(
    short is Err(@base.QlError::Requirement(message)) &&
    message.contains("parameter size mismatch: expected 2 got 1"),
  )
}

///|
test "polynomial and Svensson use the full set of free parameters" {
  let polynomial : &@fitted.FittingMethod = @fitted.SimplePolynomialFitting::new(
    2,
    constrain_at_zero=false,
  )
  let x = @linear_algebra.QlArray::from_buffer([0.95, -0.02, 0.002])
  assert_eq(polynomial.size(), 3)
  @testkit.assert_golden(
    polynomial.discount(x, 2.0),
    0.918,
    atol=1.0e-15,
    rtol=0.0,
  )

  let svensson : &@fitted.FittingMethod = @fitted.SvenssonFitting::new()
  let x = @linear_algebra.QlArray::from_buffer([
    0.03, -0.01, 0.02, 0.04, 0.5, 1.0,
  ])
  let nelson : &@fitted.FittingMethod = @fitted.NelsonSiegelFitting::new()
  let prefix = @linear_algebra.QlArray::from_buffer([0.03, -0.01, 0.02, 0.5])
  let curvature = 0.04 * ((1.0 - @math.exp(-2.0)) / 2.0 - @math.exp(-2.0))
  assert_eq(svensson.size(), 6)
  @testkit.assert_golden(
    svensson.discount(x, 2.0),
    nelson.discount(prefix, 2.0) * @math.exp(-curvature * 2.0),
    atol=1.0e-15,
    rtol=0.0,
  )
}

///|
test "spread fitting rebases the discount curve and keeps the rebase in fit results" {
  let original_reference = @time.Date::new(2019, 7, 15)
  let fitted_reference = @time.Date::new(2020, 7, 15)
  let max_date = @time.Date::new(2030, 7, 15)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let underlying = @yield.FlatForward::with_rate(
    original_reference, 0.02, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let spread = FlatZero::{ state: @fitted.FittingMethodBase::new(), }
  let empty_curve = Ok(@fitted.SpreadFittingMethod::new(Some(spread), handle)) catch {
    error => Err(error)
  }
  assert_true(
    empty_curve
    is Err(@base.QlError::Requirement("Discounting curve cannot be empty")),
  )
  handle.link_to(Some(underlying))
  let empty_spread = Ok(@fitted.SpreadFittingMethod::new(None, handle)) catch {
    error => Err(error)
  }
  assert_true(
    empty_spread is Err(@base.QlError::Requirement("Fitting method is empty")),
  )
  let fitting = @fitted.SpreadFittingMethod::new(Some(spread), handle)
  let x = @linear_algebra.QlArray::from_buffer([0.01])
  let curve = @fitted.FittedBondDiscountCurve::with_parameters(
    fitted_reference, fitting, x, max_date, day_counter,
  )
  let rebase = underlying.discount(fitted_reference)
  let expected = @math.exp(-0.06) / rebase
  @testkit.assert_golden(
    curve.discount_time(2.0),
    expected,
    atol=1.0e-15,
    rtol=0.0,
  )

  let results = curve.fitResults()
  let same_date_curve = @fitted.FittedBondDiscountCurve::with_parameters(
    original_reference, fitting, x, max_date, day_counter,
  )
  @testkit.assert_golden(
    same_date_curve.discount_time(2.0),
    @math.exp(-0.06),
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    results.discount(x, 2.0),
    expected,
    atol=1.0e-15,
    rtol=0.0,
  )
}
