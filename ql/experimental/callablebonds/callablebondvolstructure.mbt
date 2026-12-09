// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebondvolstructure.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebondvolstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo

///|
/// Shared state for concrete callable-bond volatility structures.
pub struct CallableBondVolatilityStructureBase {
  priv term_structure_ : @curvebase.TermStructureBase
  priv business_day_convention_ : @time.BusinessDayConvention
}

///|
/// Constructs a structure whose subclass supplies the reference date.
pub fn CallableBondVolatilityStructureBase::new(
  day_counter? : @time.DayCounter,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
) -> CallableBondVolatilityStructureBase {
  {
    term_structure_: @curvebase.TermStructureBase::new(day_counter?),
    business_day_convention_: business_day_convention,
  }
}

///|
pub fn CallableBondVolatilityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
) -> CallableBondVolatilityStructureBase {
  {
    term_structure_: @curvebase.TermStructureBase::with_reference_date(
      reference_date,
      calendar?,
      day_counter?,
    ),
    business_day_convention_: business_day_convention,
  }
}

///|
pub fn CallableBondVolatilityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
) -> CallableBondVolatilityStructureBase raise @base.QlError {
  {
    term_structure_: @curvebase.TermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
    ),
    business_day_convention_: business_day_convention,
  }
}

///|
pub fn CallableBondVolatilityStructureBase::term_structure(
  self : CallableBondVolatilityStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure_
}

