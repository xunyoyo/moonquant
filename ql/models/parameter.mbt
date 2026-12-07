// Ported from QuantLib v1.44 ql/models/parameter.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb

///|
pub(open) trait ParameterImpl {
  fn value(Self, @linear_algebra.QlArray, Double) -> Double raise
  fn set(Self, Double, Double) -> Unit raise @base.QlError = _
  fn change(Self, Double) -> Unit raise @base.QlError = _
  fn reset(Self) -> Unit = _
}

///|
impl ParameterImpl with fn set(_self, _time, _value) raise @base.QlError {
  @base.ql_fail("parameter implementation does not support set")
}

///|
impl ParameterImpl with fn change(_self, _value) raise @base.QlError {
  @base.ql_fail("parameter implementation does not support change")
}

///|
impl ParameterImpl with fn reset(_self) {
  ()
}

///|
pub struct Parameter {
  priv state : @ref.Ref[ParameterState]
}

///|
priv struct ParameterState {
  impl_ : &ParameterImpl?
  params_ : @linear_algebra.QlArray
  constraint_ : @optimization.Constraint
}

///|
/// Creates the public, empty C++ Parameter default state.
pub fn Parameter::new() -> Self {
  let empty_params : Array[Double] = []
  {
    state: @ref.Ref({
      impl_: None,
      params_: @linear_algebra.QlArray::from_iter(empty_params.iter()),
      constraint_: @optimization.NoConstraint::new(),
    }),
  }
}

///|
/// This constructor corresponds to the protected C++ Parameter constructor.
pub fn Parameter::with_implementation(
  size : Int32,
  implementation : &ParameterImpl?,
  constraint : @optimization.Constraint,
) -> Self raise {
  {
    state: @ref.Ref({
      impl_: implementation,
      params_: @linear_algebra.QlArray::new(size),
      constraint_: constraint,
    }),
  }
}

///|
pub fn Parameter::params(self : Self) -> @linear_algebra.QlArray {
  self.state.val.params_.copy()
}

///|
pub fn Parameter::set_param(self : Self, index : Int32, value : Double) -> Unit {
  self.state.val.params_.set(index, value)
}

///|
pub fn Parameter::test_params(
  self : Self,
  params : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  self.state.val.constraint_.test_parameters(params.copy())
}

///|
pub fn Parameter::size(self : Self) -> Int32 {
  self.state.val.params_.length()
}

///|
fn Parameter::required_implementation(
  self : Self,
) -> &ParameterImpl raise @base.QlError {
  match self.state.val.impl_ {
    Some(implementation) => implementation
    None => @base.ql_fail("empty parameter implementation")
  }
}

///|
pub fn Parameter::value(self : Self, time : Double) -> Double raise {
  self.required_implementation().value(self.state.val.params_.copy(), time)
}

///|
/// Named callable form corresponding to C++ Parameter::operator()(Time).
pub fn Parameter::call(self : Self, time : Double) -> Double raise {
  self.value(time)
}

///|
pub fn Parameter::implementation(self : Self) -> &ParameterImpl? {
  self.state.val.impl_
}

///|
pub fn Parameter::constraint(self : Self) -> @optimization.Constraint {
  self.state.val.constraint_
}

///|
pub(open) trait ParameterLike {
  fn parameter(Self) -> Parameter
  fn params(Self) -> @linear_algebra.QlArray = _
  fn set_param(Self, Int32, Double) -> Unit = _
  fn test_params(Self, @linear_algebra.QlArray) -> Bool raise @base.QlError = _
  fn size(Self) -> Int32 = _
  fn value(Self, Double) -> Double raise = _
  fn call(Self, Double) -> Double raise = _
  fn implementation(Self) -> &ParameterImpl? = _
  fn constraint(Self) -> @optimization.Constraint = _
}

///|
impl ParameterLike with fn params(self) {
  self.parameter().params()
}

///|
impl ParameterLike with fn set_param(self, index, value) {
  self.parameter().set_param(index, value)
}

///|
impl ParameterLike with fn test_params(self, params) raise @base.QlError {
  self.parameter().test_params(params)
}

///|
impl ParameterLike with fn size(self) {
  self.parameter().size()
}

///|
impl ParameterLike with fn value(self, time) raise {
  self.parameter().value(time)
}

///|
impl ParameterLike with fn call(self, time) raise {
  self.parameter().call(time)
}

///|
impl ParameterLike with fn implementation(self) {
  self.parameter().implementation()
}

///|
impl ParameterLike with fn constraint(self) {
  self.parameter().constraint()
}

///|
pub impl ParameterLike for Parameter with fn parameter(self) {
  self
}

///|
pub struct ConstantParameter {
  parameter_ : Parameter
}

///|
priv struct ConstantParameterImpl(Unit)

