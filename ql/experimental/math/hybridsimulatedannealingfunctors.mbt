// Ported from QuantLib v1.44 ql/experimental/math/hybridsimulatedannealingfunctors.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
// C++ uses std::mt19937 here, including deterministic seed zero.
fn annealing_rng(seed : UInt64?) -> @randomnumbers.MersenneTwisterUniformRng {
  let seed = match seed {
    Some(value) => value.to_uint()
    None => @randomnumbers.SeedGenerator::instance().get().to_uint()
  }
  if seed != 0U {
    return @randomnumbers.MersenneTwisterUniformRng::new(seed=seed.to_uint64())
  }
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1)
  let state = rng.state
  state[0] = 0U
  for i in 1..<state.length() {
    let previous = state[i - 1]
    state[i] = 1812433253U * (previous ^ (previous >> 30)) +
      i.reinterpret_as_uint()
  }
  rng
}

///|
// The standard-library uniform distribution uses two MT19937 words for a Double.
fn annealing_uniform(rng : @randomnumbers.MersenneTwisterUniformRng) -> Double {
  let low = rng.nextInt32().to_double()
  let high = rng.nextInt32().to_double()
  ((low + high * 4294967296.0) / 18446744073709551616.0).min(0.9999999999999999)
}

///|
priv struct AnnealingNormal {
  rng : @randomnumbers.MersenneTwisterUniformRng
  mut cached : Double?
}

///|
fn AnnealingNormal::next(self : AnnealingNormal) -> Double {
  if self.cached is Some(value) {
    self.cached = None
    return value
  }
  // Polar normal transform. Preserve the second variate for the next draw.
  for ;; {
    let x = 2.0 * annealing_uniform(self.rng) - 1.0
    let y = 2.0 * annealing_uniform(self.rng) - 1.0
    let squared_radius = x * x + y * y
    if squared_radius <= 1.0 && squared_radius != 0.0 {
      let scale = (-2.0 * @core_math.ln(squared_radius) / squared_radius).sqrt()
      self.cached = Some(y * scale)
      return x * scale
    }
  }
}

///|
fn annealing_check_size(
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  input : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(output.length() == current.length(), "Incompatible input")
  @base.ql_require(output.length() == input.length(), "Incompatible input")
}

///|
fn annealing_check_bounds(
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
  dimension : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    lower.length() >= dimension && upper.length() >= dimension,
    "Incompatible input",
  )
  for i in 0..<dimension {
    @base.ql_require(lower[i] <= upper[i], "Inverted annealing bounds")
  }
}

///|
/// Proposes a multiplicative lognormal move.
pub struct SamplerLogNormal {
  priv normal : AnnealingNormal
}

///|
pub fn SamplerLogNormal::new(seed? : UInt64) -> SamplerLogNormal {
  { normal: { rng: annealing_rng(seed), cached: None, }, }
}

///|
pub fn SamplerLogNormal::call(
  self : SamplerLogNormal,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_size(output, current, temperature)
  for i in 0..<current.length() {
    output[i] = current[i] *
      @core_math.exp(temperature[i].sqrt() * self.normal.next())
  }
}

///|
/// Proposes an additive normal move.
pub struct SamplerGaussian {
  priv normal : AnnealingNormal
}

///|
pub fn SamplerGaussian::new(seed? : UInt64) -> SamplerGaussian {
  { normal: { rng: annealing_rng(seed), cached: None, }, }
}

///|
pub fn SamplerGaussian::call(
  self : SamplerGaussian,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_size(output, current, temperature)
  for i in 0..<current.length() {
    output[i] = current[i] + temperature[i].sqrt() * self.normal.next()
  }
}

///|
/// Wraps a Gaussian proposal around the bounds.
pub struct SamplerRingGaussian {
  priv normal : AnnealingNormal
  priv lower : @linear_algebra.QlArray
  priv upper : @linear_algebra.QlArray
}

///|
pub fn SamplerRingGaussian::new(
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
  seed? : UInt64,
) -> SamplerRingGaussian {
  {
    normal: { rng: annealing_rng(seed), cached: None, },
    lower: lower.copy(),
    upper: upper.copy(),
  }
}

