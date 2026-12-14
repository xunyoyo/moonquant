// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/gaussian1dswaptionvolatility.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/gaussian1dswaptionvolatility.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
/// Swaption volatility implied by a one-factor Gaussian model.
pub struct Gaussian1dSwaptionVolatility {
  priv base_ : @swaption.SwaptionVolatilityStructureBase
  priv index_base : &@coupons.SwapIndex
  priv model : &@gaussian.Gaussian1dModel
  priv swaption_engine : @swaption_gaussian1d.Gaussian1dSwaptionEngine?
}

///|
/// Creates a swaption volatility structure with the model curve's reference date.
pub fn Gaussian1dSwaptionVolatility::new(
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  index_base : &@coupons.SwapIndex,
  model : &@gaussian.Gaussian1dModel,
  day_counter : @time.DayCounter,
  swaption_engine? : @swaption_gaussian1d.Gaussian1dSwaptionEngine,
) -> Self raise @base.QlError {
  let curve = @models.TermStructureConsistentModel::term_structure(model).get()
  let base_ = @swaption.SwaptionVolatilityStructureBase::with_reference_date(
    @curvebase.TermStructure::reference_date(curve),
    calendar,
    business_day_convention,
    day_counter~,
  )
  { base_, index_base, model, swaption_engine, }
}

///|
pub fn Gaussian1dSwaptionVolatility::max_date(_self : Self) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn Gaussian1dSwaptionVolatility::min_strike(_self : Self) -> Double {
  0.0
}

///|
pub fn Gaussian1dSwaptionVolatility::max_strike(_self : Self) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn Gaussian1dSwaptionVolatility::max_swap_tenor(
  self : Self,
) -> @time.Period {
  @swaption.SwaptionVolatilityStructure::max_swap_tenor(self)
}

///|
pub impl @observe.Observable for Gaussian1dSwaptionVolatility with fn node(self) {
  @curvebase.TermStructure::base(self).node
}

///|
pub impl @curvebase.TermStructure for Gaussian1dSwaptionVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for Gaussian1dSwaptionVolatility with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for Gaussian1dSwaptionVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for Gaussian1dSwaptionVolatility with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for Gaussian1dSwaptionVolatility with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn swaption_base(
  self,
) {
  self.base_
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn max_swap_tenor_parts(
  _self,
) {
  (100, @time.Years)
}

///|
priv struct GaussianSwaptionDateHelper {
  structure : &@curvebase.TermStructure
  option_time : Double
}

///|
fn GaussianSwaptionDateHelper::value(
  self : Self,
  date : Double,
) -> Double raise @base.QlError {
  let serial = date.to_int()
  let first = @time.Date::from_serial(serial)
  let second = @time.Date::from_serial(serial + 1)
  let first_time = self.structure.time_from_reference(first) - self.option_time
  let second_time = self.structure.time_from_reference(second) -
    self.option_time
  let fraction = date - serial.to_double()
  fraction * second_time + (1.0 - fraction) * first_time
}

///|
impl @solvers1d.SolverFunction for GaussianSwaptionDateHelper with fn value(
  self,
  date,
) {
  self.value(date)
}

///|
impl @solvers1d.SolverFunction for GaussianSwaptionDateHelper with fn derivative(
  self,
  date,
) {
  // A forward difference avoids probing dates before the reference date.
  Some((self.value(date + 1.0e-6) - self.value(date)) * 1.0e6)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn smile_section_impl_date_tenor(
  self,
  date,
  tenor,
) {
  let index = @coupons.SwapIndex::clone_with_tenor(self.index_base, tenor)
  Gaussian1dSmileSection::new_with_swap_index(
    date,
    index,
    self.model,
    @curvebase.TermStructure::day_counter(self),
    swaption_engine?=self.swaption_engine,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) {
  let helper : GaussianSwaptionDateHelper = { structure: self, option_time, }
  let reference_date = @curvebase.TermStructure::reference_date(self)
  let guess = 365.25 * option_time + reference_date.serial_number().to_double()
  let solver = @solvers1d.NewtonSafe::new()
  // K0057. The solver's generic errors cross the QlError trait boundary.
  let serial = @base.ql_wrap(() => {
    solver.solve_with_step(helper, 0.1, guess, 1.0)
  })
  let date = @time.Date::from_serial(serial.to_int())
  let tenor = @time.Period::new(
    @math.closest_rounding(0).round(swap_length * 12.0).to_int(),
    @time.Months,
  )
  let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(
    self.index_base,
  )
  @swaption.SwaptionVolatilityStructure::smile_section_impl_date_tenor(
    self,
    fixing_calendar.adjust(date),
    tenor,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn volatility_impl_date_tenor(
  self,
  date,
  tenor,
  strike,
) {
  @swaption.SwaptionVolatilityStructure::smile_section_impl_date_tenor(
    self, date, tenor,
  ).volatility(strike)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for Gaussian1dSwaptionVolatility with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) {
  @swaption.SwaptionVolatilityStructure::smile_section_impl(
    self, option_time, swap_length,
  ).volatility(strike)
}
