// Ported from QuantLib v1.44 ql/math/randomnumbers/mt19937uniformrng.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2010 Kakhkhor Abdijalilov
// Copyright (C) 1997 - 2002 Makoto Matsumoto and Takuji Nishimura

///|
/// Mersenne Twister uniform random number generator (MT19937).
pub struct MersenneTwisterUniformRng {
  state : Array[UInt32]
  mut index : Int32
}

///|
/// Initialize MT19937 with a scalar seed. A zero seed uses SeedGenerator.
pub fn MersenneTwisterUniformRng::new(
  seed~ : UInt64 = 0,
) -> MersenneTwisterUniformRng {
  let rng = { state: Array::make(624, 0U), index: 624, }
  rng.seedInitialization(
    if seed == 0 {
      SeedGenerator::instance().get().to_uint()
    } else {
      seed.to_uint()
    },
  )
  rng
}

///|
/// Initialize MT19937 with a seed array, as in the original C++ overload.
pub fn MersenneTwisterUniformRng::from_seeds(
  seeds : Array[UInt64],
) -> MersenneTwisterUniformRng {
  let rng = { state: Array::make(624, 0U), index: 624, }
  rng.seedInitialization(19650218U)
  let mut i = 1
  let mut j = 0
  let mut k = if 624 > seeds.length() { 624 } else { seeds.length() }
  while k > 0 {
    let previous = rng.state[i - 1]
    let value = rng.state[i] ^ ((previous ^ (previous >> 30)) * 1664525U)
    rng.state[i] = value + seeds[j].to_uint() + j.reinterpret_as_uint()
    i += 1
    j += 1
    if i >= 624 {
      rng.state[0] = rng.state[623]
      i = 1
    }
    if j >= seeds.length() {
      j = 0
    }
    k -= 1
  }
  k = 623
  while k > 0 {
    let previous = rng.state[i - 1]
    rng.state[i] = (
        rng.state[i] ^ ((previous ^ (previous >> 30)) * 1566083941U)
      ) -
      i.reinterpret_as_uint()
    i += 1
    if i >= 624 {
      rng.state[0] = rng.state[623]
      i = 1
    }
    k -= 1
  }
  rng.state[0] = 0x80000000U
  rng
}

///|
/// Initialize the MT19937 state from a 32-bit seed.
fn MersenneTwisterUniformRng::seedInitialization(
  self : MersenneTwisterUniformRng,
  seed : UInt32,
) -> Unit {
  self.state[0] = seed
  for i in 1..<624 {
    let previous = self.state[i - 1]
    self.state[i] = 1812433253U * (previous ^ (previous >> 30)) +
      i.reinterpret_as_uint()
  }
  self.index = 624
}

///|
fn MersenneTwisterUniformRng::twist(self : MersenneTwisterUniformRng) -> Unit {
  for k in 0..<624 {
    let next = (k + 1) % 624
    let source = (k + 397) % 624
    let y = (self.state[k] & 0x80000000U) | (self.state[next] & 0x7fffffffU)
    let odd = if (y & 1U) == 0U { 0U } else { 0x9908b0dfU }
    self.state[k] = self.state[source] ^ (y >> 1) ^ odd
  }
  self.index = 0
}

///|
/// Return the next unsigned 32-bit output.
pub fn MersenneTwisterUniformRng::nextInt32(
  self : MersenneTwisterUniformRng,
) -> UInt32 {
  if self.index == 624 {
    self.twist()
  }
  let mut y = self.state[self.index]
  self.index += 1
  y = y ^ (y >> 11)
  y = y ^ ((y << 7) & 0x9d2c5680U)
  y = y ^ ((y << 15) & 0xefc60000U)
  y = y ^ (y >> 18)
  y
}

///|
/// Return an independent deep copy of the generator state (D0054).
pub fn MersenneTwisterUniformRng::copy(
  self : MersenneTwisterUniformRng,
) -> MersenneTwisterUniformRng {
  { state: self.state.copy(), index: self.index, }
}

///|
pub fn MersenneTwisterUniformRng::nextReal(
  self : MersenneTwisterUniformRng,
) -> Double {
  (self.nextInt32().to_double() + 0.5) / 4294967296.0
}

///|
pub impl UniformRng for MersenneTwisterUniformRng with fn next(self) {
  Sample::new(self.nextReal(), 1.0)
}

///|
pub impl UniformInt32Rng for MersenneTwisterUniformRng with fn next_int32(self) {
  self.nextInt32().to_uint64()
}
