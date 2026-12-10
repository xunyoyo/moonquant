// Ported from QuantLib v1.44 ql/experimental/credit/onefactorcopula.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/onefactorcopula.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
pub struct OneFactorCopulaBase {
  lazy_base : @observe.LazyObjectBase
  correlation_ : @observe.Handle[&@quotes.Quote]
  priv mut maximum : Double
  priv mut integration_steps : Int32
  priv mut minimum : Double
  mut y_ : Array[Double]
  mut cumulative_y_ : Array[Double]
}

///|
pub(open) trait OneFactorCopula: @observe.LazyObjectBehavior {
  fn copula_base(Self) -> OneFactorCopulaBase
  fn density(Self, Double) -> Double raise @base.QlError
  fn cumulative_z(Self, Double) -> Double raise @base.QlError
  fn cumulative_y(Self, Double) -> Double raise @base.QlError = _
  fn inverse_cumulative_y(Self, Double) -> Double raise @base.QlError = _
  fn correlation(Self) -> Double raise @base.QlError = _
  fn conditional_probability(Self, Double, Double) -> Double raise @base.QlError = _
}

///|
pub fn OneFactorCopulaBase::new(
  correlation : @observe.Handle[&@quotes.Quote],
  maximum? : Double,
  integration_steps? : Int32,
  minimum? : Double,
) -> OneFactorCopulaBase raise @base.QlError {
  let value = @quotes.Quote::value(correlation.get())
  @base.ql_require(
    value >= -1.0 && value <= 1.0,
    "correlation out of range [-1, +1]",
  )
  let base = {
    lazy_base: @observe.LazyObjectBase::new(),
    correlation_: correlation,
    maximum: maximum.unwrap_or(5.0),
    integration_steps: integration_steps.unwrap_or(50),
    minimum: minimum.unwrap_or(-5.0),
    y_: [],
    cumulative_y_: [],
  }
  base.lazy_base.node().register_with(@observe.Observable::node(correlation))
  base
}

///|
/// Integration limits and step count are mutable protected state in C++.
pub fn OneFactorCopulaBase::set_integration_grid(
  self : OneFactorCopulaBase,
  minimum : Double,
  maximum : Double,
  integration_steps : Int32,
) -> Unit {
  self.minimum = minimum
  self.maximum = maximum
  self.integration_steps = integration_steps
}

///|
pub fn OneFactorCopulaBase::set_cumulative_y_table(
  self : OneFactorCopulaBase,
  y : Array[Double],
  cumulative_y : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    y.length() == cumulative_y.length(),
    "cumulative Y table sizes do not match",
  )
  self.y_ = y.copy()
  self.cumulative_y_ = cumulative_y.copy()
}

///|
pub fn OneFactorCopulaBase::base(
  self : OneFactorCopulaBase,
) -> @observe.LazyObjectBase {
  self.lazy_base
}

///|
pub fn OneFactorCopulaBase::correlation_handle(
  self : OneFactorCopulaBase,
) -> @observe.Handle[&@quotes.Quote] {
  self.correlation_
}

///|
pub fn OneFactorCopulaBase::steps(self : OneFactorCopulaBase) -> Int32 {
  self.integration_steps
}

///|
pub fn OneFactorCopulaBase::dm(
  self : OneFactorCopulaBase,
  _index : Int32,
) -> Double {
  (self.maximum - self.minimum) / self.integration_steps.to_double()
}

///|
pub fn OneFactorCopulaBase::m(
  self : OneFactorCopulaBase,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.integration_steps,
    "index out of range",
  )
  let step = self.dm(index)
  self.minimum + step * index.to_double() + step / 2.0
}

///|
pub fn OneFactorCopulaBase::density_dm(
  self : OneFactorCopulaBase,
  copula : &OneFactorCopula,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.integration_steps,
    "index out of range",
  )
  copula.density(self.m(index)) * self.dm(index)
}

///|
pub impl @observe.Observable for OneFactorCopulaBase with fn node(self) {
  self.lazy_base.node()
}

///|
fn calculate_copula(copula : &OneFactorCopula) -> Unit raise @base.QlError {
  // Narrow LazyObject errors at the public query boundary (K0057).
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(copula) })
}

///|
impl OneFactorCopula with fn correlation(self) raise @base.QlError {
  calculate_copula(self)
  @quotes.Quote::value(self.copula_base().correlation_handle().get())
}

///|
impl OneFactorCopula with fn cumulative_y(self, value) raise @base.QlError {
  calculate_copula(self)
  let base = self.copula_base()
  @base.ql_require(base.y_.length() > 0, "cumulative Y not tabulated yet")
  if value < base.y_[0] {
    return base.cumulative_y_[0]
  }
  for index in 0..<base.y_.length() {
    if base.y_[index] > value {
      return (
          (base.y_[index] - value) * base.cumulative_y_[index - 1] +
          (value - base.y_[index - 1]) * base.cumulative_y_[index]
        ) /
        (base.y_[index] - base.y_[index - 1])
    }
  }
  base.cumulative_y_[base.y_.length() - 1]
}

