///|
struct TestFitting {
  state : @fitted.FittingMethodBase
  curvature : Double
}

///|
impl @fitted.FittingMethod for TestFitting with fn base(self) {
  self.state
}

///|
impl @fitted.FittingMethod for TestFitting with fn size(_) {
  1
}

///|
impl @fitted.FittingMethod for TestFitting with fn clone(self) {
  TestFitting::{ state: self.state.copy(), curvature: self.curvature, }
}

///|
impl @fitted.FittingMethod for TestFitting with fn discount_function(self, x, t) {
  @math.exp(-x[0] * t - self.curvature * t * t)
}

///|
test "fitted parameters copy inputs and apply both forward cutoffs" {
  let reference = @time.Date::new(2025, 1, 2)
  let maturity = @time.Date::new(2030, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let fitting = TestFitting::{
    state: @fitted.FittingMethodBase::new(
      min_cutoff_time=1.0,
      max_cutoff_time=2.0,
    ),
    curvature: 0.01,
  }
  let parameters = @linear_algebra.QlArray::from_buffer([0.03])
  let curve = @fitted.FittedBondDiscountCurve::with_parameters(
    reference, fitting, parameters, maturity, day_counter,
  )
  parameters[0] = 0.1
  assert_true(curve.maxDate() == maturity)
  assert_eq(curve.numberOfBonds(), 0)
  let results = curve.fitResults()
  assert_eq(results.numberOfIterations(), 0)
  assert_true(@base.is_null(results.minimumCostValue()))
  assert_true(results.errorCode() is @optimization.Type::None)
  let copied_solution = results.solution()
  assert_eq(copied_solution[0], 0.03)
  copied_solution[0] = 0.15
  assert_true((curve.discount_time(0.5) - @math.exp(-0.02)).abs() < 1.0e-14)
  assert_true((curve.discount_time(1.5) - @math.exp(-0.0675)).abs() < 1.0e-14)
  assert_true((curve.discount_time(3.0) - @math.exp(-0.170001)).abs() < 1.0e-11)
  curve.resetGuess(parameters)
  assert_eq(curve.fitResults().solution()[0], 0.1)
  assert_true(fitting.state.curve() is None)
}

///|
test "bond fitting recalculates on quotes and the moving reference date" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    let maturity = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let bond = @bonds.ZeroCouponBond::new(0, calendar, 100.0, maturity)
    let quote = @quotes.SimpleQuote::new(Some(96.0))
    let helper = @helpers.BondHelper::new(
      @quotes.quote_handle(quote),
      bond,
      price_type=@bonds.Dirty,
    )
    let fitting = TestFitting::{
      state: @fitted.FittingMethodBase::new(),
      curvature: 0.0,
    }
    let curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      [helper],
      day_counter,
      fitting,
    )
    assert_true(curve.maxDate() == maturity)
    assert_eq(curve.numberOfBonds(), 1)
    let results = curve.fitResults()
    assert_true(results.numberOfIterations() > 0)
    assert_true(results.minimumCostValue() < 1.0e-12)
    assert_eq(results.weights()[0], 1.0)
    assert_true((curve.discount(maturity) - 0.96).abs() < 1.0e-9)
    quote.set_value(93.0)
    assert_true((helper.impliedQuote() - 93.0).abs() < 1.0e-7)
    assert_true((curve.discount(maturity) - 0.93).abs() < 1.0e-9)
    let fitted_rate = curve.fitResults().solution()[0]
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 7, 2)))
    assert_true((curve.discount(maturity) - 0.93).abs() < 1.0e-9)
    assert_true(curve.fitResults().solution()[0] > fitted_rate)
    quote.reset()
    let invalid = Ok(curve.discount(maturity)) catch { error => Err(error) }
    assert_true(invalid is Err(@base.QlError::Requirement(_)))
    quote.set_value(94.0)
    assert_true((helper.impliedQuote() - 94.0).abs() < 1.0e-7)
    assert_true((curve.discount(maturity) - 0.94).abs() < 1.0e-9)

    let fixed_helper = @helpers.BondHelper::new(
      @quotes.make_quote_handle(96.0),
      bond,
      price_type=@bonds.Dirty,
    )
    let fixed_curve = @fitted.FittedBondDiscountCurve::new(
      reference,
      [fixed_helper],
      day_counter,
      fitting,
      max_evaluations=0,
      guess=@linear_algebra.QlArray::from_buffer([0.03]),
    )
    ignore(fixed_curve.fitResults())
    let fixed_time = @curvebase.TermStructure::time_from_reference(
        fixed_curve, maturity,
      ) -
      @curvebase.TermStructure::time_from_reference(
        fixed_curve,
        @helpers.BondHelperBehavior::bond_helper_base(fixed_helper).bond_.settlement_date(),
      )
    assert_true(
      (fixed_helper.impliedQuote() - 100.0 * @math.exp(-0.03 * fixed_time)).abs() <
      1.0e-7,
    )
    fixed_curve.resetGuess(@linear_algebra.QlArray::from_buffer([0.04]))
    assert_true(
      (fixed_helper.impliedQuote() - 100.0 * @math.exp(-0.04 * fixed_time)).abs() <
      1.0e-7,
    )
  })
}

