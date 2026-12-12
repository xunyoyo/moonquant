// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmlinexpvolmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmlinexpvolmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Linear-exponential Libor volatility model.
pub struct LmLinearExponentialVolatilityModel {
  base : LmVolatilityModelBase
  fixing_times : Array[Double]
}

///|
pub fn LmLinearExponentialVolatilityModel::new(
  fixing_times : Array[Double],
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Self raise @base.QlError {
  let base = LmVolatilityModelBase::new(fixing_times.length(), 4)
  let arguments = base.arguments()
  let positive = @optimization.PositiveConstraint::new()
  let parameter_a = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(a, positive)
  })
  let parameter_b = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(b, positive)
  })
  let parameter_c = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(c, positive)
  })
  let parameter_d = @base.ql_wrap(fn() raise {
    @models.ConstantParameter::with_value(d, positive)
  })
  arguments[0] = @models.ParameterLike::parameter(parameter_a)
  arguments[1] = @models.ParameterLike::parameter(parameter_b)
  arguments[2] = @models.ParameterLike::parameter(parameter_c)
  arguments[3] = @models.ParameterLike::parameter(parameter_d)
  base.set_params(arguments)
  { base, fixing_times, }
}

///|
pub impl LmVolatilityModel for LmLinearExponentialVolatilityModel with fn base(
  self,
) {
  self.base
}

///|
pub impl LmVolatilityModel for LmLinearExponentialVolatilityModel with fn generate_arguments(
  _,
) {
  ()
}

///|
pub impl LmVolatilityModel for LmLinearExponentialVolatilityModel with fn volatility(
  self,
  time,
  _state,
) raise @base.QlError {
  let arguments = self.base.arguments()
  let a = @base.ql_wrap(fn() raise { arguments[0].call(0.0) })
  let b = @base.ql_wrap(fn() raise { arguments[1].call(0.0) })
  let c = @base.ql_wrap(fn() raise { arguments[2].call(0.0) })
  let d = @base.ql_wrap(fn() raise { arguments[3].call(0.0) })
  let result = @linear_algebra.QlArray::new(self.base.size())
  for i in 0..<self.base.size() {
    let fixing_time = self.fixing_times[i]
    if fixing_time > time {
      result.set(
        i,
        (a * (fixing_time - time) + d) *
        @core_math.exp(-b * (fixing_time - time)) +
        c,
      )
    }
  }
  result
}

///|
pub impl LmVolatilityModel for LmLinearExponentialVolatilityModel with fn volatility_at(
  self,
  i,
  time,
  _state,
) raise @base.QlError {
  let arguments = self.base.arguments()
  let a = @base.ql_wrap(fn() raise { arguments[0].call(0.0) })
  let b = @base.ql_wrap(fn() raise { arguments[1].call(0.0) })
  let c = @base.ql_wrap(fn() raise { arguments[2].call(0.0) })
  let d = @base.ql_wrap(fn() raise { arguments[3].call(0.0) })
  let fixing_time = self.fixing_times[i]
  if fixing_time > time {
    (a * (fixing_time - time) + d) * @core_math.exp(-b * (fixing_time - time)) +
    c
  } else {
    0.0
  }
}

///|
pub impl LmVolatilityModel for LmLinearExponentialVolatilityModel with fn integratedVariance(
  self,
  i,
  j,
  u,
  _state,
) raise @base.QlError {
  let arguments = self.base.arguments()
  let a = @base.ql_wrap(fn() raise { arguments[0].call(0.0) })
  let b = @base.ql_wrap(fn() raise { arguments[1].call(0.0) })
  let c = @base.ql_wrap(fn() raise { arguments[2].call(0.0) })
  let d = @base.ql_wrap(fn() raise { arguments[3].call(0.0) })
  let t = self.fixing_times[i]
  let s = self.fixing_times[j]
  let k1 = @core_math.exp(b * u)
  let k2 = @core_math.exp(b * s)
  let k3 = @core_math.exp(b * t)
  (
    a *
    a *
    (
      -1.0 -
      2.0 * b * b * s * t -
      b * (s + t) +
      k1 * k1 * (1.0 + b * (s + t - 2.0 * u) + 2.0 * b * b * (s - u) * (t - u))
    ) +
    2.0 *
    b *
    b *
    (
      2.0 * c * d * (k2 + k3) * (k1 - 1.0) +
      d * d * (k1 * k1 - 1.0) +
      2.0 * b * c * c * k2 * k3 * u
    ) +
    2.0 *
    a *
    b *
    (
      d * (-1.0 - b * (s + t) + k1 * k1 * (1.0 + b * (s + t - 2.0 * u))) -
      2.0 *
      c *
      (
        k3 * (1.0 + b * s) +
        k2 * (1.0 + b * t) -
        k1 * k3 * (1.0 + b * (s - u)) -
        k1 * k2 * (1.0 + b * (t - u))
      )
    )
  ) /
  (4.0 * b * b * b * k2 * k3)
}
