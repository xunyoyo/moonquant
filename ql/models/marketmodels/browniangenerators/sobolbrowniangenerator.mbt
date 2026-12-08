// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/sobolbrowniangenerator.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/sobolbrowniangenerator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Assigns the first Sobol dimensions to factors, steps, or diagonals.
pub(all) enum Ordering {
  Factors
  Steps
  Diagonal
}

///|
/// Shared Brownian bridge and path state for Sobol-based generators.
pub struct SobolBrownianGeneratorBase {
  priv factors : Int32
  priv steps : Int32
  priv dimension : Int32
  priv bridge : @montecarlo.BrownianBridge
  priv ordered_indices : Array[Array[Int32]]
  priv bridged_variates : Array[Array[Double]]
  priv mut last_step : Int32
}

///|
/// An extensible Sobol generator. Implement the parent trait's path operation
/// by delegating to `next_bridged_path`, and the other operations to `base()`.
pub(open) trait SobolBrownianSequence: @marketmodels.BrownianGenerator {
  fn base(Self) -> SobolBrownianGeneratorBase
  /// Supplies inverse-normal variates. This virtual hook is protected in C++.
  fn next_sequence(Self) -> @randomnumbers.Sample[Array[Double]] raise
  fn next_bridged_path(Self) -> Double raise = _
  fn ordered_indices(Self) -> Array[Array[Int32]] = _
  fn transform(Self, ArrayView[Array[Double]]) -> Array[Array[Double]] raise @base.QlError = _
}

///|
impl SobolBrownianSequence with fn next_bridged_path(self) {
  SobolBrownianSequence::base(self).next_path(
    SobolBrownianSequence::next_sequence(self),
  )
}

///|
impl SobolBrownianSequence with fn ordered_indices(self) {
  SobolBrownianSequence::base(self).ordered_indices()
}

///|
impl SobolBrownianSequence with fn transform(self, variates) {
  SobolBrownianSequence::base(self).transform(variates)
}

///|
pub fn SobolBrownianGeneratorBase::new(
  factors : Int32,
  steps : Int32,
  ordering : Ordering,
) -> SobolBrownianGeneratorBase raise @base.QlError {
  @base.ql_require(factors >= 0 && steps > 0, "invalid Brownian bridge size")
  let dimension = brownian_dimension(factors, steps)
  let bridge = @montecarlo.BrownianBridge::new(steps)
  let indices = Array::makei(factors, _ => Array::make(steps, 0))
  match ordering {
    Factors =>
      for factor in 0..<factors {
        for step in 0..<steps {
          indices[factor][step] = factor * steps + step
        }
      }
    Steps =>
      for step in 0..<steps {
        for factor in 0..<factors {
          indices[factor][step] = step * factors + factor
        }
      }
    Diagonal => {
      // The second variate starts at the second factor's full path.
      let mut index = 0
      for diagonal in 0..<(factors + (steps - 1)) {
        let start_factor = diagonal.min(factors - 1)
        let end_factor = (diagonal - (steps - 1)).max(0)
        for factor = start_factor; factor >= end_factor; factor = factor - 1 {
          indices[factor][diagonal - factor] = index
          index += 1
        }
      }
    }
  }
  {
    factors,
    steps,
    dimension,
    bridge,
    ordered_indices: indices,
    bridged_variates: Array::makei(factors, _ => Array::make(steps, 0.0)),
    last_step: 0,
  }
}

///|
/// Bridge the supplied Gaussian sample and reset the step cursor.
pub fn SobolBrownianGeneratorBase::next_path(
  self : SobolBrownianGeneratorBase,
  sample : @randomnumbers.Sample[Array[Double]],
) -> Double raise @base.QlError {
  let values = sample.value
  @base.ql_require(
    values.length() == self.dimension,
    "inconsistent variate vector",
  )
  let input = Array::make(self.steps, 0.0)
  for factor, indices in self.ordered_indices {
    for step, index in indices {
      input[step] = values[index]
    }
    self.bridge.transform(input[:], self.bridged_variates[factor])
  }
  self.last_step = 0
  sample.weight
}

///|
pub fn SobolBrownianGeneratorBase::next_step(
  self : SobolBrownianGeneratorBase,
  output : Array[Double],
) -> Double raise @base.QlError {
  @base.ql_require(output.length() >= self.factors, "size mismatch")
  @base.ql_require(
    self.factors == 0 || self.last_step < self.steps,
    "sequence exhausted",
  )
  for factor, variates in self.bridged_variates {
    output[factor] = variates[self.last_step]
  }
  self.last_step += 1
  1.0
}