///|
struct TestOptimizer {
  helper : @helpers.BondHelper
}

///|
impl @optimization.OptimizationMethod for TestOptimizer with fn minimize(
  self,
  problem,
  _,
) {
  assert_eq(problem.current_value()[0], 0.02)
  assert_true(problem.constraint().test_parameters(problem.current_value()))
  let trial = @linear_algebra.QlArray::from_buffer([0.05])
  let values = problem.values(trial)
  let error = 2.0 * (96.0 - 100.0 * @math.exp(-0.05))
  assert_eq(values.length(), 2)
  assert_true((values[0] - error * error).abs() < 1.0e-12)
  assert_true((values[1] - 3.0 * 0.03 * 0.03).abs() < 1.0e-14)
  assert_true(
    (self.helper.impliedQuote() - 100.0 * @math.exp(-0.05)).abs() < 1.0e-12,
  )
  let next_trial = @linear_algebra.QlArray::from_buffer([0.06])
  ignore(problem.value(next_trial))
  assert_true(
    (self.helper.impliedQuote() - 100.0 * @math.exp(-0.06)).abs() < 1.0e-12,
  )
  problem.set_function_value(values[0] + values[1])
  problem.set_current_value(trial)
  @optimization.Type::StationaryPoint
}

///|
test "custom optimizer receives squared price errors and L2 penalties" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    let maturity = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let bond = @bonds.ZeroCouponBond::new(0, calendar, 100.0, maturity)
    let helper = @helpers.BondHelper::new(@quotes.make_quote_handle(96.0), bond)
    let fitting = TestFitting::{
      state: @fitted.FittingMethodBase::new(
        weights=@linear_algebra.QlArray::from_buffer([2.0]),
        l2=@linear_algebra.QlArray::from_buffer([3.0]),
        optimization_method=TestOptimizer::{ helper, },
        constraint=@optimization.PositiveConstraint::new(),
      ),
      curvature: 0.0,
    }
    let curve = @fitted.FittedBondDiscountCurve::new(
      reference,
      [helper],
      day_counter,
      fitting,
      guess=@linear_algebra.QlArray::from_buffer([0.02]),
    )
    let results = curve.fitResults()
    assert_true(results.errorCode() is @optimization.Type::StationaryPoint)
    assert_eq(results.numberOfIterations(), 2)
    assert_eq(results.weights()[0], 2.0)
    assert_eq(results.l2()[0], 3.0)
    assert_eq(results.solution()[0], 0.05)
    assert_true(results.optimizationMethod() is Some(_))
    let discount_before_detached_write = curve.discount(maturity)
    let detached_base = @fitted.FittingMethod::base(results)
    assert_true(detached_base.cost_function() is None)
    detached_base.set_solution(@linear_algebra.QlArray::from_buffer([0.2]))
    assert_eq(curve.fitResults().solution()[0], 0.05)
    assert_eq(curve.discount(maturity), discount_before_detached_write)
    curve.resetGuess(@linear_algebra.QlArray::from_buffer([0.02]))
    assert_eq(curve.fitResults().solution()[0], 0.05)
    assert_true(
      (helper.impliedQuote() - 100.0 * @math.exp(-0.05)).abs() < 1.0e-12,
    )
    assert_true(
      !results
      .constraint()
      .test_parameters(@linear_algebra.QlArray::from_buffer([-0.01])),
    )
  })
}

