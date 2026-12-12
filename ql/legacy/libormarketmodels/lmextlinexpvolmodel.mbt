// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmextlinexpvolmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmextlinexpvolmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen

///|
/// Extended linear-exponential caplet volatility model.
pub struct LmExtLinearExponentialVolModel {
  priv underlying : LmLinearExponentialVolatilityModel
}

///|
pub fn LmExtLinearExponentialVolModel::new(
  fixing_times : Array[Double],
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Self raise @base.QlError {
  let underlying = LmLinearExponentialVolatilityModel::new(
    fixing_times.copy(),
    a,
    b,
    c,
    d,
  )
  let base = underlying.base
  let arguments = base.arguments().copy()
  let positive = @optimization.PositiveConstraint::new()
  for _ in 0..<base.size() {
    arguments.push(
      @base.ql_wrap(fn() raise {
        @models.ParameterLike::parameter(
          @models.ConstantParameter::with_value(1.0, positive),
        )
      }),
    )
  }
  base.set_params(arguments)
  { underlying, }
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn base(self) {
  self.underlying.base
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn generate_arguments(
  _,
) {
  ()
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn volatility(
  self,
  time,
  state,
) raise @base.QlError {
  let result = LmVolatilityModel::volatility(self.underlying, time, state)
  for i in 0..<self.underlying.base.size() {
    result.set(i, result[i] * self.scale(i))
  }
  result
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn volatility_at(
  self,
  i,
  time,
  state,
) raise @base.QlError {
  self.scale(i) *
  LmVolatilityModel::volatility_at(self.underlying, i, time, state)
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn integratedVariance(
  self,
  i,
  j,
  time,
  state,
) raise @base.QlError {
  self.scale(i) *
  self.scale(j) *
  LmVolatilityModel::integratedVariance(self.underlying, i, j, time, state)
}

///|
fn LmExtLinearExponentialVolModel::scale(
  self : Self,
  i : Int32,
) -> Double raise @base.QlError {
  let base = self.underlying.base
  let arguments = base.arguments()
  // Invalid indices and missing scale arguments would be out of bounds in v1.44 (D0317).
  @base.ql_require(
    i >= 0 && i < base.size() && i + 4 < arguments.length(),
    "invalid extended volatility index or missing scale parameter",
  )
  @base.ql_wrap(fn() raise { arguments[4 + i].call(0.0) })
}

///|
pub impl LmVolatilityModel for LmExtLinearExponentialVolModel with fn setParams(
  self,
  arguments,
) raise @base.QlError {
  let base = self.underlying.base
  @base.ql_require(
    arguments.length() >= 4 + base.size(),
    "too few extended volatility parameters",
  )
  base.set_params(arguments)
}
