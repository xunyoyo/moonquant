// Ported from QuantLib v1.44 ql/math/randomnumbers/burley2020sobolrsg.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/burley2020sobolrsg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Peter Caspers

///|
/// Scrambled Sobol sequence using Burley's hash-based Owen scrambling.
pub struct Burley2020SobolRsg {
  priv sobol : SobolRsg
  priv group_seeds : Array[UInt32]
  priv mut next_counter : UInt32
  priv sequence : SobolRsgSample
}

///|
pub fn Burley2020SobolRsg::new(
  dimension : Int32,
  seed~ : UInt64 = 42UL,
  direction_integers~ : DirectionIntegers = Jaeckel,
  scramble_seed~ : UInt64 = 43UL,
) -> Burley2020SobolRsg raise @base.QlError {
  let sobol = SobolRsg::new(
    dimension,
    seed~,
    direction_integers~,
    use_gray_code=false,
  )
  let mt = MersenneTwisterUniformRng::new(seed=scramble_seed)
  let group_seeds = Array::makei((dimension - 1) / 4 + 1, _ => mt.nextInt32())
  {
    sobol,
    group_seeds,
    next_counter: 0U,
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
  }
}

///|
fn burley_reverse_bits(value : UInt32) -> UInt32 {
  let x = ((value & 0x55555555U) << 1) | ((value >> 1) & 0x55555555U)
  let x = ((x & 0x33333333U) << 2) | ((x >> 2) & 0x33333333U)
  let x = ((x & 0x0f0f0f0fU) << 4) | ((x >> 4) & 0x0f0f0f0fU)
  let x = ((x & 0x00ff00ffU) << 8) | ((x >> 8) & 0x00ff00ffU)
  (x << 16) | (x >> 16)
}

///|
fn burley_scramble(value : UInt32, seed : UInt32) -> UInt32 {
  let x = burley_reverse_bits(value) + seed
  let x = x ^ (x * 0x6c50b47cU)
  let x = x ^ (x * 0xb82f1e52U)
  let x = x ^ (x * 0xc7afe638U)
  burley_reverse_bits(x ^ (x * 0x8d22f6e6U))
}

///|
fn burley_hash_mix(value : UInt64) -> UInt64 {
  let multiplier = 0xe9846af9b1a615dUL
  let x = (value ^ (value >> 32)) * multiplier
  let x = (x ^ (x >> 32)) * multiplier
  x ^ (x >> 28)
}

///|
fn burley_hash_combine(seed : UInt64, value : UInt64) -> UInt64 {
  // The initial mix of zero is zero.
  let hash = (value & 0xffffffffUL) + burley_hash_mix(value >> 32)
  burley_hash_mix(seed + 0x9e3779b9UL + hash)
}

///|
pub fn Burley2020SobolRsg::dimension(self : Burley2020SobolRsg) -> Int32 {
  self.sobol.dimension()
}

///|
/// Seek to the requested point. The next draw starts at that same point.
pub fn Burley2020SobolRsg::skipTo(
  self : Burley2020SobolRsg,
  n : UInt32,
) -> Array[UInt32] raise @base.QlError {
  self.next_counter = n
  let point = self.nextInt32Sequence()
  self.next_counter -= 1U
  point
}

///|
/// Advance and return a snapshot of the scrambled integer point (K0033).
pub fn Burley2020SobolRsg::nextInt32Sequence(
  self : Burley2020SobolRsg,
) -> Array[UInt32] raise @base.QlError {
  let index = burley_scramble(self.next_counter, self.group_seeds[0])
  let point = self.sobol.skipTo(index)
  for group, group_seed in self.group_seeds {
    let mut seed = group_seed.to_uint64()
    let start = 4 * group
    let end = if start + 4 < point.length() {
      start + 4
    } else {
      point.length()
    }
    for i in start..<end {
      seed = burley_hash_combine(seed, (i - start).to_uint64())
      point[i] = burley_scramble(point[i], seed.to_uint())
    }
  }
  self.next_counter += 1U
  @base.ql_require(
    self.next_counter != 0U,
    "Burley2020SobolRsg::nextInt32Sequence(): period exceeded",
  )
  point
}

///|
/// Advance and return the scrambled point normalized to the open interval (0, 1).
pub fn Burley2020SobolRsg::nextSequence(
  self : Burley2020SobolRsg,
) -> SobolRsgSample raise @base.QlError {
  let point = self.nextInt32Sequence()
  for i, value in point {
    self.sequence.value[i] = (value.to_double() + 0.5) / 4294967296.0
  }
  self.lastSequence()
}

///|
/// Return a snapshot of the last real-valued sample (K0033).
pub fn Burley2020SobolRsg::lastSequence(
  self : Burley2020SobolRsg,
) -> SobolRsgSample {
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
pub impl UniformRsg for Burley2020SobolRsg with fn next_sequence(self) {
  try! self.nextSequence()
}

///|
pub impl UniformRsg for Burley2020SobolRsg with fn dimension(self) {
  self.dimension()
}

///|
pub impl SeededUniformRsg for Burley2020SobolRsg with fn specialization() {
  "Burley2020SobolRsg"
}
