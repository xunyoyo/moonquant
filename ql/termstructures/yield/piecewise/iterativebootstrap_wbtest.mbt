///|
priv struct BootstrapTestInterpolator {}

///|
impl BootstrapInterpolator for BootstrapTestInterpolator with fn global(_) {
  false
}

///|
impl BootstrapInterpolator for BootstrapTestInterpolator with fn required_points(
  _,
) {
  2
}

///|
impl BootstrapInterpolator for BootstrapTestInterpolator with fn factory(_) {
  bootstrap_test_factory()
}

///|
priv struct BootstrapTestTraits {
  update_first_node : Bool
  mut initial_value_calls : Int32
  mut guess_fn : ((Int32, &BootstrapCurve, Bool) -> Double)?
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn initial_date(_, curve) raise {
  @curvebase.TermStructure::reference_date(curve)
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn initial_value(self, _) {
  self.initial_value_calls += 1
  1.0
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn min_value_after(
  _,
  _,
  _,
  _,
  _,
) {
  0.0
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn max_value_after(
  _,
  _,
  _,
  _,
  _,
) {
  1.0
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn guess(
  self,
  i,
  curve,
  valid,
  _,
) {
  if self.guess_fn is Some(f) {
    f(i, curve, valid)
  } else if valid {
    curve.data()[i]
  } else {
    0.5
  }
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn update_guess(
  self,
  data,
  guess,
  index,
) {
  if self.update_first_node && index == 1 {
    data[0] = guess
  }
  data[index] = guess
}

///|
impl BootstrapTraits for BootstrapTestTraits with fn max_iterations(_) {
  20
}

///|
priv struct BootstrapTestHelper {
  base : @termstructures.BootstrapHelperBase
  price : () -> Double raise @base.QlError
}

///|
impl @observe.Observable for BootstrapTestHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for BootstrapTestHelper with fn base(self) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for BootstrapTestHelper with fn implied_quote(
  self,
) raise {
  (self.price)()
}

///|
fn bootstrap_test_helper(
  date : @time.Date,
  latest_relevant_date : @time.Date,
  quote : @quotes.QuoteHandleInput,
  curve : BootstrapTestCurve,
) -> &@termstructures.BootstrapHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(quote)
  base.set_earliest_date(date)
  base.set_latest_date(date)
  base.set_maturity_date(date)
  base.set_latest_relevant_date(latest_relevant_date)
  base.set_pillar_date(date)
  BootstrapTestHelper::{ base, price: () => curve.value_at(date), }
}

///|
priv struct BootstrapTestCurve {
  term_base : @curvebase.TermStructureBase
  mut instruments_ : Array[&@termstructures.BootstrapHelper]
  mut dates_ : Array[@time.Date]
  mut times_ : Array[Double]
  mut data_ : Array[Double]
  mut max_date_ : @time.Date
  mut interpolation_ : @interpolations.Interpolation
  interpolator_ : @interpolations.InterpolationFactory
  interpolator_type_ : BootstrapTestInterpolator
  traits_ : BootstrapTestTraits
  accuracy_ : Double
  lazy_base : @observe.LazyObjectBase
  mut inverse_calls : Int32
  mut global_guess_fn : ((Bool) -> (Array[Double], Bool))?
}

///|
fn bootstrap_test_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, values, update) => {
    @interpolations.Linear::interpolate(times, values, update~)
  })
}

///|
fn bootstrap_test_curve(
  reference_date : @time.Date,
  helpers : Array[(@time.Date, @time.Date, Double)],
  moving~ : Bool = false,
  update_first_node~ : Bool = false,
  interpolator~ : @interpolations.InterpolationFactory = bootstrap_test_factory(),
) -> BootstrapTestCurve raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let term_base = if moving {
    let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
    @curvebase.TermStructureBase::with_settlement_days(
      0,
      @time.Calendar::new(implementation=Some(null_calendar)),
      day_counter~,
    )
  } else {
    @curvebase.TermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    )
  }
  let curve = BootstrapTestCurve::{
    term_base,
    instruments_: [],
    dates_: [],
    times_: [],
    data_: [],
    max_date_: reference_date,
    interpolation_: @interpolations.Interpolation::new(),
    interpolator_: interpolator,
    interpolator_type_: BootstrapTestInterpolator::{ },
    traits_: BootstrapTestTraits::{
      update_first_node,
      initial_value_calls: 0,
      guess_fn: None,
    },
    accuracy_: 1.0e-12,
    lazy_base: @observe.LazyObjectBase::new(),
    inverse_calls: 0,
    global_guess_fn: None,
  }
  curve.lazy_base.node().register_with(curve.term_base.node)
  for helper in helpers {
    let (pillar, latest_relevant_date, quote) = helper
    curve.instruments_.push(
      bootstrap_test_helper(
        pillar,
        latest_relevant_date,
        @quotes.Value(quote),
        curve,
      ),
    )
  }
  curve
}

