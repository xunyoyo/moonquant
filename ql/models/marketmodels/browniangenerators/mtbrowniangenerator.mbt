// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/mtbrowniangenerator.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/mtbrowniangenerator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Generates uniform variates for the whole path and converts each step on demand.
pub struct MTBrownianGenerator {
  priv factors : Int32
  priv steps : Int32
  priv mut last_step : Int32
  priv generator : @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ]
}

///|
pub fn MTBrownianGenerator::new(
  factors : Int32,
  steps : Int32,
  seed~ : UInt64 = 0,
) -> MTBrownianGenerator raise @base.QlError {
  @base.ql_require(
    factors >= 0 && steps >= 0,
    "negative Brownian generator size",
  )
  let dimension = brownian_dimension(factors, steps)
  let generator = @randomnumbers.RandomSequenceGenerator::new(
    dimension,
    @randomnumbers.MersenneTwisterUniformRng::new(seed~),
  )
  { factors, steps, last_step: 0, generator, }
}

///|
fn brownian_dimension(
  factors : Int32,
  steps : Int32,
) -> Int32 raise @base.QlError {
  let dimension = factors.to_int64() * steps.to_int64()
  @base.ql_require(dimension <= 2147483647L, "Brownian generator size overflow")
  dimension.to_int()
}

///|
pub impl @marketmodels.BrownianGenerator for MTBrownianGenerator with fn next_path(
  self,
) {
  let sample = self.generator.next_sequence()
  self.last_step = 0
  sample.weight
}

///|
pub impl @marketmodels.BrownianGenerator for MTBrownianGenerator with fn next_step(
  self,
  output,
) {
  @base.ql_require(output.length() >= self.factors, "size mismatch")
  @base.ql_require(self.last_step < self.steps, "uniform sequence exhausted")
  let uniforms = self.generator.sequence.value
  let start = self.last_step * self.factors
  for factor in 0..<self.factors {
    output[factor] = @distributions.InverseCumulativeNormal::standard_value(
      uniforms[start + factor],
    )
  }
  self.last_step += 1
  1.0
}

///|
pub impl @marketmodels.BrownianGenerator for MTBrownianGenerator with fn number_of_factors(
  self,
) {
  self.factors
}

///|
pub impl @marketmodels.BrownianGenerator for MTBrownianGenerator with fn number_of_steps(
  self,
) {
  self.steps
}

///|
pub extend MTBrownianGenerator with @marketmodels.BrownianGenerator::{
  next_path,
  next_step,
  number_of_factors,
  number_of_steps,
}

///|
pub struct MTBrownianGeneratorFactory {
  priv seed : UInt64
}

///|
pub fn MTBrownianGeneratorFactory::new(
  seed~ : UInt64 = 0,
) -> MTBrownianGeneratorFactory {
  { seed, }
}

///|
pub impl @marketmodels.BrownianGeneratorFactory for MTBrownianGeneratorFactory with fn create(
  self,
  factors,
  steps,
) {
  MTBrownianGenerator::new(factors, steps, seed=self.seed)
}

///|
pub extend MTBrownianGeneratorFactory with @marketmodels.BrownianGeneratorFactory::{
  create,
}