///|
impl ParameterImpl for ConstantParameterImpl with fn value(_self, params, _time) {
  params.at(0)
}

///|
pub fn ConstantParameter::new(
  constraint : @optimization.Constraint,
) -> Self raise {
  {
    parameter_: Parameter::with_implementation(
      1,
      Some(ConstantParameterImpl(())),
      constraint,
    ),
  }
}

///|
pub fn ConstantParameter::with_value(
  value : Double,
  constraint : @optimization.Constraint,
) -> Self raise {
  let parameter = ConstantParameter::new(constraint)
  parameter.parameter_.set_param(0, value)
  @base.ql_require(
    parameter.parameter_.test_params(parameter.parameter_.params()),
    "\{value}: invalid value",
  )
  parameter
}

///|
pub impl ParameterLike for ConstantParameter with fn parameter(self) {
  self.parameter_
}

///|
pub struct NullParameter {
  parameter_ : Parameter
}

///|
priv struct NullParameterImpl(Unit)

///|
impl ParameterImpl for NullParameterImpl with fn value(_self, _params, _time) {
  0.0
}

///|
pub fn NullParameter::new() -> Self raise {
  {
    parameter_: Parameter::with_implementation(
      0,
      Some(NullParameterImpl(())),
      @optimization.NoConstraint::new(),
    ),
  }
}

///|
pub impl ParameterLike for NullParameter with fn parameter(self) {
  self.parameter_
}

///|
pub struct PiecewiseConstantParameter {
  parameter_ : Parameter
}

///|
priv struct PiecewiseConstantParameterImpl {
  times : Array[Double]
}

///|
impl ParameterImpl for PiecewiseConstantParameterImpl with fn value(
  self,
  params,
  time,
) {
  let mut low = 0
  let mut high = self.times.length()
  while low < high {
    let middle = low + (high - low) / 2
    if self.times[middle] <= time {
      low = middle + 1
    } else {
      high = middle
    }
  }
  params.at(low)
}

///|
pub fn PiecewiseConstantParameter::new(
  times : ArrayView[Double],
  constraint? : @optimization.Constraint,
) -> Self raise {
  let parameter_constraint = match constraint {
    Some(value) => value
    None => @optimization.NoConstraint::new()
  }
  let implementation = PiecewiseConstantParameterImpl::{
    times: times.to_owned(),
  }
  {
    parameter_: Parameter::with_implementation(
      times.length() + 1,
      Some(implementation),
      parameter_constraint,
    ),
  }
}

///|
pub impl ParameterLike for PiecewiseConstantParameter with fn parameter(self) {
  self.parameter_
}

///|
pub struct NumericalImpl {
  priv times : Array[Double]
  priv values : Array[Double]
  priv term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub impl ParameterImpl for NumericalImpl with fn value(self, _params, time) {
  let mut index = 0
  while index < self.times.length() {
    if self.times[index] == time {
      return self.values[index]
    }
    index += 1
  }
  @base.ql_require(false, "fitting parameter not set!")
  0.0
}

///|
pub fn NumericalImpl::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> Self {
  { times: [], values: [], term_structure_: term_structure, }
}

///|
pub fn NumericalImpl::set(self : Self, time : Double, value : Double) -> Unit {
  self.times.push(time)
  self.values.push(value)
}

///|
pub fn NumericalImpl::change(
  self : Self,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.values.is_empty(),
    "fitting parameter has no value to change",
  )
  self.values[self.values.length() - 1] = value
}

///|
pub fn NumericalImpl::reset(self : Self) -> Unit {
  self.times.clear()
  self.values.clear()
}

///|
pub fn NumericalImpl::term_structure(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.term_structure_
}

///|
pub impl ParameterImpl for NumericalImpl with fn set(self, time, value) {
  NumericalImpl::set(self, time, value)
}

///|
pub impl ParameterImpl for NumericalImpl with fn change(self, value) raise {
  NumericalImpl::change(self, value)
}

///|
pub impl ParameterImpl for NumericalImpl with fn reset(self) {
  NumericalImpl::reset(self)
}

///|
pub struct TermStructureFittingParameter {
  parameter_ : Parameter
}

///|
pub fn TermStructureFittingParameter::with_implementation(
  implementation : &ParameterImpl,
) -> Self raise {
  {
    parameter_: Parameter::with_implementation(
      0,
      Some(implementation),
      @optimization.NoConstraint::new(),
    ),
  }
}

///|
pub fn TermStructureFittingParameter::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise {
  let implementation = NumericalImpl::new(term_structure)
  TermStructureFittingParameter::with_implementation(implementation)
}

///|
pub impl ParameterLike for TermStructureFittingParameter with fn parameter(self) {
  self.parameter_
}
