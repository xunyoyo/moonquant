// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmexpcorrmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmexpcorrmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Exponential correlation model for Libor market models.
pub struct LmExponentialCorrelationModel {
  base : LmCorrelationModelBase
  priv corr_matrix : @linear_algebra.Matrix
  priv mut pseudo_sqrt_matrix : @linear_algebra.Matrix
}

///|
pub fn LmExponentialCorrelationModel::new(
  size : Int32,
  rho : Double,
) -> Self raise @base.QlError {
  @base.ql_require(size >= 0, "negative correlation matrix size")
  let base = LmCorrelationModelBase::new(size, 1)
  let constraint = @optimization.PositiveConstraint::new()
  let parameter = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(rho, constraint)
  })
  let arguments = base.arguments()
  arguments[0] = @models.ParameterLike::parameter(parameter)
  base.set_params(arguments)
  let self = {
    base,
    corr_matrix: @linear_algebra.Matrix::new(size, size),
    pseudo_sqrt_matrix: @linear_algebra.Matrix::new(size, size),
  }
  self.rebuild()
  self
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn base(self) {
  self.base
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn generate_arguments(
  self,
) {
  // The inherited protected hook has a non-raising slot (K0059).
  // Constructors and setParams use the checked rebuild.
  try! self.rebuild()
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn setParams(
  self,
  arguments,
) raise @base.QlError {
  self.base.set_params(arguments)
  self.rebuild()
}

///|
fn LmExponentialCorrelationModel::rebuild(
  self : Self,
) -> Unit raise @base.QlError {
  let arguments = self.base.arguments()
  @base.ql_require(arguments.length() >= 1, "too few correlation parameters")
  let rho = @base.ql_wrap(fn() raise { arguments[0].call(0.0) })
  let n = self.base.size()
  for i in 0..<n {
    for j in i..<n {
      let value = @core_math.exp(-rho * (i - j).to_double().abs())
      self.corr_matrix[(i, j)] = value
      self.corr_matrix[(j, i)] = value
    }
  }
  self.pseudo_sqrt_matrix = @optimization.pseudoSqrt(
    self.corr_matrix,
    salvaging_algorithm=@optimization.SalvagingAlgorithmType::Spectral,
  )
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn correlation(
  self,
  _time,
  _state,
) raise @base.QlError {
  self.corr_matrix.copy()
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn correlation_at(
  self,
  i,
  j,
  _time,
  _state,
) raise @base.QlError {
  self.corr_matrix.get_checked(i, j)
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn pseudo_sqrt(
  self,
  _time,
  _state,
) raise @base.QlError {
  self.pseudo_sqrt_matrix.copy()
}

///|
pub impl LmCorrelationModel for LmExponentialCorrelationModel with fn isTimeIndependent(
  _,
) {
  true
}