///|
/// Abstract callable-bond volatility structure.
/// Concrete implementations provide the underlying TermStructure and Observable
/// implementations using the shared base state.
pub(open) trait CallableBondVolatilityStructure: @curvebase.TermStructure {
  fn callable_bond_base(Self) -> CallableBondVolatilityStructureBase
  // The const-reference tenor accessor returns a fresh Period (K0033).
  fn max_bond_tenor_parts(Self) -> (Int32, @time.TimeUnit)
  fn max_bond_tenor(Self) -> @time.Period = _
  fn max_bond_length(Self) -> Double raise @base.QlError = _
  fn min_strike(Self) -> Double
  fn max_strike(Self) -> Double
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn option_date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
  fn convert_dates(Self, @time.Date, @time.Period) -> (Double, Double) raise @base.QlError = _
  // Implementation hooks, protected in C++.
  fn smile_section_impl(Self, Double, Double) -> &@volatility.SmileSection raise @base.QlError
  fn volatility_impl(Self, Double, Double, Double) -> Double raise @base.QlError
  fn volatility_impl_date_tenor(Self, @time.Date, @time.Period, Double) -> Double raise @base.QlError = _
  fn volatility_time_length(Self, Double, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn volatility_date_tenor(
    Self,
    @time.Date,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_period_tenor(
    Self,
    @time.Period,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_time_length(
    Self,
    Double,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_date_tenor(
    Self,
    @time.Date,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_period_tenor(
    Self,
    @time.Period,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn smile_section_date_tenor(Self, @time.Date, @time.Period) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_period_tenor(Self, @time.Period, @time.Period) -> &@volatility.SmileSection raise @base.QlError = _
}

///|
impl CallableBondVolatilityStructure with fn max_bond_tenor(self) {
  let (length, units) = self.max_bond_tenor_parts()
  @time.Period::new(length, units)
}

///|
impl CallableBondVolatilityStructure with fn max_bond_length(self) raise @base.QlError {
  let end = @curvebase.TermStructure::reference_date(self).add_period(
    self.max_bond_tenor(),
  )
  @curvebase.TermStructure::time_from_reference(self, end)
}

///|
impl CallableBondVolatilityStructure with fn business_day_convention(self) {
  self.callable_bond_base().business_day_convention_
}

///|
impl CallableBondVolatilityStructure with fn option_date_from_tenor(
  self,
  option_tenor,
) raise @base.QlError {
  @curvebase.TermStructure::calendar(self).advance_period(
    @curvebase.TermStructure::reference_date(self),
    option_tenor,
    convention=self.business_day_convention(),
  )
}

///|
impl CallableBondVolatilityStructure with fn convert_dates(
  self,
  option_date,
  bond_tenor,
) raise @base.QlError {
  let end = option_date.add_period(bond_tenor)
  if end <= option_date {
    @base.ql_require(
      false,
      "negative bond tenor (\{bond_tenor.format_short()}) given",
    )
  }
  let option_time = @curvebase.TermStructure::time_from_reference(
    self, option_date,
  )
  let bond_length = @curvebase.TermStructure::day_counter(self).year_fraction(
    option_date, end,
  )
  (option_time, bond_length)
}

///|
fn check_strike(
  structure : &CallableBondVolatilityStructure,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  if !(extrapolate ||
    @curvebase.TermStructure::allows_extrapolation(structure) ||
    (strike >= structure.min_strike() && strike <= structure.max_strike())) {
    @base.ql_require(
      false,
      "strike (\{strike}) is outside the curve domain [\{structure.min_strike()},\{structure.max_strike()}]",
    )
  }
}

///|
/// Time and bond-length range check, protected in C++.
pub fn CallableBondVolatilityStructureBase::check_range_time(
  self : CallableBondVolatilityStructureBase,
  structure : &CallableBondVolatilityStructure,
  option_time : Double,
  bond_length : Double,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  self.term_structure_.check_range_time(structure, option_time, extrapolate)
  @base.ql_require(
    bond_length >= 0.0,
    "negative bondLength (\{bond_length}) given",
  )
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(structure) {
    return
  }
  let max_length = structure.max_bond_length()
  @base.ql_require(
    bond_length <= max_length,
    "bondLength (\{bond_length}) is past max curve bondLength (\{max_length})",
  )
  check_strike(structure, strike, extrapolate)
}

///|
/// Date and bond-tenor range check, protected in C++.
pub fn CallableBondVolatilityStructureBase::check_range_date(
  self : CallableBondVolatilityStructureBase,
  structure : &CallableBondVolatilityStructure,
  option_date : @time.Date,
  bond_tenor : @time.Period,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  let option_time = @curvebase.TermStructure::time_from_reference(
    structure, option_date,
  )
  self.term_structure_.check_range_time(structure, option_time, extrapolate)
  if bond_tenor.length() <= 0 {
    @base.ql_require(
      false,
      "negative bond tenor (\{bond_tenor.format_short()}) given",
    )
  }
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(structure) {
    return
  }
  let max_tenor = structure.max_bond_tenor()
  if !bond_tenor.less_equal(max_tenor) {
    @base.ql_require(
      false,
      "bond tenor (\{bond_tenor.format_short()}) is past max tenor (\{max_tenor.format_short()})",
    )
  }
  check_strike(structure, strike, extrapolate)
}

///|
impl CallableBondVolatilityStructure with fn volatility_impl_date_tenor(
  self,
  option_date,
  bond_tenor,
  strike,
) raise @base.QlError {
  let (option_time, bond_length) = self.convert_dates(option_date, bond_tenor)
  self.volatility_impl(option_time, bond_length, strike)
}

///|
impl CallableBondVolatilityStructure with fn volatility_time_length(
  self,
  option_time,
  bond_length,
  strike,
  extrapolate?,
) raise @base.QlError {
  self
  .callable_bond_base()
  .check_range_time(
    self,
    option_time,
    bond_length,
    strike,
    extrapolate.unwrap_or(false),
  )
  self.volatility_impl(option_time, bond_length, strike)
}

///|
impl CallableBondVolatilityStructure with fn volatility_date_tenor(
  self,
  option_date,
  bond_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  self
  .callable_bond_base()
  .check_range_date(
    self,
    option_date,
    bond_tenor,
    strike,
    extrapolate.unwrap_or(false),
  )
  self.volatility_impl_date_tenor(option_date, bond_tenor, strike)
}

///|
impl CallableBondVolatilityStructure with fn volatility_period_tenor(
  self,
  option_tenor,
  bond_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = self.option_date_from_tenor(option_tenor)
  self.volatility_date_tenor(option_date, bond_tenor, strike, extrapolate?)
}

///|
impl CallableBondVolatilityStructure with fn black_variance_time_length(
  self,
  option_time,
  bond_length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let vol = self.volatility_time_length(
    option_time,
    bond_length,
    strike,
    extrapolate?,
  )
  vol * vol * option_time
}

///|
impl CallableBondVolatilityStructure with fn black_variance_date_tenor(
  self,
  option_date,
  bond_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let vol = self.volatility_date_tenor(
    option_date,
    bond_tenor,
    strike,
    extrapolate?,
  )
  let (option_time, _) = self.convert_dates(option_date, bond_tenor)
  vol * vol * option_time
}

///|
impl CallableBondVolatilityStructure with fn black_variance_period_tenor(
  self,
  option_tenor,
  bond_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = self.option_date_from_tenor(option_tenor)
  self.black_variance_date_tenor(option_date, bond_tenor, strike, extrapolate?)
}

///|
impl CallableBondVolatilityStructure with fn smile_section_date_tenor(
  self,
  option_date,
  bond_tenor,
) raise @base.QlError {
  let (option_time, bond_length) = self.convert_dates(option_date, bond_tenor)
  self.smile_section_impl(option_time, bond_length)
}

///|
impl CallableBondVolatilityStructure with fn smile_section_period_tenor(
  self,
  option_tenor,
  bond_tenor,
) raise @base.QlError {
  let option_date = self.option_date_from_tenor(option_tenor)
  self.smile_section_date_tenor(option_date, bond_tenor)
}
