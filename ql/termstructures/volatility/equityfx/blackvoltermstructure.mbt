// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvoltermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvoltermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2026 Yassine Idyiahia

///|
/// Shared state for Black-volatility term structures.
pub struct BlackVolTermStructureBase {
  priv volatility_base_ : @volatility.VolatilityTermStructureBase
}

///|
/// Constructs a Black-volatility term structure whose reference date is supplied by an override.
pub fn BlackVolTermStructureBase::new(
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> BlackVolTermStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::new(
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
/// Constructs a Black-volatility term structure with a fixed reference date.
pub fn BlackVolTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar~ : @time.Calendar = @time.Calendar::new(),
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> BlackVolTermStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
/// Constructs a Black-volatility term structure whose reference date moves with the evaluation date.
pub fn BlackVolTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> BlackVolTermStructureBase raise @base.QlError {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
pub fn BlackVolTermStructureBase::volatility_base(
  self : BlackVolTermStructureBase,
) -> @volatility.VolatilityTermStructureBase {
  self.volatility_base_
}

///|
/// Black-volatility term structure interface. The implementation hooks correspond to protected C++ methods.
/// Visitor callbacks are typed directly because MoonBit cannot dynamically cast an AcyclicVisitor, per K0001.
pub(open) trait BlackVolTermStructure: @volatility.VolatilityTermStructure {
  fn black_vol_base(Self) -> BlackVolTermStructureBase
  /// Maps the C++ dynamic_pointer_cast in blackscholesprocess.cpp.依据 D0183。
  fn as_black_constant_vol(Self) -> BlackConstantVol? = _
  /// Maps the C++ dynamic_pointer_cast in blackscholesprocess.cpp.依据 D0183。
  fn as_black_variance_curve(Self) -> BlackVarianceCurve? = _
  fn volatility_base(Self) -> @volatility.VolatilityTermStructureBase = _
  fn black_variance_impl(Self, Double, Double) -> Double raise @base.QlError = _
  fn black_vol_impl(Self, Double, Double) -> Double raise @base.QlError = _
  fn smile_section_impl(Self, Double) -> &@volatility.SmileSection raise @base.QlError = _
  fn atm_level(Self, Double) -> Double raise @base.QlError = _
  fn black_vol(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_vol_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_forward_vol(
    Self,
    @time.Date,
    @time.Date,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_forward_vol_time(Self, Double, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_forward_variance(
    Self,
    @time.Date,
    @time.Date,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_forward_variance_time(
    Self,
    Double,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn smile_section(Self, @time.Date, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_time(Self, Double, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&BlackVolTermStructure]) -> Unit raise = _
}

///|
impl BlackVolTermStructure with fn as_black_constant_vol(_) {
  None
}

///|
impl BlackVolTermStructure with fn as_black_variance_curve(_) {
  None
}

///|
impl BlackVolTermStructure with fn volatility_base(self) {
  self.black_vol_base().volatility_base()
}

///|
impl BlackVolTermStructure with fn atm_level(_, _) {
  @base.QL_MAX_REAL
}

///|
impl BlackVolTermStructure with fn black_variance_impl(self, time, strike) raise @base.QlError {
  let volatility = self.black_vol_impl(time, strike)
  volatility * volatility * time
}

///|
impl BlackVolTermStructure with fn black_vol_impl(self, time, strike) raise @base.QlError {
  let non_zero_maturity = if time == 0.0 { 0.00001 } else { time }
  let variance = self.black_variance_impl(non_zero_maturity, strike)
  (variance / non_zero_maturity).sqrt()
}

///|
impl BlackVolTermStructure with fn black_vol(
  self,
  maturity,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  let term_structure = structure_base.term_structure()
  term_structure.check_range_date(self, maturity, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  self.black_vol_impl(self.time_from_reference(maturity), strike)
}

///|
impl BlackVolTermStructure with fn black_vol_time(
  self,
  maturity,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  let term_structure = structure_base.term_structure()
  term_structure.check_range_time(self, maturity, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  self.black_vol_impl(maturity, strike)
}

///|
impl BlackVolTermStructure with fn black_variance(
  self,
  maturity,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  let term_structure = structure_base.term_structure()
  term_structure.check_range_date(self, maturity, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  self.black_variance_impl(self.time_from_reference(maturity), strike)
}

///|
impl BlackVolTermStructure with fn black_variance_time(
  self,
  maturity,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  let term_structure = structure_base.term_structure()
  term_structure.check_range_time(self, maturity, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  self.black_variance_impl(maturity, strike)
}

///|
impl BlackVolTermStructure with fn black_forward_vol(
  self,
  date1,
  date2,
  strike,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(date1 <= date2, "date1 later than date2")
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  structure_base.term_structure().check_range_date(self, date2, extrapolate)
  self.black_forward_vol_time(
    self.time_from_reference(date1),
    self.time_from_reference(date2),
    strike,
    extrapolate~,
  )
}

///|
impl BlackVolTermStructure with fn black_forward_vol_time(
  self,
  time1,
  time2,
  strike,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(time1 <= time2, "time1 later than time2")
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  structure_base.term_structure().check_range_time(self, time2, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  if time2 == time1 {
    if time1 == 0.0 {
      let epsilon = 1.0e-5
      let variance = self.black_variance_impl(epsilon, strike)
      (variance / epsilon).sqrt()
    } else {
      let epsilon = if time1 < 1.0e-5 { time1 } else { 1.0e-5 }
      let variance1 = self.black_variance_impl(time1 - epsilon, strike)
      let variance2 = self.black_variance_impl(time1 + epsilon, strike)
      @base.ql_ensure(
        variance2 >= variance1,
        "variances must be non-decreasing",
      )
      ((variance2 - variance1) / (2.0 * epsilon)).sqrt()
    }
  } else {
    let variance1 = self.black_variance_impl(time1, strike)
    let variance2 = self.black_variance_impl(time2, strike)
    @base.ql_ensure(variance2 >= variance1, "variances must be non-decreasing")
    ((variance2 - variance1) / (time2 - time1)).sqrt()
  }
}

///|
impl BlackVolTermStructure with fn black_forward_variance(
  self,
  date1,
  date2,
  strike,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(date1 <= date2, "date1 later than date2")
  let extrapolate = extrapolate.unwrap_or(false)
  self
  .black_vol_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date2, extrapolate)
  self.black_forward_variance_time(
    self.time_from_reference(date1),
    self.time_from_reference(date2),
    strike,
    extrapolate~,
  )
}

///|
impl BlackVolTermStructure with fn black_forward_variance_time(
  self,
  time1,
  time2,
  strike,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(time1 <= time2, "time1 later than time2")
  let extrapolate = extrapolate.unwrap_or(false)
  let structure_base = self.black_vol_base().volatility_base()
  structure_base.term_structure().check_range_time(self, time2, extrapolate)
  structure_base.check_strike(self, strike, extrapolate)
  let variance1 = self.black_variance_impl(time1, strike)
  let variance2 = self.black_variance_impl(time2, strike)
  @base.ql_ensure(variance2 >= variance1, "variances must be non-decreasing")
  variance2 - variance1
}

///|
impl BlackVolTermStructure with fn smile_section(self, maturity, extrapolate?) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  self
  .black_vol_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, maturity, extrapolate)
  self.smile_section_impl(self.time_from_reference(maturity))
}

///|
impl BlackVolTermStructure with fn smile_section_time(
  self,
  maturity,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  self
  .black_vol_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, maturity, extrapolate)
  self.smile_section_impl(maturity)
}

///|
impl BlackVolTermStructure with fn smile_section_impl(self, time) raise @base.QlError {
  BlackVolSmileSectionAdapter::{
    state: @volatility.SmileSectionBase::with_exercise_time(
      time,
      day_counter=self.day_counter(),
    ),
    exercise_time: time,
    volatility: self,
  }
}

///|
impl BlackVolTermStructure with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
priv struct BlackVolSmileSectionAdapter {
  state : @volatility.SmileSectionBase
  exercise_time : Double
  volatility : &BlackVolTermStructure
}

///|
impl @observe.Observable for BlackVolSmileSectionAdapter with fn node(self) {
  self.state.node()
}

///|
impl @volatility.SmileSection for BlackVolSmileSectionAdapter with fn base(self) {
  self.state
}

///|
impl @volatility.SmileSection for BlackVolSmileSectionAdapter with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.volatility)
}

///|
impl @volatility.SmileSection for BlackVolSmileSectionAdapter with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.volatility)
}

///|
impl @volatility.SmileSection for BlackVolSmileSectionAdapter with fn atm_level(
  self,
) raise @base.QlError {
  self.volatility.atm_level(self.exercise_time)
}

///|
impl @volatility.SmileSection for BlackVolSmileSectionAdapter with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility.black_vol_time(self.exercise_time, strike, extrapolate=true)
}

///|
/// Adapter that implements Black variance from its base's Black-volatility callback.
pub(open) trait BlackVolatilityTermStructure: BlackVolTermStructure {
  fn accept(Self, @observe.Visitor[&BlackVolatilityTermStructure]) -> Unit raise = _
}

///|
impl BlackVolatilityTermStructure with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
/// Adapter that implements Black volatility from its base's Black-variance callback.
pub(open) trait BlackVarianceTermStructure: BlackVolTermStructure {
  fn accept(Self, @observe.Visitor[&BlackVarianceTermStructure]) -> Unit raise = _
}

///|
impl BlackVarianceTermStructure with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}
