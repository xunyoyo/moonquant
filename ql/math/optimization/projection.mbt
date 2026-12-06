// Ported from QuantLib v1.44 ql/math/optimization/projection.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/projection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2013 Peter Caspers

///|
/// Stores the protected state shared by projection implementations (K0016).
pub struct ProjectionBase {
  priv fixed_parameters : @linear_algebra.QlArray
  priv actual_parameters : @linear_algebra.QlArray
  priv fix_parameters : Array[Bool]
  priv number_of_free_parameters : Int32
}

///|
pub fn ProjectionBase::new(
  parameter_values : @linear_algebra.QlArray,
  fix_parameters~ : ArrayView[Bool] = [],
) -> ProjectionBase raise @base.QlError {
  let fix_parameters = if fix_parameters.is_empty() {
    Array::make(parameter_values.length(), false)
  } else {
    fix_parameters.to_owned()
  }
  @base.ql_require(
    parameter_values.length() == fix_parameters.length(),
    "fixedParameters_.size()!=parametersFreedoms_.size()",
  )
  let mut number_of_free_parameters = 0
  for fixed in fix_parameters {
    if !fixed {
      number_of_free_parameters += 1
    }
  }
  @base.ql_require(number_of_free_parameters > 0, "numberOfFreeParameters==0")
  {
    fixed_parameters: parameter_values.copy(),
    actual_parameters: parameter_values.copy(),
    fix_parameters,
    number_of_free_parameters,
  }
}

///|
/// Reads the protected numberOfFreeParameters_ member.
pub fn ProjectionBase::number_of_free_parameters(
  self : ProjectionBase,
) -> Int32 {
  self.number_of_free_parameters
}

///|
/// Returns a copy of the protected fixedParameters_ member (K0033).
pub fn ProjectionBase::fixed_parameters(
  self : ProjectionBase,
) -> @linear_algebra.QlArray {
  self.fixed_parameters.copy()
}

///|
/// Returns a snapshot of the protected actualParameters_ workspace.
pub fn ProjectionBase::actual_parameters(
  self : ProjectionBase,
) -> @linear_algebra.QlArray {
  self.actual_parameters.copy()
}

///|
/// Returns a snapshot of the protected fixParameters_ mask.
pub fn ProjectionBase::fix_parameters(self : ProjectionBase) -> Array[Bool] {
  self.fix_parameters.copy()
}

///|
/// Updates the protected workspace from the free parameters, as in mapFreeParameters.
pub fn ProjectionBase::map_free_parameters(
  self : ProjectionBase,
  parameter_values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    parameter_values.length() == self.number_of_free_parameters,
    "parameterValues.size()!=numberOfFreeParameters",
  )
  let mut i = 0
  for j in 0..<self.actual_parameters.length() {
    if !self.fix_parameters[j] {
      self.actual_parameters[j] = parameter_values[i]
      i += 1
    }
  }
}

///|
pub(open) trait Projection {
  fn base(Self) -> ProjectionBase
  fn project(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
  fn include(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
}

///|
pub impl Projection for ProjectionBase with fn base(self) {
  self
}

///|
impl Projection with fn project(self, parameters) {
  let base = self.base()
  @base.ql_require(
    parameters.length() == base.fix_parameters.length(),
    "parameters.size()!=parametersFreedoms_.size()",
  )
  let result = @linear_algebra.QlArray::new(base.number_of_free_parameters)
  let mut i = 0
  for j, fixed in base.fix_parameters {
    if !fixed {
      result[i] = parameters[j]
      i += 1
    }
  }
  result
}

///|
impl Projection with fn include(self, projected_parameters) {
  let base = self.base()
  @base.ql_require(
    projected_parameters.length() == base.number_of_free_parameters,
    "projectedParameters.size()!=numberOfFreeParameters",
  )
  let result = base.fixed_parameters.copy()
  let mut i = 0
  for j in 0..<result.length() {
    if !base.fix_parameters[j] {
      result[j] = projected_parameters[i]
      i += 1
    }
  }
  result
}
