// Ported from QuantLib v1.44 ql/experimental/math/convolvedstudentt.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/convolvedstudentt.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Distribution of a linear combination of independent odd-order Student variables.
pub struct CumulativeBehrensFisher {
  priv degrees : Array[Int32]
  priv factors : Array[Double]
  priv polynomial : Array[Double]
  priv decay : Double
  priv decay_squared : Double
}

///|
pub fn CumulativeBehrensFisher::new(
  degrees_freedom~ : ArrayView[Int32] = [],
  factors~ : ArrayView[Double] = [],
) -> CumulativeBehrensFisher raise @base.QlError {
  @base.ql_require(
    degrees_freedom.length() == factors.length(),
    "Incompatible sizes in convolution.",
  )
  for degree in degrees_freedom {
    @base.ql_require(degree % 2 != 0, "Even degree of freedom not allowed")
    @base.ql_require(degree >= 0, "Negative degree of freedom not allowed")
  }
  let mut polynomial = [1.0]
  for i, degree in degrees_freedom {
    let characteristic = student_characteristic_polynomial(degree)
    let scale = factors[i].abs()
    let mut multiplier = 1.0
    for k in 1..<characteristic.length() {
      multiplier *= scale
      characteristic[k] *= multiplier
    }
    polynomial = convolve_student_polynomials(polynomial, characteristic)
  }
  while polynomial[polynomial.length() - 1] == 0.0 {
    ignore(polynomial.pop())
  }
  let mut decay = 0.0
  for i, degree in degrees_freedom {
    decay += degree.to_double().sqrt() * factors[i].abs()
  }
  {
    degrees: degrees_freedom.to_owned(),
    factors: factors.to_owned(),
    polynomial,
    decay,
    decay_squared: decay * decay,
  }
}

///|
/// Returns a copy of the degrees of freedom (K0033).
pub fn CumulativeBehrensFisher::degree_freedom(
  self : CumulativeBehrensFisher,
) -> Array[Int32] {
  self.degrees.copy()
}

///|
/// Returns a copy of the linear combination's coefficients (K0033).
pub fn CumulativeBehrensFisher::factors(
  self : CumulativeBehrensFisher,
) -> Array[Double] {
  self.factors.copy()
}

///|
fn student_characteristic_polynomial(degree : Int32) -> Array[Double] {
  let n = (degree - 1) / 2
  let nu = degree.to_double()
  let mut low = [1.0]
  if n == 0 {
    return low
  }
  let mut high = [1.0, nu.sqrt()]
  for k in 1..<n {
    let twice_k = 2.0 * k.to_double()
    let factor = [0.0, 0.0, nu / ((twice_k + 1.0) * (twice_k - 1.0))]
    let next = convolve_student_polynomials(factor, low)
    for i, coefficient in high {
      next[i] += coefficient
    }
    low = high
    high = next
  }
  high
}

///|
fn convolve_student_polynomials(
  a : Array[Double],
  b : Array[Double],
) -> Array[Double] {
  let (shorter, longer) = if a.length() < b.length() { (a, b) } else { (b, a) }
  Array::makei(a.length() + b.length() - 1, degree => {
    let mut coefficient = 0.0
    for
      i in (degree - longer.length() + 1).max(0)..<=degree.min(
        shorter.length() - 1,
      ) {
      coefficient += shorter[i] * longer[degree - i]
    }
    coefficient
  })
}

///|
pub fn CumulativeBehrensFisher::call(
  self : CumulativeBehrensFisher,
  x : Double,
) -> Double raise @base.QlError {
  let mut integral = self.polynomial[0] * @core_math.atan(x / self.decay)
  let squared = self.decay_squared + x * x
  let root = squared.sqrt()
  let angle = @core_math.atan2(-x, self.decay)
  if self.polynomial.length() > 1 {
    integral += self.polynomial[1] * x / squared
  }
  for exponent in 2..<self.polynomial.length() {
    let power = exponent.to_double()
    integral -= self.polynomial[exponent] *
      @distributions.Factorial::get((exponent - 1).reinterpret_as_uint()) *
      @core_math.sin(power * angle) /
      @core_math.pow(root, power)
  }
  0.5 + integral / @base.M_PI
}

///|
pub fn CumulativeBehrensFisher::density(
  self : CumulativeBehrensFisher,
  x : Double,
) -> Double raise @base.QlError {
  let squared = self.decay_squared + x * x
  let mut integral = self.polynomial[0] * self.decay / squared
  let root = squared.sqrt()
  let angle = @core_math.atan2(-x, self.decay)
  for exponent in 1..<self.polynomial.length() {
    let power = (exponent + 1).to_double()
    integral += self.polynomial[exponent] *
      @distributions.Factorial::get(exponent.reinterpret_as_uint()) *
      @core_math.cos(power * angle) /
      @core_math.pow(root, power)
  }
  integral / @base.M_PI
}

///|
pub struct InverseCumulativeBehrensFisher {
  priv norm_squared : Double
  priv accuracy : Double
  priv distribution : CumulativeBehrensFisher
}

///|
pub fn InverseCumulativeBehrensFisher::new(
  degrees_freedom~ : ArrayView[Int32] = [],
  factors~ : ArrayView[Double] = [],
  accuracy~ : Double = 1.0e-6,
) -> InverseCumulativeBehrensFisher raise @base.QlError {
  let mut norm_squared = 0.0
  for factor in factors {
    norm_squared += factor * factor
  }
  {
    norm_squared,
    accuracy,
    distribution: CumulativeBehrensFisher::new(degrees_freedom~, factors~),
  }
}

///|
priv struct BehrensFisherResidual {
  distribution : CumulativeBehrensFisher
  probability : Double
}

///|
impl @solvers1d.SolverFunction for BehrensFisherResidual with fn value(self, x) {
  self.distribution.call(x) - self.probability
}

///|
impl @solvers1d.SolverFunction for BehrensFisherResidual with fn derivative(
  _,
  _,
) {
  None
}

///|
pub fn InverseCumulativeBehrensFisher::call(
  self : InverseCumulativeBehrensFisher,
  q : Double,
) -> Double raise {
  if q == 0.5 {
    return 0.0
  }
  let (sign, probability) = if q < 0.5 { (-1.0, 1.0 - q) } else { (1.0, q) }
  let lower = @distributions.InverseCumulativeNormal::standard_value(
      probability,
    ) *
    self.norm_squared
  let upper = 1.0e6
  let residual : BehrensFisherResidual = {
    distribution: self.distribution,
    probability,
  }
  sign *
  @solvers1d.Brent::new().solve_with_bracket(
    residual,
    self.accuracy,
    (lower + upper) / 2.0,
    lower,
    upper,
  )
}