///|
pub fn SobolBrownianGeneratorBase::number_of_factors(
  self : SobolBrownianGeneratorBase,
) -> Int32 {
  self.factors
}

///|
pub fn SobolBrownianGeneratorBase::number_of_steps(
  self : SobolBrownianGeneratorBase,
) -> Int32 {
  self.steps
}

///|
/// Returns a snapshot of the Sobol dimension assigned to each factor and step.
pub fn SobolBrownianGeneratorBase::ordered_indices(
  self : SobolBrownianGeneratorBase,
) -> Array[Array[Int32]] {
  self.ordered_indices.map(indices => indices.copy())
}

///|
/// Bridges a batch organized by Sobol dimension, then by path. The result is
/// organized by factor, with each factor's paths stored consecutively.
pub fn SobolBrownianGeneratorBase::transform(
  self : SobolBrownianGeneratorBase,
  variates : ArrayView[Array[Double]],
) -> Array[Array[Double]] raise @base.QlError {
  @base.ql_require(
    variates.length() == self.dimension && !variates.is_empty(),
    "inconsistent variate vector",
  )
  let paths = variates[0].length()
  for row in variates {
    @base.ql_require(row.length() >= paths, "inconsistent variate vector")
  }
  let size = brownian_dimension(paths, self.steps)
  let result = Array::makei(self.factors, _ => Array::make(size, 0.0))
  let input = Array::make(self.steps, 0.0)
  let output = Array::make(self.steps, 0.0)
  for path in 0..<paths {
    let start = path * self.steps
    for factor, indices in self.ordered_indices {
      for step, index in indices {
        input[step] = variates[index][path]
      }
      self.bridge.transform(input[:], output)
      for step, value in output {
        result[factor][start + step] = value
      }
    }
  }
  result
}

///|
/// Use the error-raising Sobol APIs so sequence errors reach `next_path`.
fn gaussian_sobol_sample(
  sample : @randomnumbers.Sample[Array[Double]],
) -> @randomnumbers.Sample[Array[Double]] raise @base.QlError {
  // Both Sobol generators return an owned copy of their sample value.
  let values = sample.value
  for i, value in values {
    values[i] = @distributions.InverseCumulativeNormal::standard_value(value)
  }
  sample
}

///|
pub struct SobolBrownianGenerator {
  priv base_ : SobolBrownianGeneratorBase
  priv generator : @randomnumbers.SobolRsg
}

///|
pub fn SobolBrownianGenerator::new(
  factors : Int32,
  steps : Int32,
  ordering : Ordering,
  seed~ : UInt64 = 0,
  direction_integers~ : @randomnumbers.DirectionIntegers = Jaeckel,
) -> SobolBrownianGenerator raise @base.QlError {
  let base_ = SobolBrownianGeneratorBase::new(factors, steps, ordering)
  let generator = @randomnumbers.SobolRsg::new(
    base_.dimension,
    seed~,
    direction_integers~,
  )
  { base_, generator, }
}

///|
pub impl SobolBrownianSequence for SobolBrownianGenerator with fn base(self) {
  self.base_
}

///|
pub impl SobolBrownianSequence for SobolBrownianGenerator with fn next_sequence(
  self,
) {
  gaussian_sobol_sample(self.generator.nextSequence())
}

///|
pub impl @marketmodels.BrownianGenerator for SobolBrownianGenerator with fn next_path(
  self,
) {
  SobolBrownianSequence::next_bridged_path(self)
}

///|
pub impl @marketmodels.BrownianGenerator for SobolBrownianGenerator with fn next_step(
  self,
  output,
) {
  self.base_.next_step(output)
}

///|
pub impl @marketmodels.BrownianGenerator for SobolBrownianGenerator with fn number_of_factors(
  self,
) {
  self.base_.number_of_factors()
}

///|
pub impl @marketmodels.BrownianGenerator for SobolBrownianGenerator with fn number_of_steps(
  self,
) {
  self.base_.number_of_steps()
}

///|
pub extend SobolBrownianGenerator with @marketmodels.BrownianGenerator::{
  next_path,
  next_step,
  number_of_factors,
  number_of_steps,
}

///|
pub extend SobolBrownianGenerator with SobolBrownianSequence::{
  ordered_indices,
  transform,
}

