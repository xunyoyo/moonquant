// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmlinexpcorrmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmlinexpcorrmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen

///|
/// Linear-exponential correlation model for Libor market models.
pub struct LmLinearExponentialCorrelationModel {
  base : LmCorrelationModelBase
  factors_ : Int32
  priv mut corr_matrix : @linear_algebra.Matrix
  priv mut pseudo_sqrt_matrix : @linear_algebra.Matrix
}

///|
pub fn LmLinearExponentialCorrelationModel::new(
  size : Int32,
  rho : Double,
  beta : Double,
  factors? : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(size >= 0, "negative correlation matrix size")
  let base = LmCorrelationModelBase::new(size, 2)
  let arguments = base.arguments()
  let rho_parameter = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(
      rho,
      @optimization.BoundaryConstraint::new(-1.0, 1.0),
    )
  })
  let beta_parameter = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(
      beta,
      @optimization.PositiveConstraint::new(),
    )
  })
  arguments[0] = @models.ParameterLike::parameter(rho_parameter)
  arguments[1] = @models.ParameterLike::parameter(beta_parameter)
  base.set_params(arguments)
  let self = {
    base,
    factors_: match factors {
      Some(value) if !@base.is_null(value) => value
      _ => size
    },
    corr_matrix: @linear_algebra.Matrix::new(size, size),
    pseudo_sqrt_matrix: @linear_algebra.Matrix::new(size, size),
  }
  self.rebuild()
  self
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn base(
  self,
) {
  self.base
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn generate_arguments(
  self,
) {
  // The inherited protected hook has a non-raising slot (K0059).
  // Constructors and setParams use the checked rebuild.
  try! self.rebuild()
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn setParams(
  self,
  arguments,
) raise @base.QlError {
  self.base.set_params(arguments)
  self.rebuild()
}

///|
fn LmLinearExponentialCorrelationModel::rebuild(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.base.arguments().length() >= 1,
    "too few correlation parameters",
  )
  let rho = @base.ql_wrap(fn() raise { self.base.arguments()[0].call(0.0) })
  @base.ql_require(
    self.base.arguments().length() >= 2,
    "too few correlation parameters",
  )
  let beta = @base.ql_wrap(fn() raise { self.base.arguments()[1].call(0.0) })
  let n = self.base.size()
  for i in 0..<n {
    for j in i..<n {
      let value = rho +
        (1.0 - rho) * @core_math.exp(-beta * (i - j).to_double().abs())
      self.corr_matrix[(i, j)] = value
      self.corr_matrix[(j, i)] = value
    }
  }
  // Publish the raw matrix before the factorization, which can raise.
  self.pseudo_sqrt_matrix = @optimization.rankReducedSqrt(
    self.corr_matrix,
    self.factors_,
    1.0,
    salvaging_algorithm=@optimization.SalvagingAlgorithmType::NoSalvaging,
  )
  let root = self.pseudo_sqrt_matrix
  self.corr_matrix = root.mul_checked(@linear_algebra.transpose(root))
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn correlation(
  self,
  _time,
  _state,
) raise @base.QlError {
  self.corr_matrix.copy()
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn correlation_at(
  self,
  i,
  j,
  _time,
  _state,
) raise @base.QlError {
  self.corr_matrix.get_checked(i, j)
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn pseudo_sqrt(
  self,
  _time,
  _state,
) raise @base.QlError {
  self.pseudo_sqrt_matrix.copy()
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn factors(
  self,
) {
  self.factors_
}

///|
pub impl LmCorrelationModel for LmLinearExponentialCorrelationModel with fn isTimeIndependent(
  _,
) {
  true
}
