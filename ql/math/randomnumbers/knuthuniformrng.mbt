// Ported from QuantLib v1.44 ql/math/randomnumbers/knuthuniformrng.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/knuthuniformrng.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Knuth's subtractive uniform random number generator.
pub struct KnuthUniformRng {
  buffer : Array[Double]
  mut pointer : Int32
  mut sentinel : Int32
  state : Array[Double]
}

///|
/// Initialize from a seed. A zero seed is replaced by SeedGenerator.
pub fn KnuthUniformRng::new(seed~ : Int64 = 0L) -> KnuthUniformRng {
  let actual_seed = if seed == 0L {
    SeedGenerator::instance().get().reinterpret_as_int64()
  } else {
    seed
  }
  let rng = {
    buffer: Array::make(1009, 0.0),
    pointer: 1009,
    sentinel: 1009,
    state: Array::make(100, 0.0),
  }
  rng.start(actual_seed)
  rng
}

///|
fn KnuthUniformRng::mod_sum(
  _self : KnuthUniformRng,
  x : Double,
  y : Double,
) -> Double {
  let sum = x + y
  sum - sum.to_int().to_double()
}

///|
fn KnuthUniformRng::is_odd(_self : KnuthUniformRng, value : Int64) -> Bool {
  (value & 1L) != 0L
}

///|
fn KnuthUniformRng::start(self : KnuthUniformRng, seed : Int64) -> Unit {
  let u = Array::make(199, 0.0)
  let ul = Array::make(199, 0.0)
  let ulp = 1.0 / 4503599627370496.0
  let mut ss = 2.0 * ulp * ((seed & 0x3fffffffL).to_double() + 2.0)
  for j in 0..<100 {
    u[j] = ss
    ss += ss
    if ss >= 1.0 {
      ss -= 1.0 - 2.0 * ulp
    }
  }
  u[1] += ulp
  ul[1] = ulp
  let mut s = seed & 0x3fffffffL
  let mut t = 69
  while t != 0 {
    for j = 99; j >= 1; j = j - 1 {
      ul[2 * j] = ul[j]
      u[2 * j] = u[j]
    }
    let mut j = 198
    while j > 63 {
      ul[199 - j] = 0.0
      u[199 - j] = u[j] - ul[j]
      j -= 2
    }
    j = 198
    while j >= 100 {
      if ul[j] != 0.0 {
        let first = j - 63
        ul[first] = ulp - ul[first]
        u[first] = self.mod_sum(u[first], u[j])
        let second = j - 100
        ul[second] = ulp - ul[second]
        u[second] = self.mod_sum(u[second], u[j])
      }
      j -= 1
    }
    if self.is_odd(s) {
      for j = 100; j >= 1; j = j - 1 {
        ul[j] = ul[j - 1]
        u[j] = u[j - 1]
      }
      ul[0] = ul[100]
      u[0] = u[100]
      if ul[100] != 0.0 {
        ul[37] = ulp - ul[37]
        u[37] = self.mod_sum(u[37], u[100])
      }
    }
    if s != 0L {
      s = s >> 1
    } else {
      t -= 1
    }
  }
  for j in 0..<37 {
    self.state[j + 63] = u[j]
  }
  for j in 37..<100 {
    self.state[j - 37] = u[j]
  }
}

///|
fn KnuthUniformRng::fill(
  self : KnuthUniformRng,
  output : Array[Double],
  count : Int32,
) -> Unit {
  for j in 0..<100 {
    output[j] = self.state[j]
  }
  for j in 100..<count {
    output[j] = self.mod_sum(output[j - 100], output[j - 37])
  }
  let mut i = 0
  let mut j = count
  while i < 37 {
    self.state[i] = self.mod_sum(output[j - 100], output[j - 37])
    i += 1
    j += 1
  }
  while i < 100 {
    self.state[i] = self.mod_sum(output[j - 100], self.state[i - 37])
    i += 1
    j += 1
  }
}

///|
fn KnuthUniformRng::cycle(self : KnuthUniformRng) -> Double {
  self.fill(self.buffer, 1009)
  self.pointer = 1
  self.sentinel = 100
  self.buffer[0]
}

///|
pub fn KnuthUniformRng::next(self : KnuthUniformRng) -> Sample[Double] {
  let value = if self.pointer != self.sentinel {
    let result = self.buffer[self.pointer]
    self.pointer += 1
    result
  } else {
    self.cycle()
  }
  Sample::new(value, 1.0)
}

///|
pub impl UniformRng for KnuthUniformRng with fn next(self) {
  KnuthUniformRng::next(self)
}

///|
/// Return an independent generator with the same state (K0025, D0054).
pub fn KnuthUniformRng::copy(self : KnuthUniformRng) -> KnuthUniformRng {
  {
    buffer: self.buffer.copy(),
    pointer: self.pointer,
    sentinel: self.sentinel,
    state: self.state.copy(),
  }
}