///|
test "bond helper dates use the shifted final cashflow as default pillar" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    let maturity = @time.Date::new(2026, 1, 3)
    let adjusted_redemption = @time.Date::new(2026, 1, 4)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    calendar.add_holiday(maturity)
    let bond = @bonds.ZeroCouponBond::new(0, calendar, 100.0, maturity)
    let helper = @helpers.BondHelper::new(@quotes.make_quote_handle(96.0), bond)
    assert_true(
      @termstructures.BootstrapHelper::latest_date(helper) ==
      adjusted_redemption,
    )
    assert_true(
      @termstructures.BootstrapHelper::pillar_date(helper) ==
      adjusted_redemption,
    )
    assert_true(
      @termstructures.BootstrapHelper::maturity_date(helper) ==
      adjusted_redemption,
    )
    assert_true(
      @termstructures.BootstrapHelper::latest_relevant_date(helper) ==
      adjusted_redemption,
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let fitting = TestFitting::{
      state: @fitted.FittingMethodBase::new(),
      curvature: 0.0,
    }
    let curve = @fitted.FittedBondDiscountCurve::new(
      reference,
      [helper],
      day_counter,
      fitting,
    )
    assert_true(curve.maxDate() == adjusted_redemption)
    assert_true((curve.discount(adjusted_redemption) - 0.96).abs() < 1.0e-9)
  })
}

///|
struct MutatingDiscountFitting {
  state : @fitted.FittingMethodBase
  increment : Double
  captured_parameters : Ref[@linear_algebra.QlArray?]
  captured_base : Ref[@fitted.FittingMethodBase?]
}

///|
impl @fitted.FittingMethod for MutatingDiscountFitting with fn base(self) {
  self.state
}

///|
impl @fitted.FittingMethod for MutatingDiscountFitting with fn size(_) {
  1
}

///|
impl @fitted.FittingMethod for MutatingDiscountFitting with fn clone(self) {
  MutatingDiscountFitting::{
    state: self.state.copy(),
    increment: self.increment,
    captured_parameters: self.captured_parameters,
    captured_base: self.captured_base,
  }
}

///|
impl @fitted.FittingMethod for MutatingDiscountFitting with fn discount_function(
  self,
  x,
  time,
) {
  self.captured_parameters.val = Some(x)
  self.captured_base.val = Some(self.state)
  self.state.set_solution(@linear_algebra.QlArray::from_buffer([0.05]))
  x[0] += self.increment
  @math.exp(-x[0] * time)
}

