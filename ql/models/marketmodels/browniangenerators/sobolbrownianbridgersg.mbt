// Ported from QuantLib v1.44 ql/math/randomnumbers/sobolbrownianbridgersg.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/sobolbrownianbridgersg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
fn set_next_bridge_sequence(
  generator : &@marketmodels.BrownianGenerator,
  values : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise {
    ignore(@marketmodels.BrownianGenerator::next_path(generator))
    let factors = @marketmodels.BrownianGenerator::number_of_factors(generator)
    let steps = @marketmodels.BrownianGenerator::number_of_steps(generator)
    let output = Array::make(factors, 0.0)
    for step in 0..<steps {
      ignore(@marketmodels.BrownianGenerator::next_step(generator, output))
      for factor, value in output {
        values[step * factors + factor] = value
      }
    }
  })
}

///|
/// Adapts a Sobol Brownian generator to a flat sequence in step-major order.
pub struct SobolBrownianBridgeRsg {
  priv generator : SobolBrownianGenerator
  priv values : Array[Double]
}

///|
pub fn SobolBrownianBridgeRsg::new(
  factors : Int32,
  steps : Int32,
  ordering~ : Ordering = Diagonal,
  seed~ : UInt64 = 0,
  direction_integers~ : @randomnumbers.DirectionIntegers = JoeKuoD7,
) -> SobolBrownianBridgeRsg raise @base.QlError {
  let generator = SobolBrownianGenerator::new(
    factors,
    steps,
    ordering,
    seed~,
    direction_integers~,
  )
  { generator, values: Array::make(factors * steps, 0.0), }
}

///|
/// Advances one path and returns its increments, grouped by time step.
pub fn SobolBrownianBridgeRsg::nextSequence(
  self : SobolBrownianBridgeRsg,
) -> @randomnumbers.Sample[Array[Double]] raise @base.QlError {
  set_next_bridge_sequence(self.generator, self.values)
  self.lastSequence()
}

///|
/// Returns a snapshot of the last sample, with weight 1 and zero increments
/// before the first path. The C++ const reference maps to a copy (K0033).
pub fn SobolBrownianBridgeRsg::lastSequence(
  self : SobolBrownianBridgeRsg,
) -> @randomnumbers.Sample[Array[Double]] {
  @randomnumbers.Sample::new(self.values.copy(), 1.0)
}

///|
pub fn SobolBrownianBridgeRsg::dimension(
  self : SobolBrownianBridgeRsg,
) -> Int32 {
  self.values.length()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for SobolBrownianBridgeRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for SobolBrownianBridgeRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for SobolBrownianBridgeRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl @randomnumbers.UniformRsg for SobolBrownianBridgeRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl @randomnumbers.UniformRsg for SobolBrownianBridgeRsg with fn next_sequence(
  self,
) {
  try! self.nextSequence()
}

///|
/// Adapts a Burley 2020 scrambled Sobol generator to a flat sequence in step-major order.
pub struct Burley2020SobolBrownianBridgeRsg {
  priv generator : Burley2020SobolBrownianGenerator
  priv values : Array[Double]
}

///|
pub fn Burley2020SobolBrownianBridgeRsg::new(
  factors : Int32,
  steps : Int32,
  ordering~ : Ordering = Diagonal,
  seed~ : UInt64 = 42,
  direction_integers~ : @randomnumbers.DirectionIntegers = JoeKuoD7,
  scramble_seed~ : UInt64 = 43,
) -> Burley2020SobolBrownianBridgeRsg raise @base.QlError {
  let generator = Burley2020SobolBrownianGenerator::new(
    factors,
    steps,
    ordering,
    seed~,
    direction_integers~,
    scramble_seed~,
  )
  { generator, values: Array::make(factors * steps, 0.0), }
}

///|
/// Advances one path and returns its increments, grouped by time step.
pub fn Burley2020SobolBrownianBridgeRsg::nextSequence(
  self : Burley2020SobolBrownianBridgeRsg,
) -> @randomnumbers.Sample[Array[Double]] raise @base.QlError {
  set_next_bridge_sequence(self.generator, self.values)
  self.lastSequence()
}

///|
/// Returns a snapshot of the last sample, with weight 1 and zero increments
/// before the first path. The C++ const reference maps to a copy (K0033).
pub fn Burley2020SobolBrownianBridgeRsg::lastSequence(
  self : Burley2020SobolBrownianBridgeRsg,
) -> @randomnumbers.Sample[Array[Double]] {
  @randomnumbers.Sample::new(self.values.copy(), 1.0)
}

///|
pub fn Burley2020SobolBrownianBridgeRsg::dimension(
  self : Burley2020SobolBrownianBridgeRsg,
) -> Int32 {
  self.values.length()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for Burley2020SobolBrownianBridgeRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for Burley2020SobolBrownianBridgeRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl @montecarlo.MonteCarloSequenceGenerator for Burley2020SobolBrownianBridgeRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl @randomnumbers.UniformRsg for Burley2020SobolBrownianBridgeRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl @randomnumbers.UniformRsg for Burley2020SobolBrownianBridgeRsg with fn next_sequence(
  self,
) {
  try! self.nextSequence()
}
