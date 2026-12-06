///|
struct VolatilityOnlyBlackCurve {
  state : BlackVolTermStructureBase
  node_ : @observe.Node
}

///|
impl @observe.Observable for VolatilityOnlyBlackCurve with fn node(self) {
  self.node_
}

///|
impl @curvebase.TermStructure for VolatilityOnlyBlackCurve with fn base(self) {
  self.state.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for VolatilityOnlyBlackCurve with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @volatility.VolatilityTermStructure for VolatilityOnlyBlackCurve with fn min_strike(
  _,
) {
  0.0
}

///|
impl @volatility.VolatilityTermStructure for VolatilityOnlyBlackCurve with fn volatility_base(
  self,
) {
  self.state.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for VolatilityOnlyBlackCurve with fn max_strike(
  _,
) {
  1000.0
}

///|
impl BlackVolTermStructure for VolatilityOnlyBlackCurve with fn black_vol_base(
  self,
) {
  self.state
}

///|
impl BlackVolTermStructure for VolatilityOnlyBlackCurve with fn black_vol_impl(
  _,
  _,
  _,
) {
  0.2
}

///|
impl BlackVolatilityTermStructure for VolatilityOnlyBlackCurve with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
struct VarianceOnlyBlackCurve {
  state : BlackVolTermStructureBase
  node_ : @observe.Node
}

///|
impl @observe.Observable for VarianceOnlyBlackCurve with fn node(self) {
  self.node_
}

///|
impl @curvebase.TermStructure for VarianceOnlyBlackCurve with fn base(self) {
  self.state.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for VarianceOnlyBlackCurve with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @volatility.VolatilityTermStructure for VarianceOnlyBlackCurve with fn min_strike(
  _,
) {
  0.0
}

///|
impl @volatility.VolatilityTermStructure for VarianceOnlyBlackCurve with fn volatility_base(
  self,
) {
  self.state.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for VarianceOnlyBlackCurve with fn max_strike(
  _,
) {
  1000.0
}

///|
impl BlackVolTermStructure for VarianceOnlyBlackCurve with fn black_vol_base(
  self,
) {
  self.state
}

///|
impl BlackVolTermStructure for VarianceOnlyBlackCurve with fn black_variance_impl(
  _,
  _,
  _,
) {
  0.04
}

///|
impl BlackVarianceTermStructure for VarianceOnlyBlackCurve with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
test "Black volatility and variance adapters provide the parent query hooks" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let volatility_curve : &BlackVolTermStructure = VolatilityOnlyBlackCurve::{
    state: BlackVolTermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    ),
    node_: @observe.Node::new(),
  }
  let variance_curve : &BlackVolTermStructure = VarianceOnlyBlackCurve::{
    state: BlackVolTermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    ),
    node_: @observe.Node::new(),
  }
  let one_year = reference_date.add_days(365)
  assert_true(
    (volatility_curve.black_variance(one_year, 100.0) - 0.04).abs() < 1.0e-14,
  )
  assert_true((variance_curve.black_vol(one_year, 100.0) - 0.2).abs() < 1.0e-14)
}
