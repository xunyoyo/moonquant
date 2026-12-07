///|
test "localbootstrap interpolation observes trial writes to curve data" {
  let times = [0.0, 1.0, 2.0]
  let data = [1.0, 1.1, 1.2, 1.3]
  let interpolator = @interpolations.ConvexMonotone::new()
  let interpolation = interpolator.local_interpolate(
    times,
    data,
    2,
    @interpolations.Interpolation::new(),
    4,
  )
  let initial_value = interpolation.call(1.5)

  data[2] = 1.8
  interpolation.update()

  assert_true(interpolation.call(1.5) != initial_value)
}

///|
priv struct LocalBootstrapTestCurve {
  term_base : @curvebase.TermStructureBase
  reference_date : @time.Date
  mut helpers : Array[&BootstrapHelper]
  mut dates : Array[@time.Date]
  mut times : Array[Double]
  mut data : Array[Double]
  mut interpolation : @interpolations.Interpolation
  fail_guess : Bool
}

///|
impl @observe.Observable for LocalBootstrapTestCurve with fn node(self) {
  self.term_base.node
}

///|
impl @curvebase.TermStructure for LocalBootstrapTestCurve with fn base(self) {
  self.term_base
}

///|
impl @curvebase.TermStructure for LocalBootstrapTestCurve with fn max_date(self) {
  self.dates.last().unwrap_or(self.reference_date)
}

///|
impl @curvebase.TermStructure for LocalBootstrapTestCurve with fn time_from_reference(
  self,
  date,
) {
  date.days_since(self.reference_date).to_double()
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn instruments(self) {
  self.helpers
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn set_instruments(
  self,
  helpers,
) {
  self.helpers = helpers
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn dates(self) {
  self.dates
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn set_dates(
  self,
  dates,
) {
  self.dates = dates
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn times(self) {
  self.times
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn set_times(
  self,
  times,
) {
  self.times = times
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn data(self) {
  self.data.copy()
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn data_buffer(self) {
  self.data
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn set_data(
  self,
  data,
) {
  self.data = data.copy()
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn accuracy(_) {
  1.0e-12
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn interpolation(self) {
  self.interpolation
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.interpolation = interpolation.copy()
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn interpolator(_) {
  @interpolations.ConvexMonotone::new()
}

///|
impl LocalBootstrapCurve for LocalBootstrapTestCurve with fn traits(self) {
  self
}

///|
impl LocalBootstrapTraits for LocalBootstrapTestCurve with fn initial_date(
  self,
  _,
) {
  self.reference_date
}

///|
impl LocalBootstrapTraits for LocalBootstrapTestCurve with fn initial_value(
  _,
  _,
) {
  1.0
}

///|
impl LocalBootstrapTraits for LocalBootstrapTestCurve with fn guess(
  self,
  i,
  curve,
  _,
  _,
) raise {
  if self.fail_guess {
    return curve.interpolation().call(-1.0)
  }
  curve.interpolation().call(curve.times()[i])
}

///|
impl LocalBootstrapTraits for LocalBootstrapTestCurve with fn update_guess(
  _,
  data,
  guess,
  i,
) {
  data[i] = guess
}

///|
priv struct LocalBootstrapTestHelper {
  base : BootstrapHelperBase
  curve : LocalBootstrapTestCurve
  end_time : Double
}

///|
impl @observe.Observable for LocalBootstrapTestHelper with fn node(self) {
  self.base.node
}

///|
impl BootstrapHelper for LocalBootstrapTestHelper with fn base(self) {
  self.base
}

///|
impl BootstrapHelper for LocalBootstrapTestHelper with fn implied_quote(self) raise {
  let interpolation = self.curve.interpolation
  interpolation.primitive(self.end_time) -
  interpolation.primitive(self.end_time - 1.0)
}

///|
fn local_bootstrap_test_curve(
  fail_guess : Bool,
) -> LocalBootstrapTestCurve raise @base.QlError {
  let reference_date = @time.Date::new(2024, 1, 1)
  let curve : LocalBootstrapTestCurve = {
    term_base: @curvebase.TermStructureBase::with_reference_date(reference_date),
    reference_date,
    helpers: [],
    dates: [],
    times: [],
    data: [],
    interpolation: @interpolations.Interpolation::new(),
    fail_guess,
  }
  for (day, quote) in [(3, 1.30), (1, 1.10), (2, 1.20)] {
    let date = reference_date.add_days(day)
    let base = BootstrapHelperBase::new(@quotes.Value(quote))
    base.set_maturity_date(date)
    base.set_pillar_date(date)
    let helper : LocalBootstrapTestHelper = {
      base,
      curve,
      end_time: day.to_double(),
    }
    curve.helpers.push(helper)
  }
  curve
}

///|
test "localbootstrap calibrates helper quotes across both windows" {
  let curve = local_bootstrap_test_curve(false)
  let bootstrap = LocalBootstrap::new()
  bootstrap.setup(curve)
  bootstrap.calculate()
  for helper in curve.helpers {
    assert_true(helper.quote_error().abs() < 1.0e-9)
  }
}

///|
test "localbootstrap propagates a curve lookup error from guess" {
  let curve = local_bootstrap_test_curve(true)
  let bootstrap = LocalBootstrap::new()
  bootstrap.setup(curve)
  let expected = {
    let probe = @interpolations.Linear::interpolate([0.0, 1.0], [1.0, 1.0])
    try probe.call(-1.0) catch {
      error => error.message()
    } noraise {
      _ => fail("expected an interpolation range error")
    }
  }
  try bootstrap.calculate() catch {
    @base.QlError::Requirement(message) => {
      assert_true(message.contains("extrapolation"))
      assert_true(expected.contains("extrapolation"))
    }
    error => fail("unexpected error: \{error}")
  } noraise {
    _ => fail("expected guess to raise")
  }
}

///|
test "localbootstrap penalty exposes absolute quote errors through CostFunction" {
  let curve = local_bootstrap_test_curve(false)
  let bootstrap = LocalBootstrap::new()
  bootstrap.setup(curve)
  bootstrap.calculate()
  let penalty : &@optimization.CostFunction = PenaltyFunction::new(
    curve,
    1,
    curve.helpers,
    0,
    2,
  )
  let trial = @linear_algebra.QlArray::from_iter([1.12, 1.19].iter())
  let errors = penalty.values(trial)
  assert_eq(errors.length(), 2)
  assert_true((errors[0] - 0.02).abs() < 1.0e-12)
  assert_true((errors[1] - 0.01).abs() < 1.0e-12)
  assert_true((penalty.value(trial) - 0.03).abs() < 1.0e-12)
}
