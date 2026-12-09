///|
priv struct TestInflationBootstrapCurve {
  state : @inflation.InflationTermStructureBase
  mut last_date : @time.Date
  mut instruments_ : Array[&@termstructures.BootstrapHelper]
  mut dates_ : Array[@time.Date]
  mut times_ : Array[Double]
  mut data_ : Array[Double]
  mut interpolation_ : @interpolations.Interpolation
  interpolator_ : @interpolations.InterpolationFactory
  interpolator_type_ : @piecewise.StandardBootstrapInterpolator
  traits_ : YoYInflationTraits
  accuracy_ : Double
}

///|
fn inflation_traits_test_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, values, update) => {
    @interpolations.Linear::interpolate(times, values, update~)
  })
}

///|
impl @observe.Observable for TestInflationBootstrapCurve with fn node(self) {
  self.state.term_structure().node
}

///|
impl @curvebase.TermStructure for TestInflationBootstrapCurve with fn base(self) {
  self.state.term_structure()
}

///|
impl @curvebase.TermStructure for TestInflationBootstrapCurve with fn max_date(
  self,
) {
  self.last_date
}

///|
impl @curvebase.TermStructure for TestInflationBootstrapCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
}

///|
impl @inflation.InflationTermStructure for TestInflationBootstrapCurve with fn inflation_base(
  self,
) {
  self.state
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn instruments(
  self,
) {
  self.instruments_.copy()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_instruments(
  self,
  values,
) {
  self.instruments_ = values
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn dates(
  self,
) {
  self.dates_.copy()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_dates(
  self,
  values,
) {
  self.dates_ = values
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn times(
  self,
) {
  self.times_.copy()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_times(
  self,
  values,
) {
  self.times_ = values
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn accuracy(
  self,
) {
  self.accuracy_
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_max_date(
  self,
  date,
) {
  self.last_date = date
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn data(
  self,
) {
  self.data_.copy()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_data(
  self,
  values,
) {
  self.data_ = values
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn interpolation(
  self,
) {
  self.interpolation_
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_interpolation(
  self,
  value,
) {
  self.interpolation_ = value
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn interpolator(
  self,
) {
  self.interpolator_
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn interpolator_type(
  self,
) {
  self.interpolator_type_
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn traits(
  self,
) {
  self.traits_
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn moving(
  self,
) {
  self.state.term_structure().moving
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn register_helper(
  _,
  _,
) raise @base.QlError {
  ()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn set_calculated(
  _,
  _,
) {
  ()
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn transform_direct(
  _,
  value,
  _,
) {
  value
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn transform_inverse(
  _,
  value,
  _,
) {
  value
}

///|
impl @piecewise.BootstrapCurve for TestInflationBootstrapCurve with fn global_guess(
  _,
  _,
) {
  None
}

///|
test "inflation traits callbacks read base date and year-on-year base rate" {
  let reference_date = @time.Date::new(2019, 1, 1)
  let base_date = @time.Date::new(2020, 1, 1)
  let curve = TestInflationBootstrapCurve::{
    state: @inflation.InflationTermStructureBase::with_reference_date(
      reference_date,
      base_date,
      @time.Annual,
      base_rate=0.037,
    ),
    last_date: @time.Date::new(2021, 1, 1),
    instruments_: [],
    dates_: [],
    times_: [],
    data_: [],
    interpolation_: @interpolations.Interpolation::new(),
    interpolator_: inflation_traits_test_factory(),
    interpolator_type_: @piecewise.StandardBootstrapInterpolator::Linear,
    traits_: YoYInflationTraits::new(),
    accuracy_: 1.0e-12,
  }
  let bootstrap_curve : &@piecewise.BootstrapCurve = curve
  assert_eq(
    @piecewise.BootstrapTraits::initial_date(
      YoYInflationTraits::new(),
      bootstrap_curve,
    ),
    base_date,
  )
  assert_eq(
    @piecewise.BootstrapTraits::initial_date(
      ZeroInflationTraits::new(),
      bootstrap_curve,
    ),
    base_date,
  )
  assert_eq(
    @piecewise.BootstrapTraits::initial_value(
      YoYInflationTraits::new(),
      bootstrap_curve,
    ),
    0.037,
  )
  assert_eq(
    @piecewise.BootstrapTraits::initial_value(
      ZeroInflationTraits::new(),
      bootstrap_curve,
    ),
    0.02,
  )
}