///|
impl OneFactorCopula with fn inverse_cumulative_y(self, probability) raise @base.QlError {
  calculate_copula(self)
  let base = self.copula_base()
  @base.ql_require(base.y_.length() > 0, "cumulative Y not tabulated yet")
  if probability < base.cumulative_y_[0] {
    return base.y_[0]
  }
  for index in 0..<base.cumulative_y_.length() {
    if base.cumulative_y_[index] > probability {
      return (
          (base.cumulative_y_[index] - probability) * base.y_[index - 1] +
          (probability - base.cumulative_y_[index - 1]) * base.y_[index]
        ) /
        (base.cumulative_y_[index] - base.cumulative_y_[index - 1])
    }
  }
  base.y_[base.y_.length() - 1]
}

///|
impl OneFactorCopula with fn conditional_probability(self, probability, factor) raise @base.QlError {
  calculate_copula(self)
  if probability < 1.0e-10 {
    return 0.0
  }
  let correlation = @quotes.Quote::value(
    self.copula_base().correlation_handle().get(),
  )
  let result = self.cumulative_z(
    (self.inverse_cumulative_y(probability) - correlation.sqrt() * factor) /
    (1.0 - correlation).sqrt(),
  )
  @base.ql_require(
    result >= 0.0 && result <= 1.0,
    "conditional probability \{result}out of range",
  )
  result
}

///|
pub fn &OneFactorCopula::conditional_probability_vector(
  self : &OneFactorCopula,
  probabilities : ArrayView[Double],
  factor : Double,
) -> Array[Double] raise @base.QlError {
  calculate_copula(self)
  let result = []
  for probability in probabilities {
    result.push(self.conditional_probability(probability, factor))
  }
  result
}

///|
pub fn &OneFactorCopula::integral(
  self : &OneFactorCopula,
  probability : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    probability >= 0.0 && probability <= 1.0,
    "probability p=\{probability} out of range [0,1]",
  )
  calculate_copula(self)
  let base = self.copula_base()
  let mut average = 0.0
  for index in 0..<base.steps() {
    let conditional = self.conditional_probability(probability, base.m(index))
    average += conditional * base.density_dm(self, index)
  }
  average
}

///|
pub fn &OneFactorCopula::integral_with(
  self : &OneFactorCopula,
  function : (Array[Double]) -> Double raise,
  probabilities : ArrayView[Double],
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let base = self.copula_base()
  let mut average = 0.0
  for index in 0..<base.steps() {
    let conditional = self.conditional_probability_vector(
      probabilities,
      base.m(index),
    )
    let value = function(conditional)
    average += value * base.density_dm(self, index)
  }
  average
}

///|
/// Integrates bucket densities of conditional loss distributions.
pub fn &OneFactorCopula::integral_distribution(
  self : &OneFactorCopula,
  function : (ArrayView[Double], Array[Double]) -> Distribution raise,
  nominals : ArrayView[Double],
  probabilities : ArrayView[Double],
  buckets~ : Int32,
  maximum~ : Double,
) -> Distribution raise {
  @observe.LazyObjectBehavior::calculate(self)
  let result = Distribution::new(size=buckets, xmin=0.0, xmax=maximum)
  let base = self.copula_base()
  for index in 0..<base.steps() {
    let conditional = self.conditional_probability_vector(
      probabilities,
      base.m(index),
    )
    let distribution = function(nominals, conditional)
    for bucket in 0..<buckets {
      result.add_density(
        bucket,
        distribution.density(bucket) * base.density_dm(self, index),
      )
    }
  }
  result
}

///|
pub fn &OneFactorCopula::check_moments(
  self : &OneFactorCopula,
  tolerance : Double,
) -> Int32 raise @base.QlError {
  calculate_copula(self)
  let base = self.copula_base()
  let mut norm = 0.0
  let mut mean = 0.0
  let mut variance = 0.0
  for index in 0..<base.steps() {
    let mass = base.density_dm(self, index)
    let value = base.m(index)
    norm += mass
    mean += value * mass
    variance += value * value * mass
  }
  copula_check_moment(norm, mean, variance, tolerance)
  norm = 0.0
  mean = 0.0
  variance = 0.0
  for index in 1..<200 {
    let z1 = -10.0 + 20.0 / 200.0 * (index - 1).to_double()
    let z2 = -10.0 + 20.0 / 200.0 * index.to_double()
    let z = (z1 + z2) / 2.0
    let mass = self.cumulative_z(z2) - self.cumulative_z(z1)
    norm += mass
    mean += z * mass
    variance += z * z * mass
  }
  copula_check_moment(norm, mean, variance, tolerance)
  norm = 0.0
  mean = 0.0
  variance = 0.0
  for index in 1..<200 {
    let y1 = -10.0 + 20.0 / 200.0 * (index - 1).to_double()
    let y2 = -10.0 + 20.0 / 200.0 * index.to_double()
    let y = (y1 + y2) / 2.0
    let mass = self.cumulative_y(y2) - self.cumulative_y(y1)
    norm += mass
    mean += y * mass
    variance += y * y * mass
  }
  copula_check_moment(norm, mean, variance, tolerance)
  0
}

///|
fn copula_check_moment(
  norm : Double,
  mean : Double,
  variance : Double,
  tolerance : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    (norm - 1.0).abs() < tolerance,
    "norm out of tolerance range",
  )
  @base.ql_require(mean.abs() < tolerance, "mean out of tolerance range")
  @base.ql_require(
    (variance - 1.0).abs() < tolerance,
    "variance out of tolerance range",
  )
}