///|
pub fn SamplerRingGaussian::call(
  self : SamplerRingGaussian,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_size(output, current, temperature)
  annealing_check_bounds(self.lower, self.upper, current.length())
  for i in 0..<current.length() {
    let lower = self.lower[i]
    let upper = self.upper[i]
    let mut point = current[i] + temperature[i].sqrt() * self.normal.next()
    while point < lower || point > upper {
      @base.ql_require(
        lower < upper,
        "Cannot wrap annealing proposal into an empty interval",
      )
      let next = if point < lower {
        upper + point - lower
      } else {
        lower + point - upper
      }
      @base.ql_require(
        next.is_finite() && next != point,
        "Cannot fold annealing proposal into bounds",
      )
      point = next
    }
    output[i] = point
  }
}

///|
/// Reflects a Gaussian proposal at the bounds.
pub struct SamplerMirrorGaussian {
  priv normal : AnnealingNormal
  priv lower : @linear_algebra.QlArray
  priv upper : @linear_algebra.QlArray
}

///|
pub fn SamplerMirrorGaussian::new(
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
  seed? : UInt64,
) -> SamplerMirrorGaussian {
  {
    normal: { rng: annealing_rng(seed), cached: None, },
    lower: lower.copy(),
    upper: upper.copy(),
  }
}

///|
pub fn SamplerMirrorGaussian::call(
  self : SamplerMirrorGaussian,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_size(output, current, temperature)
  annealing_check_bounds(self.lower, self.upper, current.length())
  for i in 0..<current.length() {
    let lower = self.lower[i]
    let upper = self.upper[i]
    let mut point = current[i] + temperature[i].sqrt() * self.normal.next()
    while point < lower || point > upper {
      @base.ql_require(
        lower < upper,
        "Cannot reflect annealing proposal into an empty interval",
      )
      let next = if point < lower {
        lower + lower - point
      } else {
        upper + upper - point
      }
      @base.ql_require(
        next.is_finite() && next != point,
        "Cannot fold annealing proposal into bounds",
      )
      point = next
    }
    output[i] = point
  }
}

