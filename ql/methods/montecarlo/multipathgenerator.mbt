// Ported from QuantLib v1.44 ql/methods/montecarlo/multipathgenerator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl
// Copyright (C) 2005 Klaus Spanderen

///|
/// Minimal sequence-generator interface required by Monte Carlo path generators.
pub(open) trait MonteCarloSequenceGenerator {
  fn dimension(self : Self) -> Int32
  fn next_sequence(self : Self) -> @randomnumbers.Sample[Array[Double]] raise @base.QlError
  fn last_sequence(self : Self) -> @randomnumbers.Sample[Array[Double]]
}

///|
/// Adapts pseudo-random sequence generators used by QuantLib's main RNG API.
pub impl[R : @randomnumbers.UniformRng] MonteCarloSequenceGenerator for @randomnumbers.RandomSequenceGenerator[
  R,
] with fn dimension(self) {
  self.dimension()
}

///|
pub impl[R : @randomnumbers.UniformRng] MonteCarloSequenceGenerator for @randomnumbers.RandomSequenceGenerator[
  R,
] with fn next_sequence(self) raise {
  self.next_sequence()
}

///|
pub impl[R : @randomnumbers.UniformRng] MonteCarloSequenceGenerator for @randomnumbers.RandomSequenceGenerator[
  R,
] with fn last_sequence(self) {
  self.last_sequence()
}

///|
/// Adapts inverse-cumulative random-sequence generators.
pub impl[
  Sequence : @randomnumbers.UniformRsg,
  Inverse : @randomnumbers.InverseCumulative,
] MonteCarloSequenceGenerator for @randomnumbers.InverseCumulativeRsg[
  Sequence,
  Inverse,
] with fn dimension(self) {
  self.dimension()
}

///|
pub impl[
  Sequence : @randomnumbers.UniformRsg,
  Inverse : @randomnumbers.InverseCumulative,
] MonteCarloSequenceGenerator for @randomnumbers.InverseCumulativeRsg[
  Sequence,
  Inverse,
] with fn next_sequence(self) raise {
  self.next_sequence()
}

///|
pub impl[
  Sequence : @randomnumbers.UniformRsg,
  Inverse : @randomnumbers.InverseCumulative,
] MonteCarloSequenceGenerator for @randomnumbers.InverseCumulativeRsg[
  Sequence,
  Inverse,
] with fn last_sequence(self) {
  self.last_sequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.SobolRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.SobolRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.SobolRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.Burley2020SobolRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.Burley2020SobolRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.Burley2020SobolRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.FaureRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.FaureRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.FaureRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.HaltonRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.HaltonRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.HaltonRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.LatticeRsg with fn dimension(
  self,
) {
  self.dimension()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.LatticeRsg with fn next_sequence(
  self,
) raise {
  self.nextSequence()
}

///|
pub impl MonteCarloSequenceGenerator for @randomnumbers.LatticeRsg with fn last_sequence(
  self,
) {
  self.lastSequence()
}

///|
pub impl[L : @randomnumbers.UniformRsg, P : @randomnumbers.UniformRsg] MonteCarloSequenceGenerator for @randomnumbers.RandomizedLDS[
  L,
  P,
] with fn dimension(self) {
  self.dimension()
}

///|
pub impl[L : @randomnumbers.UniformRsg, P : @randomnumbers.UniformRsg] MonteCarloSequenceGenerator for @randomnumbers.RandomizedLDS[
  L,
  P,
] with fn next_sequence(self) raise {
  self.nextSequence()
}

///|
pub impl[L : @randomnumbers.UniformRsg, P : @randomnumbers.UniformRsg] MonteCarloSequenceGenerator for @randomnumbers.RandomizedLDS[
  L,
  P,
] with fn last_sequence(self) {
  self.lastSequence()
}

///|
/// Generates a multi-asset path from a random-array sequence generator.
pub struct MultiPathGenerator[Generator] {
  priv brownian_bridge : Bool
  priv process : &@processes.StochasticProcess
  priv generator : Generator
  priv next : @randomnumbers.Sample[MultiPath]
}

///|
/// Creates a multi-path generator and validates the sequence dimension.
pub fn[Generator : MonteCarloSequenceGenerator] MultiPathGenerator::new(
  process : &@processes.StochasticProcess,
  times : @lattice.TimeGrid,
  generator : Generator,
  brownian_bridge~ : Bool = false,
) -> MultiPathGenerator[Generator] raise @base.QlError {
  @base.ql_require(
    generator.dimension() == process.factors() * (times.size() - 1),
    "sequence dimension does not match process factors times time steps",
  )
  @base.ql_require(times.size() > 1, "no times given")
  {
    brownian_bridge,
    process,
    generator,
    next: @randomnumbers.Sample::new(MultiPath::new(process.size(), times), 1.0),
  }
}

///|
/// Generates the next path using the next random sequence.
pub fn[Generator : MonteCarloSequenceGenerator] MultiPathGenerator::next(
  self : MultiPathGenerator[Generator],
) -> @randomnumbers.Sample[MultiPath] raise @base.QlError {
  self.next_with_antithetic(false)
}

///|
/// Generates the antithetic path using the most recent random sequence.
pub fn[Generator : MonteCarloSequenceGenerator] MultiPathGenerator::antithetic(
  self : MultiPathGenerator[Generator],
) -> @randomnumbers.Sample[MultiPath] raise @base.QlError {
  self.next_with_antithetic(true)
}

///|
/// C++ private helper `next(bool)` shared by regular and antithetic paths.
fn[Generator : MonteCarloSequenceGenerator] MultiPathGenerator::next_with_antithetic(
  self : MultiPathGenerator[Generator],
  antithetic : Bool,
) -> @randomnumbers.Sample[MultiPath] raise @base.QlError {
  if self.brownian_bridge {
    @base.ql_fail("Brownian bridge not supported")
  }
  let sequence = if antithetic {
    self.generator.last_sequence()
  } else {
    self.generator.next_sequence()
  }
  let asset_count = self.process.size()
  let factors = self.process.factors()
  let path = self.next.value
  let mut asset = self.process.initial_values()
  for j in 0..<asset_count {
    path[j].set_front(asset[j])
  }
  let temp = Array::make(factors, 0.0)
  self.next.weight = sequence.weight
  let time_grid = path[0].time_grid()
  for i in 1..<path.path_size() {
    let offset = (i - 1) * factors
    let t = time_grid[i - 1]
    let dt = time_grid.dt(i - 1)
    for j in 0..<factors {
      let value = sequence.value[offset + j]
      temp[j] = if antithetic { -value } else { value }
    }
    asset = self.process.evolve(
      t,
      asset,
      dt,
      @linear_algebra.QlArray::from_iter(temp.iter()),
    )
    for j in 0..<asset_count {
      path[j].set_value(i, asset[j])
    }
  }
  let source_path = self.next.value
  let paths = Array::make(source_path.asset_number(), source_path[0])
  for i in 1..<source_path.asset_number() {
    paths[i] = source_path[i]
  }
  @randomnumbers.Sample::new(MultiPath::from_paths(paths), self.next.weight)
}