///|
fn BootstrapTestCurve::value_at(
  self : BootstrapTestCurve,
  date : @time.Date,
) -> Double raise @base.QlError {
  let t = @curvebase.TermStructure::time_from_reference(self, date)
  self.interpolation_.call(t)
}

///|
impl @observe.Observable for BootstrapTestCurve with fn node(self) {
  self.term_base.node
}

///|
impl @curvebase.TermStructure for BootstrapTestCurve with fn base(self) {
  self.term_base
}

///|
impl @curvebase.TermStructure for BootstrapTestCurve with fn max_date(self) {
  self.max_date_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn instruments(self) {
  self.instruments_.copy()
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_instruments(self, values) {
  self.instruments_ = values
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn dates(self) {
  self.dates_.copy()
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_dates(self, values) {
  self.dates_ = values
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn times(self) {
  self.times_.copy()
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_times(self, values) {
  self.times_ = values
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn accuracy(self) {
  self.accuracy_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_max_date(self, date) {
  self.max_date_ = date
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn data(self) {
  self.data_.copy()
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_data(self, values) {
  self.data_ = values
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn interpolation(self) {
  self.interpolation_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_interpolation(
  self,
  value,
) {
  self.interpolation_ = value
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn interpolator(self) {
  self.interpolator_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn interpolator_type(self) {
  self.interpolator_type_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn traits(self) {
  self.traits_
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn moving(self) {
  self.term_base.moving
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn register_helper(self, helper) raise @base.QlError {
  @observe.Observable::node(self).register_with_observables(
    @observe.Observable::node(helper),
  )
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn transform_direct(_, value, _) {
  value
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn transform_inverse(
  self,
  value,
  _,
) {
  self.inverse_calls += 1
  value
}

///|
impl BootstrapCurve for BootstrapTestCurve with fn global_guess(self, valid) {
  self.global_guess_fn.map(f => f(valid))
}

///|
test "iterativebootstrap::converges across multiple pillars" {
  let reference_date = @time.Date::new(2024, 1, 1)
  let first_date = @time.Date::new(2025, 1, 1)
  let second_date = @time.Date::new(2026, 1, 1)
  let first_latest_relevant_date = @time.Date::new(2025, 6, 1)
  let second_latest_relevant_date = @time.Date::new(2026, 6, 1)
  let curve = bootstrap_test_curve(reference_date, [
    (second_date, second_latest_relevant_date, 0.6),
    (first_date, first_latest_relevant_date, 0.4),
  ])
  let bootstrap = IterativeBootstrap::new()
  bootstrap.setup(curve)
  bootstrap.calculate()
  assert_eq(BootstrapCurve::data(curve)[1], 0.4)
  assert_eq(BootstrapCurve::data(curve)[2], 0.6)
  assert_true((curve.value_at(first_date) - 0.4).abs() <= 1.0e-12)
  assert_true((curve.value_at(second_date) - 0.6).abs() <= 1.0e-12)
}

///|
test "iterativebootstrap::duplicate pillars raise" {
  let reference_date = @time.Date::new(2024, 1, 1)
  let pillar = @time.Date::new(2025, 1, 1)
  let curve = bootstrap_test_curve(reference_date, [
    (pillar, pillar, 0.4),
    (pillar, pillar, 0.6),
  ])
  let bootstrap = IterativeBootstrap::new()
  bootstrap.setup(curve)
  let result = try {
    bootstrap.calculate()
    None
  } catch {
    error => Some(error)
  }
  assert_true(result is Some(@base.QlError::Requirement(_)))
}

///|
test "iterativebootstrap::latest relevant date must increase" {
  let reference_date = @time.Date::new(2024, 1, 1)
  let first_date = @time.Date::new(2025, 1, 1)
  let second_date = @time.Date::new(2026, 1, 1)
  let curve = bootstrap_test_curve(reference_date, [
    (first_date, second_date, 0.4),
    (second_date, first_date, 0.6),
  ])
  let bootstrap = IterativeBootstrap::new()
  bootstrap.setup(curve)
  let result = try {
    bootstrap.calculate()
    None
  } catch {
    error => Some(error)
  }
  assert_true(result is Some(@base.QlError::Requirement(_)))
}

///|
test "iterativebootstrap::dontThrow selects minimum error sample" {
  let pillar = @time.Date::new(2025, 1, 1)
  let curve = bootstrap_test_curve(@time.Date::new(2024, 1, 1), [
    (pillar, pillar, 1.3),
  ])
  let bootstrap = IterativeBootstrap::new(
    min_value=0.0,
    max_value=1.0,
    max_evaluations=1,
    dont_throw=true,
    dont_throw_steps=10,
  )
  bootstrap.setup(curve)
  bootstrap.calculate()
  assert_eq(BootstrapCurve::data(curve)[1], 1.0)
}

///|
test "iterativebootstrap::linear discount helper sees every trial value" {
  let pillar = @time.Date::new(2025, 1, 1)
  let curve = bootstrap_test_curve(@time.Date::new(2024, 1, 1), [
    (pillar, pillar, 0.95),
  ])
  let bootstrap = IterativeBootstrap::new(min_value=0.8, max_value=1.0)
  bootstrap.setup(curve)
  bootstrap.calculate()
  assert_eq(BootstrapCurve::data(curve)[0], 1.0)
  assert_true((BootstrapCurve::data(curve)[1] - 0.95).abs() <= 1.0e-12)
  assert_true((curve.value_at(pillar) - 0.95).abs() <= 1.0e-12)
}

///|
test "iterativebootstrap::moving curve refreshes the warm interpolation grid" {
  @observe.with_saved_settings(fn() raise {
    let first_reference_date = @time.Date::new(2024, 1, 1)
    let second_reference_date = @time.Date::new(2024, 2, 1)
    let pillar = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(first_reference_date))
    let curve = bootstrap_test_curve(
      first_reference_date,
      [(pillar, pillar, 0.95)],
      moving=true,
    )
    let bootstrap = IterativeBootstrap::new(min_value=0.8, max_value=1.0)
    bootstrap.setup(curve)
    bootstrap.calculate()
    assert_true((curve.interpolation_.x_max() - 366.0 / 365.0).abs() <= 1.0e-12)
    @observe.Settings::set(evaluation_date=Some(second_reference_date))
    bootstrap.calculate()
    assert_eq(curve.traits_.initial_value_calls, 1)
    assert_true((curve.interpolation_.x_max() - 335.0 / 365.0).abs() <= 1.0e-12)
    assert_true((curve.value_at(pillar) - 0.95).abs() <= 1.0e-12)
  })
}

///|
test "iterativebootstrap::fallback commits only the selected first pillar" {
  let reference_date = @time.Date::new(2024, 1, 1)
  let pillar = @time.Date::new(2025, 1, 1)
  let curve = bootstrap_test_curve(
    reference_date,
    [(pillar, pillar, 0.01)],
    update_first_node=true,
  )
  let bootstrap = IterativeBootstrap::new(
    min_value=0.02,
    max_value=0.10,
    dont_throw=true,
  )
  bootstrap.setup(curve)
  bootstrap.calculate()
  let data = BootstrapCurve::data(curve)
  assert_true((data[0] - 0.10).abs() <= 1.0e-12)
  assert_eq(data[1], 0.02)
  assert_true((curve.value_at(reference_date) - 0.10).abs() <= 1.0e-12)
  assert_true((curve.value_at(pillar) - 0.02).abs() <= 1.0e-12)
}

///|
test "iterativebootstrap::retry factors must be at least one" {
  let max_factor = try {
    let _ = IterativeBootstrap::new(max_factor=0.9)
    None
  } catch {
    error => Some(error)
  }
  let min_factor = try {
    let _ = IterativeBootstrap::new(min_factor=0.9)
    None
  } catch {
    error => Some(error)
  }
  assert_true(max_factor is Some(@base.QlError::Requirement(_)))
  assert_true(min_factor is Some(@base.QlError::Requirement(_)))
}