///|
test "fit results and discount callbacks cannot mutate the fitted solution" {
  let reference = @time.Date::new(2025, 1, 2)
  let maturity = @time.Date::new(2030, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let fitting = MutatingDiscountFitting::{
    state: @fitted.FittingMethodBase::new(
      min_cutoff_time=0.5,
      max_cutoff_time=2.0,
    ),
    increment: 0.1,
    captured_parameters: Ref(None),
    captured_base: Ref(None),
  }
  let curve = @fitted.FittedBondDiscountCurve::with_parameters(
    reference,
    fitting,
    @linear_algebra.QlArray::from_buffer([0.08]),
    maturity,
    day_counter,
  )
  let results = curve.fitResults()
  let revision = @observe.Observable::node(curve).verify()
  let one_year = @time.Date::new(2026, 1, 2)
  assert_true((curve.discount(one_year) - @math.exp(-0.18)).abs() < 1.0e-14)
  assert_true((curve.discount_time(1.0) - @math.exp(-0.18)).abs() < 1.0e-14)
  assert_true((curve.discount_time(0.25) - @math.exp(-0.045)).abs() < 1.0e-14)
  assert_true((curve.discount_time(3.0) - @math.exp(-0.54)).abs() < 1.0e-12)
  match fitting.captured_parameters.val {
    Some(captured) => captured[0] = 0.7
    None => fail("discount callback did not receive trial coefficients")
  }
  guard fitting.captured_base.val is Some(callback_base)
  callback_base.set_solution(@linear_algebra.QlArray::from_buffer([0.7]))
  assert_eq(results.solution()[0], 0.08)
  let returned_solution = results.solution()
  returned_solution[0] = 0.4
  assert_eq(curve.fitResults().solution()[0], 0.08)
  let external_parameters = @linear_algebra.QlArray::from_buffer([0.08])
  assert_true(
    (results.discount(external_parameters, 1.0) - @math.exp(-0.18)).abs() <
    1.0e-14,
  )
  assert_eq(external_parameters[0], 0.08)
  let method : &@fitted.FittingMethod = fitting
  for (time, expected) in [(0.25, -0.045), (1.0, -0.18), (3.0, -0.54)] {
    assert_true(
      (method.discount(external_parameters, time) - @math.exp(expected)).abs() <
      1.0e-12,
    )
    assert_eq(external_parameters[0], 0.08)
  }
  match fitting.captured_parameters.val {
    Some(captured) => captured[0] = 0.9
    None => fail("discount callback did not retain its input copy")
  }
  assert_eq(curve.fitResults().solution()[0], 0.08)
  let detached_base = @fitted.FittingMethod::base(results)
  detached_base.set_solution(@linear_algebra.QlArray::from_buffer([0.2]))
  detached_base.set_guess_solution(@linear_algebra.QlArray::from_buffer([0.2]))
  detached_base.set_constrain_at_zero(false)
  assert_true(detached_base.curve() is None)
  assert_true(detached_base.cost_function() is None)
  let detached_init = Ok(detached_base.init_base(results)) catch {
    error => Err(error)
  }
  assert_true(detached_init is Err(@base.QlError::Failure(_)))
  @fitted.FittingMethod::init(results)
  assert_eq(curve.fitResults().solution()[0], 0.08)
  assert_true(curve.fitResults().constrainAtZero())
  assert_eq(@observe.Observable::node(curve).verify(), revision)
}

///|
struct NoOpOptimizer(Unit)

///|
impl @optimization.OptimizationMethod for NoOpOptimizer with fn minimize(
  _,
  _,
  _,
) {
  @optimization.Type::None
}

///|
test "reusing automatically weighted fit results preserves the original weight count" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    let first_maturity = @time.Date::new(2026, 1, 2)
    let second_maturity = @time.Date::new(2027, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let first_bond = @bonds.ZeroCouponBond::new(
      0, calendar, 100.0, first_maturity,
    )
    let second_bond = @bonds.ZeroCouponBond::new(
      0, calendar, 100.0, second_maturity,
    )
    let quote = @quotes.SimpleQuote::new(Some(96.0))
    let first_helper = @helpers.BondHelper::new(
      @quotes.quote_handle(quote),
      first_bond,
      price_type=@bonds.Dirty,
    )
    let second_helper = @helpers.BondHelper::new(
      @quotes.make_quote_handle(92.0),
      second_bond,
      price_type=@bonds.Dirty,
    )
    let fitting = TestFitting::{
      state: @fitted.FittingMethodBase::new(
        optimization_method=NoOpOptimizer(()),
      ),
      curvature: 0.0,
    }
    let original_curve = @fitted.FittedBondDiscountCurve::new(
      reference,
      [first_helper, second_helper],
      day_counter,
      fitting,
      guess=@linear_algebra.QlArray::from_buffer([0.03]),
    )
    let results = original_curve.fitResults()
    assert_eq(results.weights().length(), 2)
    quote.set_value(94.0)
    let refreshed = original_curve.fitResults()
    assert_true(refreshed.weights()[0] > results.weights()[0])
    let reduced_curve = @fitted.FittedBondDiscountCurve::new(
      reference,
      [first_helper],
      day_counter,
      results,
      guess=@linear_algebra.QlArray::from_buffer([0.03]),
    )
    let reduced_fit = Ok(reduced_curve.fitResults()) catch {
      error => Err(error)
    }
    match reduced_fit {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.contains("Given weights do not cover"))
      _ => fail("reusing a two-weight fit with one bond should fail")
    }
    let moving_curve = @fitted.FittedBondDiscountCurve::with_settlement_days(
      0,
      calendar,
      [first_helper],
      day_counter,
      results,
    )
    let moving_fit = Ok(moving_curve.fitResults()) catch { error => Err(error) }
    match moving_fit {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.contains("Given weights do not cover"))
      _ => fail("reusing a two-weight moving fit with one bond should fail")
    }
  })
}

