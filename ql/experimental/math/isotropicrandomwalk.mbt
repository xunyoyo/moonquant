// Ported from QuantLib v1.44 ql/experimental/math/isotropicrandomwalk.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
pub struct IsotropicRandomWalk[Engine] {
  priv engine : Engine
  priv distribution : (Engine) -> Double raise
  priv direction_rng : @randomnumbers.MersenneTwisterUniformRng
  priv mut weights : @linear_algebra.QlArray
}

///|
/// Takes ownership of the radius engine (K0025).
pub fn[Engine] IsotropicRandomWalk::new(
  engine : Engine,
  distribution : (Engine) -> Double raise,
  dimension : Int32,
  weights? : @linear_algebra.QlArray,
  seed~ : UInt64 = 0,
) -> IsotropicRandomWalk[Engine] raise @base.QlError {
  let weights = match weights {
    Some(values) if !values.is_empty() => {
      @base.ql_require(dimension == values.length(), "Invalid weights")
      values.copy()
    }
    _ => @linear_algebra.QlArray::new(dimension, fill=1.0)
  }
  {
    engine,
    distribution,
    direction_rng: @randomnumbers.MersenneTwisterUniformRng::new(seed~),
    weights,
  }
}

///|
/// Writes the next step into output, starting at offset.
pub fn[Engine] IsotropicRandomWalk::next_real(
  self : IsotropicRandomWalk[Engine],
  output : @linear_algebra.QlArray,
  offset~ : Int32 = 0,
) -> Unit raise {
  let dimension = self.weights.length()
  @base.ql_require(
    offset >= 0 &&
    dimension <= output.length() &&
    offset <= output.length() - dimension,
    "Invalid walk output size",
  )
  self.next_real_into((i, value) => output[offset + i] = value)
}

///|
/// Writes each coordinate in order to a caller-supplied destination.
/// The writer receives the zero-based coordinate within this step.
pub fn[Engine] IsotropicRandomWalk::next_real_into(
  self : IsotropicRandomWalk[Engine],
  write : (Int32, Double) -> Unit raise,
) -> Unit raise {
  let weights = self.weights
  let dimension = weights.length()
  @base.ql_require(dimension > 0, "Invalid walk output size")
  let mut radius = (self.distribution)(self.engine)
  if dimension > 1 {
    let mut phi = @base.M_PI * self.direction_rng.nextReal()
    for i in 0..<(dimension - 2) {
      write(i, radius * @core_math.cos(phi) * weights[i])
      radius *= @core_math.sin(phi)
      phi = @base.M_PI * self.direction_rng.nextReal()
    }
    write(
      dimension - 2,
      radius * @core_math.cos(2.0 * phi) * weights[dimension - 2],
    )
    write(
      dimension - 1,
      radius * @core_math.sin(2.0 * phi) * weights[dimension - 1],
    )
  } else {
    if self.direction_rng.nextReal() < 0.5 {
      radius = -radius
    }
    write(0, radius * weights[0])
  }
}

///|
pub fn[Engine] IsotropicRandomWalk::set_dimension(
  self : IsotropicRandomWalk[Engine],
  dimension : Int32,
) -> Unit raise @base.QlError {
  self.weights = @linear_algebra.QlArray::new(dimension, fill=1.0)
}

///|
pub fn[Engine] IsotropicRandomWalk::set_dimension_with_weights(
  self : IsotropicRandomWalk[Engine],
  dimension : Int32,
  weights : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(dimension == weights.length(), "Invalid weights")
  self.weights = weights.copy()
}

///|
pub fn[Engine] IsotropicRandomWalk::set_dimension_with_bounds(
  self : IsotropicRandomWalk[Engine],
  dimension : Int32,
  lower_bound : @linear_algebra.QlArray,
  upper_bound : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    dimension == lower_bound.length(),
    "Incompatible dimension and lower bound",
  )
  @base.ql_require(
    dimension == upper_bound.length(),
    "Incompatible dimension and upper bound",
  )
  @base.ql_require(dimension > 0, "Invalid weights")
  let widths = upper_bound.sub_checked(lower_bound)
  let mut maximum = widths[0]
  for i in 1..<dimension {
    if widths[i] > maximum {
      maximum = widths[i]
    }
  }
  widths.mul_scalar_assign(1.0 / maximum)
  self.weights = widths
}