///|
/// Proposes an additive Cauchy move.
pub struct SamplerCauchy {
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn SamplerCauchy::new(seed? : UInt64) -> SamplerCauchy {
  { rng: annealing_rng(seed), }
}

///|
pub fn SamplerCauchy::call(
  self : SamplerCauchy,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_size(output, current, temperature)
  for i in 0..<current.length() {
    let draw = annealing_uniform(self.rng)
    output[i] = current[i] + temperature[i] * @core_math.tan(@base.M_PI * draw)
  }
}

///|
pub struct SamplerVeryFastAnnealing {
  priv lower : @linear_algebra.QlArray
  priv upper : @linear_algebra.QlArray
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn SamplerVeryFastAnnealing::new(
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
  seed? : UInt64,
) -> SamplerVeryFastAnnealing raise @base.QlError {
  @base.ql_require(lower.length() == upper.length(), "Incompatible input")
  { lower: lower.copy(), upper: upper.copy(), rng: annealing_rng(seed), }
}

///|
pub fn SamplerVeryFastAnnealing::call(
  self : SamplerVeryFastAnnealing,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  temperature : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(output.length() == current.length(), "Incompatible input")
  @base.ql_require(output.length() == self.lower.length(), "Incompatible input")
  @base.ql_require(
    output.length() == temperature.length(),
    "Incompatible input",
  )
  annealing_check_bounds(self.lower, self.upper, current.length())
  for i in 0..<current.length() {
    let lower = self.lower[i]
    let upper = self.upper[i]
    @base.ql_require(
      lower < upper || current[i] == lower,
      "Cannot sample a fixed bound from a different point",
    )
    output[i] = lower - 1.0
    while output[i] < lower || output[i] > upper {
      let draw = annealing_uniform(self.rng)
      let sign = if draw > 0.5 { 1.0 } else if draw < 0.5 { -1.0 } else { 0.0 }
      let y = sign *
        temperature[i] *
        (
          @core_math.pow(1.0 + 1.0 / temperature[i], (2.0 * draw - 1.0).abs()) -
          1.0
        )
      output[i] = current[i] + y * (upper - lower)
    }
  }
}

///|
pub struct ProbabilityAlwaysDownhill(Unit)

///|
pub fn ProbabilityAlwaysDownhill::new() -> ProbabilityAlwaysDownhill {
  ProbabilityAlwaysDownhill(())
}

///|
pub fn ProbabilityAlwaysDownhill::call(
  _self : ProbabilityAlwaysDownhill,
  current : Double,
  proposed : Double,
  _temperature : @linear_algebra.QlArray,
) -> Bool {
  current > proposed
}

///|
fn boltzmann_probability(
  rng : @randomnumbers.MersenneTwisterUniformRng,
  current : Double,
  proposed : Double,
  temperature : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  @base.ql_require(!temperature.is_empty(), "Incompatible input")
  let mut maximum = temperature[0]
  for i in 1..<temperature.length() {
    if temperature[i] > maximum {
      maximum = temperature[i]
    }
  }
  1.0 / (1.0 + @core_math.exp((proposed - current) / maximum)) >
  annealing_uniform(rng)
}

///|
pub struct ProbabilityBoltzmann {
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn ProbabilityBoltzmann::new(seed? : UInt64) -> ProbabilityBoltzmann {
  { rng: annealing_rng(seed), }
}

///|
pub fn ProbabilityBoltzmann::call(
  self : ProbabilityBoltzmann,
  current : Double,
  proposed : Double,
  temperature : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  boltzmann_probability(self.rng, current, proposed, temperature)
}

///|
pub struct ProbabilityBoltzmannDownhill {
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn ProbabilityBoltzmannDownhill::new(
  seed? : UInt64,
) -> ProbabilityBoltzmannDownhill {
  { rng: annealing_rng(seed), }
}

///|
pub fn ProbabilityBoltzmannDownhill::call(
  self : ProbabilityBoltzmannDownhill,
  current : Double,
  proposed : Double,
  temperature : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  if proposed < current {
    return true
  }
  boltzmann_probability(self.rng, current, proposed, temperature)
}

///|
fn annealing_check_temperature(
  dimension : Int32,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(current.length() == dimension, "Incompatible input")
  @base.ql_require(current.length() == output.length(), "Incompatible input")
  @base.ql_require(steps.length() >= dimension, "Incompatible input")
}

///|
pub struct TemperatureBoltzmann {
  priv initial : Double
  priv dimension : Int32
}

///|
pub fn TemperatureBoltzmann::new(
  initial : Double,
  dimension : Int32,
) -> TemperatureBoltzmann {
  { initial, dimension, }
}

///|
pub fn TemperatureBoltzmann::call(
  self : TemperatureBoltzmann,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_temperature(self.dimension, output, current, steps)
  for i in 0..<self.dimension {
    output[i] = self.initial / @core_math.ln(steps[i])
  }
}

///|
pub struct TemperatureCauchy {
  priv initial : Double
  priv dimension : Int32
}

///|
pub fn TemperatureCauchy::new(
  initial : Double,
  dimension : Int32,
) -> TemperatureCauchy {
  { initial, dimension, }
}

///|
pub fn TemperatureCauchy::call(
  self : TemperatureCauchy,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_temperature(self.dimension, output, current, steps)
  for i in 0..<self.dimension {
    output[i] = self.initial / steps[i]
  }
}

///|
pub struct TemperatureCauchy1D {
  priv initial : Double
  priv dimension : Int32
  priv inverse_dimension : Double
}

///|
pub fn TemperatureCauchy1D::new(
  initial : Double,
  dimension : Int32,
) -> TemperatureCauchy1D {
  let inverse_dimension = 1.0 / dimension.to_double()
  { initial, dimension, inverse_dimension, }
}

///|
pub fn TemperatureCauchy1D::call(
  self : TemperatureCauchy1D,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_temperature(self.dimension, output, current, steps)
  for i in 0..<self.dimension {
    output[i] = self.initial / @core_math.pow(steps[i], self.inverse_dimension)
  }
}

///|
pub struct TemperatureExponential {
  priv initial : Double
  priv dimension : Int32
  priv power : Double
}

///|
pub fn TemperatureExponential::new(
  initial : Double,
  dimension : Int32,
  power~ : Double = 0.95,
) -> TemperatureExponential {
  { initial, dimension, power, }
}

///|
pub fn TemperatureExponential::call(
  self : TemperatureExponential,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_temperature(self.dimension, output, current, steps)
  for i in 0..<self.dimension {
    output[i] = self.initial * @core_math.pow(self.power, steps[i])
  }
}

///|
pub struct TemperatureVeryFastAnnealing {
  priv initial : Double
  priv dimension : Int32
  priv inverse_dimension : Double
  priv exponent : Double
}

///|
pub fn TemperatureVeryFastAnnealing::new(
  initial : Double,
  final_temperature : Double,
  max_steps : Double,
  dimension : Int32,
) -> TemperatureVeryFastAnnealing {
  let inverse_dimension = 1.0 / dimension.to_double()
  let exponent = -@core_math.ln(final_temperature / initial) *
    @core_math.pow(max_steps, -inverse_dimension)
  { initial, dimension, inverse_dimension, exponent, }
}

///|
pub fn TemperatureVeryFastAnnealing::call(
  self : TemperatureVeryFastAnnealing,
  output : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  steps : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  annealing_check_temperature(self.dimension, output, current, steps)
  for i in 0..<self.dimension {
    output[i] = self.initial *
      @core_math.exp(
        -self.exponent * @core_math.pow(steps[i], self.inverse_dimension),
      )
  }
}

///|
pub struct ReannealingTrivial(Unit)

///|
pub fn ReannealingTrivial::new() -> ReannealingTrivial {
  ReannealingTrivial(())
}

///|
pub fn ReannealingTrivial::set_problem(
  _self : ReannealingTrivial,
  _problem : @optimization.Problem,
) -> Unit {
  ()
}

///|
pub fn ReannealingTrivial::call(
  _self : ReannealingTrivial,
  _steps : @linear_algebra.QlArray,
  _current : @linear_algebra.QlArray,
  _value : Double,
  _temperature : @linear_algebra.QlArray,
) -> Unit {
  ()
}

///|
pub struct ReannealingFiniteDifferences {
  priv mut problem : @optimization.Problem?
  priv initial : Double
  priv scales : @linear_algebra.QlArray
  priv step_size : Double
  priv min_size : Double
  priv function_tolerance : Double
}

///|
pub fn ReannealingFiniteDifferences::new(
  initial : Double,
  dimension : Int32,
  lower? : @linear_algebra.QlArray,
  upper? : @linear_algebra.QlArray,
  step_size~ : Double = 1.0e-7,
  min_size~ : Double = 1.0e-10,
  function_tolerance~ : Double = 1.0e-10,
) -> ReannealingFiniteDifferences raise @base.QlError {
  let scales = match (lower, upper) {
    (Some(lower), Some(upper)) if !lower.is_empty() && !upper.is_empty() => {
      @base.ql_require(lower.length() == dimension, "Incompatible input")
      @base.ql_require(upper.length() == dimension, "Incompatible input")
      upper.sub_checked(lower)
    }
    _ => @linear_algebra.QlArray::new(dimension, fill=1.0)
  }
  { problem: None, initial, scales, step_size, min_size, function_tolerance, }
}

///|
pub fn ReannealingFiniteDifferences::set_problem(
  self : ReannealingFiniteDifferences,
  problem : @optimization.Problem,
) -> Unit {
  self.problem = Some(problem)
}

///|
pub fn ReannealingFiniteDifferences::call(
  self : ReannealingFiniteDifferences,
  steps : @linear_algebra.QlArray,
  current : @linear_algebra.QlArray,
  value : Double,
  temperature : @linear_algebra.QlArray,
) -> Unit raise {
  let dimension = self.scales.length()
  @base.ql_require(temperature.length() == dimension, "Incompatible input")
  @base.ql_require(steps.length() == dimension, "Incompatible input")
  @base.ql_require(current.length() >= dimension, "Incompatible input")
  let offset = current.copy()
  let differences = @linear_algebra.QlArray::new(dimension)
  let mut maximum = 0.0
  for i in 0..<dimension {
    guard self.problem is Some(problem) else {
      return @base.ql_fail("Reannealing problem has not been set")
    }
    offset[i] += self.step_size
    let mut difference = self.scales[i] *
      ((problem.value(offset) - value) / self.step_size).abs()
    offset[i] -= self.step_size
    if difference < self.min_size {
      difference = self.min_size
    }
    if difference > maximum {
      maximum = difference
    }
    differences[i] = difference
  }
  for i in 0..<dimension {
    let temperature_ratio = self.initial / temperature[i]
    let sensitivity_ratio = maximum / differences[i]
    let ratio = sensitivity_ratio * temperature_ratio
    let argument = if ratio < self.function_tolerance {
      self.function_tolerance
    } else {
      ratio
    }
    steps[i] = @core_math.pow(
      @core_math.ln(argument).abs(),
      dimension.to_double(),
    )
  }
}
