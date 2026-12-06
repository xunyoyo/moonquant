// Ported from QuantLib v1.44 ql/math/randomnumbers/ranluxuniformrng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Luxury random generator using the 48-bit subtract-with-carry recurrence.
pub struct Ranlux64UniformRng {
  period : Int32
  returned : Int32
  state : Array[UInt64]
  mut carry : UInt64
  mut index : Int32
  mut outputs_left : Int32
}

///|
/// Create a Ranlux engine. `period` and `returned` correspond to P and R.
pub fn Ranlux64UniformRng::new(
  period : Int32,
  returned : Int32,
  seed~ : UInt64 = 19780503UL,
) -> Ranlux64UniformRng {
  let state = Array::make(24, 0UL)
  let modulus = 2147483563UL
  let mut value = if seed == 0UL { 19780503UL } else { seed }
  value = value % modulus
  if value == 0UL {
    value = 1UL
  }
  for i in 0..<24 {
    // std::subtract_with_carry_engine seeds each 48-bit word from two
    // consecutive 32-bit outputs, with the first output in the low bits.
    value = value * 40014UL % modulus
    let low = value
    value = value * 40014UL % modulus
    state[i] = ((value << 32) | low) & 0xffffffffffffUL
  }
  let carry = if state[23] == 0UL { 1UL } else { 0UL }
  { period, returned, state, carry, index: 0, outputs_left: returned, }
}

///|
fn Ranlux64UniformRng::base_next(self : Ranlux64UniformRng) -> UInt64 {
  let short_index = (self.index + 24 - 10) % 24
  let long_index = self.index
  let lhs = self.state[short_index]
  let rhs = self.state[long_index]
  let base = 0x1000000000000UL
  let mut value = lhs - rhs - self.carry
  if lhs < rhs + self.carry {
    value += base
    self.carry = 1UL
  } else {
    self.carry = 0UL
  }
  value = value & 0xffffffffffffUL
  self.state[long_index] = value
  self.index = (self.index + 1) % 24
  value
}

///|
/// Return the next uniform sample in [0, 1).
pub fn Ranlux64UniformRng::next(self : Ranlux64UniformRng) -> Sample[Double] {
  let value = self.base_next()
  self.outputs_left -= 1
  if self.outputs_left == 0 {
    for _ in 0..<(self.period - self.returned) {
      let _ = self.base_next()
    }
    self.outputs_left = self.returned
  }
  Sample::new(value.to_double() / 281474976710656.0, 1.0)
}

///|
/// Return an independent deep copy of the generator state (D0054).
pub fn Ranlux64UniformRng::copy(
  self : Ranlux64UniformRng,
) -> Ranlux64UniformRng {
  {
    period: self.period,
    returned: self.returned,
    state: self.state.copy(),
    carry: self.carry,
    index: self.index,
    outputs_left: self.outputs_left,
  }
}

///|
pub impl UniformRng for Ranlux64UniformRng with fn next(self) {
  self.next()
}

///|
pub struct Ranlux3UniformRng {
  priv engine : Ranlux64UniformRng
}

///|
pub fn Ranlux3UniformRng::new(seed~ : UInt64 = 19780503UL) -> Ranlux3UniformRng {
  { engine: Ranlux64UniformRng::new(223, 24, seed~), }
}

///|
pub fn Ranlux3UniformRng::next(self : Ranlux3UniformRng) -> Sample[Double] {
  self.engine.next()
}

///|
pub fn Ranlux3UniformRng::copy(self : Ranlux3UniformRng) -> Ranlux3UniformRng {
  { engine: self.engine.copy(), }
}

///|
pub impl UniformRng for Ranlux3UniformRng with fn next(self) {
  Ranlux3UniformRng::next(self)
}

///|
pub impl SeededUniformRng for Ranlux3UniformRng with fn specialization() {
  ("Ranlux3UniformRng", 223, 24)
}

///|
pub fn ranlux3_uniform_rng(seed~ : UInt64 = 19780503UL) -> Ranlux3UniformRng {
  Ranlux3UniformRng::new(seed~)
}

///|
pub struct Ranlux4UniformRng {
  priv engine : Ranlux64UniformRng
}

///|
pub fn Ranlux4UniformRng::new(seed~ : UInt64 = 19780503UL) -> Ranlux4UniformRng {
  { engine: Ranlux64UniformRng::new(389, 24, seed~), }
}

///|
pub fn Ranlux4UniformRng::next(self : Ranlux4UniformRng) -> Sample[Double] {
  self.engine.next()
}

///|
pub fn Ranlux4UniformRng::copy(self : Ranlux4UniformRng) -> Ranlux4UniformRng {
  { engine: self.engine.copy(), }
}

///|
pub impl SeededUniformRng for Ranlux4UniformRng with fn specialization() {
  ("Ranlux4UniformRng", 389, 24)
}

///|
pub impl UniformRng for Ranlux4UniformRng with fn next(self) {
  Ranlux4UniformRng::next(self)
}

///|
pub fn ranlux4_uniform_rng(seed~ : UInt64 = 19780503UL) -> Ranlux4UniformRng {
  Ranlux4UniformRng::new(seed~)
}