///|
pub struct SobolBrownianGeneratorFactory {
  priv ordering : Ordering
  priv seed : UInt64
  priv direction_integers : @randomnumbers.DirectionIntegers
}

///|
pub fn SobolBrownianGeneratorFactory::new(
  ordering : Ordering,
  seed~ : UInt64 = 0,
  direction_integers~ : @randomnumbers.DirectionIntegers = Jaeckel,
) -> SobolBrownianGeneratorFactory {
  { ordering, seed, direction_integers, }
}

///|
pub impl @marketmodels.BrownianGeneratorFactory for SobolBrownianGeneratorFactory with fn create(
  self,
  factors,
  steps,
) {
  SobolBrownianGenerator::new(
    factors,
    steps,
    self.ordering,
    seed=self.seed,
    direction_integers=self.direction_integers,
  )
}

///|
pub extend SobolBrownianGeneratorFactory with @marketmodels.BrownianGeneratorFactory::{
  create,
}

///|
pub struct Burley2020SobolBrownianGenerator {
  priv base_ : SobolBrownianGeneratorBase
  priv generator : @randomnumbers.Burley2020SobolRsg
}

///|
pub fn Burley2020SobolBrownianGenerator::new(
  factors : Int32,
  steps : Int32,
  ordering : Ordering,
  seed~ : UInt64 = 42,
  direction_integers~ : @randomnumbers.DirectionIntegers = Jaeckel,
  scramble_seed~ : UInt64 = 43,
) -> Burley2020SobolBrownianGenerator raise @base.QlError {
  let base_ = SobolBrownianGeneratorBase::new(factors, steps, ordering)
  let generator = @randomnumbers.Burley2020SobolRsg::new(
    base_.dimension,
    seed~,
    direction_integers~,
    scramble_seed~,
  )
  { base_, generator, }
}

///|
pub impl SobolBrownianSequence for Burley2020SobolBrownianGenerator with fn base(
  self,
) {
  self.base_
}

///|
pub impl SobolBrownianSequence for Burley2020SobolBrownianGenerator with fn next_sequence(
  self,
) {
  gaussian_sobol_sample(self.generator.nextSequence())
}

///|
pub impl @marketmodels.BrownianGenerator for Burley2020SobolBrownianGenerator with fn next_path(
  self,
) {
  SobolBrownianSequence::next_bridged_path(self)
}

///|
pub impl @marketmodels.BrownianGenerator for Burley2020SobolBrownianGenerator with fn next_step(
  self,
  output,
) {
  self.base_.next_step(output)
}

///|
pub impl @marketmodels.BrownianGenerator for Burley2020SobolBrownianGenerator with fn number_of_factors(
  self,
) {
  self.base_.number_of_factors()
}

///|
pub impl @marketmodels.BrownianGenerator for Burley2020SobolBrownianGenerator with fn number_of_steps(
  self,
) {
  self.base_.number_of_steps()
}

///|
pub extend Burley2020SobolBrownianGenerator with @marketmodels.BrownianGenerator::{
  next_path,
  next_step,
  number_of_factors,
  number_of_steps,
}

///|
pub extend Burley2020SobolBrownianGenerator with SobolBrownianSequence::{
  ordered_indices,
  transform,
}

///|
pub struct Burley2020SobolBrownianGeneratorFactory {
  priv ordering : Ordering
  priv seed : UInt64
  priv direction_integers : @randomnumbers.DirectionIntegers
  priv scramble_seed : UInt64
}

///|
pub fn Burley2020SobolBrownianGeneratorFactory::new(
  ordering : Ordering,
  seed~ : UInt64 = 42,
  direction_integers~ : @randomnumbers.DirectionIntegers = Jaeckel,
  scramble_seed~ : UInt64 = 43,
) -> Burley2020SobolBrownianGeneratorFactory {
  { ordering, seed, direction_integers, scramble_seed, }
}

///|
pub impl @marketmodels.BrownianGeneratorFactory for Burley2020SobolBrownianGeneratorFactory with fn create(
  self,
  factors,
  steps,
) {
  Burley2020SobolBrownianGenerator::new(
    factors,
    steps,
    self.ordering,
    seed=self.seed,
    direction_integers=self.direction_integers,
    scramble_seed=self.scramble_seed,
  )
}

///|
pub extend Burley2020SobolBrownianGeneratorFactory with @marketmodels.BrownianGeneratorFactory::{
  create,
}
