///|
struct ConstantForward {
  core : @yield.ForwardRateStructureBase
  rate : Double
}

///|
impl @observe.Observable for ConstantForward with fn node(self) {
  self.core.zero_base().yield_base().term_structure().node
}

///|
impl @curvebase.TermStructure for ConstantForward with fn base(self) {
  self.core.zero_base().yield_base().term_structure()
}

///|
impl @curvebase.TermStructure for ConstantForward with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @yield.YieldTermStructure for ConstantForward with fn yield_base(self) {
  self.core.zero_base().yield_base()
}

///|
impl @yield.YieldTermStructure for ConstantForward with fn zero_yield_impl(
  self,
  time,
) {
  @yield.ForwardRateStructure::integrated_zero_yield(self, time)
}

///|
impl @yield.ZeroYieldStructure for ConstantForward with fn zero_base(self) {
  self.core.zero_base()
}

///|
impl @yield.ForwardRateStructure for ConstantForward with fn forward_impl(
  self,
  _,
) {
  self.rate
}

///|
fn discount_zero_structure(
  curve : &@yield.ZeroYieldStructure,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::discount_time(curve, 1.0)
}

///|
fn discount_yield_structure(
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  curve.discount_time(1.0)
}

///|
test "forward-rate trait object can be used directly as either yield structure" {
  let reference = @time.Date::new(2025, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let core = @yield.ForwardRateStructureBase::with_reference_date(
    reference,
    day_counter~,
  )
  let curve : &@yield.ForwardRateStructure = ConstantForward::{
    core,
    rate: 0.04,
  }
  assert_eq(
    @yield.ForwardRateStructure::integrated_zero_yield(curve, 0.0),
    0.04,
  )
  @testkit.assert_close_fraction(
    discount_zero_structure(curve),
    @math.exp(-0.04),
    1.0e-12,
  )
  @testkit.assert_close_fraction(
    discount_yield_structure(curve),
    @math.exp(-0.04),
    1.0e-12,
  )
}
