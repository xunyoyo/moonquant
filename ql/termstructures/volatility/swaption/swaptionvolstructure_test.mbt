///|
struct TestSmile {
  state : @volatility.SmileSectionBase
}

///|
struct TestSwaption {
  node_ : @observe.Node
  state : @swaption.SwaptionVolatilityStructureBase
  tenor : @time.Period
}

///|
impl @observe.Observable for TestSwaption with fn node(self) {
  self.node_
}

///|
impl @curvebase.TermStructure for TestSwaption with fn base(self) {
  self.state.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for TestSwaption with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @volatility.VolatilityTermStructure for TestSwaption with fn volatility_base(
  self,
) {
  self.state.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for TestSwaption with fn min_strike(_) {
  0.0
}

///|
impl @volatility.VolatilityTermStructure for TestSwaption with fn max_strike(_) {
  1.0
}

///|
impl @swaption.SwaptionVolatilityStructure for TestSwaption with fn swaption_base(
  self,
) {
  self.state
}

///|
impl @swaption.SwaptionVolatilityStructure for TestSwaption with fn max_swap_tenor_parts(
  self,
) {
  (self.tenor.length(), self.tenor.units())
}

///|
impl @swaption.SwaptionVolatilityStructure for TestSwaption with fn volatility_impl(
  _,
  _,
  _,
  _,
) {
  0.2
}

///|
impl @swaption.SwaptionVolatilityStructure for TestSwaption with fn smile_section_impl(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("test swaption has no smile section")
}

///|
impl @observe.Observable for TestSmile with fn node(self) {
  self.state.node()
}

///|
impl @volatility.SmileSection for TestSmile with fn base(self) {
  self.state
}

///|
impl @volatility.SmileSection for TestSmile with fn min_strike(_) {
  0.0
}

///|
impl @volatility.SmileSection for TestSmile with fn max_strike(_) {
  1.0
}

///|
impl @volatility.SmileSection for TestSmile with fn atm_level(_) {
  0.05
}

///|
impl @volatility.SmileSection for TestSmile with fn volatility_impl(_, strike) raise @base.QlError {
  @base.ql_require(strike > 0.0, "test smile requires a positive strike")
  0.2
}

///|
test "SmileSection with a floating reference date reprices after a settings update" {
  @observe.with_saved_settings(() => {
    let first = @time.Date::new(2025, 1, 1)
    let later = first.add_days(1)
    let expiration = first.add_days(365)
    @observe.Settings::set(evaluation_date=Some(first))
    let fixture : TestSmile = {
      state: @volatility.SmileSectionBase::with_exercise_date(
        expiration,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    }
    let section : &@volatility.SmileSection = fixture
    assert_eq(section.exercise_time(), 1.0)
    @observe.ObservableSettings::disable_updates(deferred=true)
    @observe.Settings::set(evaluation_date=Some(later))
    assert_eq(section.exercise_time(), 1.0)
    assert_eq(section.reference_date(), first)
    @observe.ObservableSettings::enable_updates()
    assert_eq(section.reference_date(), later)
    assert_eq(section.exercise_time(), 364.0 / 365.0)
    @observe.Settings::set(evaluation_date=Some(expiration.add_days(1)))
    let rejected = Ok(section.exercise_time()) catch { error => Err(error) }
    assert_true(rejected is Err(@base.Requirement(_)))
  })
}

///|
test "SmileSection prices the zero strike and converts volatility through its trait object" {
  let fixture : TestSmile = {
    state: @volatility.SmileSectionBase::with_exercise_time(1.0),
  }
  let section : &@volatility.SmileSection = fixture
  assert_eq(section.option_price(0.0), 0.05)
  assert_eq(section.option_price(0.0, option_type=@volatility.Put), 0.0)
  let missing = Ok(section.reference_date()) catch { error => Err(error) }
  assert_true(missing is Err(@base.Requirement(_)))
  let normal = section.volatility_as(0.05, @volatility.Normal)
  let price = section.option_price(0.05)
  assert_true((normal / (2.0 * @base.M_PI).sqrt() - price).abs() < 1.0e-14)
  let normal_otm = section.volatility_as(0.06, @volatility.Normal)
  assert_true(normal_otm > 0.0)
  let shifted = section.volatility_as(
    0.05,
    @volatility.ShiftedLognormal,
    shift=0.01,
  )
  assert_true(shifted > 0.0 && shifted < 0.2)
}

///|
test "maximum swap tenor access returns an independent period" {
  let curve = TestSwaption::{
    node_: @observe.Node::new(),
    state: @swaption.SwaptionVolatilityStructureBase::new(@time.Following),
    tenor: @time.Period::new(10, @time.Years),
  }
  let returned = @swaption.SwaptionVolatilityStructure::max_swap_tenor(curve)
  returned.mul_assign(2)
  let (length, units) = @swaption.SwaptionVolatilityStructure::max_swap_tenor_parts(
    curve,
  )
  assert_eq(length, 10)
  assert_eq(units, @time.Years)
  assert_eq(
    @swaption.SwaptionVolatilityStructure::max_swap_tenor(curve).length(),
    10,
  )
}
