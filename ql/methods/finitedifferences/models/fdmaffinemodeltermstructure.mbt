// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmaffinemodeltermstructure.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmaffinemodeltermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Yield curve whose discount factors come from an affine model bond.
pub struct FdmAffineModelTermStructure {
  priv yield_base_ : @yield.YieldTermStructureBase
  priv mut r_ : @linear_algebra.QlArray
  priv t_ : Double
  priv model_ : &@affine_models.AffineModel
}

///|
/// Builds a model-backed yield curve and observes changes to the model.
pub fn FdmAffineModelTermStructure::new(
  r : @linear_algebra.QlArray,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  reference_date : @time.Date,
  model_reference_date : @time.Date,
  model : &@affine_models.AffineModel,
) -> FdmAffineModelTermStructure raise @base.QlError {
  let yield_base = @yield.YieldTermStructureBase::with_reference_date(
    reference_date,
    calendar~,
    day_counter~,
  )
  yield_base.term_structure().node.register_with(
    @observe.Observable::node(model),
  )
  let t = day_counter.year_fraction(model_reference_date, reference_date)
  { yield_base_: yield_base, r_: r.copy(), t_: t, model_: model, }
}

///|
/// The model-backed structure has no finite last date in QuantLib.
pub fn FdmAffineModelTermStructure::max_date(
  _self : FdmAffineModelTermStructure,
) -> @time.Date {
  @time.Date::max_date()
}

///|
/// Replaces the short-rate state vector and invalidates observers.
pub fn FdmAffineModelTermStructure::set_variable(
  self : FdmAffineModelTermStructure,
  r : @linear_algebra.QlArray,
) -> Unit {
  self.r_ = r.copy()
  self.yield_base_.term_structure().node.touch()
}

///|
/// Implements the protected discount function from the C++ base class.
pub fn FdmAffineModelTermStructure::discount_impl(
  self : FdmAffineModelTermStructure,
  time : Double,
) -> Double raise @base.QlError {
  @affine_models.AffineModel::discount_bond(
    self.model_,
    self.t_,
    time + self.t_,
    self.r_.copy(),
  ) catch {
    error => @base.ql_fail(error.to_string())
  }
}

///|
pub impl @observe.Observable for FdmAffineModelTermStructure with fn node(self) {
  self.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for FdmAffineModelTermStructure with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for FdmAffineModelTermStructure with fn base(
  self,
) {
  self.yield_base_.term_structure()
}

///|
pub impl @yield.YieldTermStructure for FdmAffineModelTermStructure with fn yield_base(
  self,
) {
  self.yield_base_
}

///|
pub impl @yield.YieldTermStructure for FdmAffineModelTermStructure with fn discount_impl(
  self,
  time,
) raise {
  self.discount_impl(time)
}