///|
struct InitConstraintFitting {
  state : @fitted.FittingMethodBase
}

///|
impl @fitted.FittingMethod for InitConstraintFitting with fn base(self) {
  self.state
}

///|
impl @fitted.FittingMethod for InitConstraintFitting with fn size(self) {
  let fitting : &@fitted.FittingMethod = self
  if fitting.constrainAtZero() {
    1
  } else {
    2
  }
}

///|
impl @fitted.FittingMethod for InitConstraintFitting with fn clone(self) {
  InitConstraintFitting::{ state: self.state.copy(), }
}

///|
impl @fitted.FittingMethod for InitConstraintFitting with fn init(self) raise {
  self.state.set_constrain_at_zero(false)
  self.state.init_base(self)
}

///|
impl @fitted.FittingMethod for InitConstraintFitting with fn discount_function(
  self,
  x,
  time,
) {
  let fitting : &@fitted.FittingMethod = self
  let intercept = if fitting.constrainAtZero() { 1.0 } else { x[1] }
  intercept * @math.exp(-x[0] * time)
}

///|
test "derived fitting initialization can select a free zero-time coefficient" {
  let fitting = InitConstraintFitting::{
    state: @fitted.FittingMethodBase::new(),
  }
  let curve = @fitted.FittedBondDiscountCurve::with_parameters(
    @time.Date::new(2025, 1, 2),
    fitting,
    @linear_algebra.QlArray::from_buffer([0.03, 0.98]),
    @time.Date::new(2030, 1, 2),
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  assert_false(curve.fitResults().constrainAtZero())
  assert_eq(curve.discount_time(0.0, extrapolate=true), 0.98)
}

///|
struct ReferenceDateFitting {
  state : @fitted.FittingMethodBase
}

///|
impl @fitted.FittingMethod for ReferenceDateFitting with fn base(self) {
  self.state
}

///|
impl @fitted.FittingMethod for ReferenceDateFitting with fn size(_) {
  1
}

///|
impl @fitted.FittingMethod for ReferenceDateFitting with fn clone(self) {
  ReferenceDateFitting::{ state: self.state.copy(), }
}

///|
impl @fitted.FittingMethod for ReferenceDateFitting with fn discount_function(
  self,
  x,
  time,
) raise {
  guard self.state.curve() is Some(curve) else {
    fail("discount evaluation needs the fitted reference date")
  }
  let offset = if curve.referenceDate().year() == 2025 { 0.0 } else { 0.01 }
  @math.exp(-(x[0] + offset) * time)
}

///|
test "fit results evaluate using the captured curve reference date" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let fitting = ReferenceDateFitting::{
      state: @fitted.FittingMethodBase::new(),
    }
    let curve = @fitted.FittedBondDiscountCurve::with_settlement_days_parameters(
      0,
      calendar,
      fitting,
      @linear_algebra.QlArray::from_buffer([0.03]),
      @time.Date::new(2030, 1, 2),
      day_counter,
    )
    let original_discount = curve.discount_time(1.0)
    let results = curve.fitResults()
    assert_eq(results.discount(results.solution(), 1.0), original_discount)
    assert_true(@fitted.FittingMethod::base(results).curve() is None)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 2)))
    assert_eq(results.discount(results.solution(), 1.0), original_discount)
    let refreshed = curve.fitResults()
    assert_eq(
      refreshed.discount(refreshed.solution(), 1.0),
      curve.discount_time(1.0),
    )
    assert_true(curve.discount_time(1.0) < original_discount)
  })
}
