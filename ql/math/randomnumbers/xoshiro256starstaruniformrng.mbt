// Ported from QuantLib v1.44 ql/math/randomnumbers/xoshiro256starstaruniformrng.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/xoshiro256starstaruniformrng.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Ralf Konrad Eckel
// Written in 2018 by David Blackman and Sebastiano Vigna.
// SplitMix64 written in 2015 by Sebastiano Vigna.
// Both reference implementations are dedicated to the public domain under CC0 1.0.

///|
/// xoshiro256** uniform random number generator.
pub struct Xoshiro256StarStarUniformRng {
  mut s0 : UInt64
  mut s1 : UInt64
  mut s2 : UInt64
  mut s3 : UInt64
}

///|
priv struct SplitMix64 {
  mut state : UInt64
}

///|
/// Seed the generator through SplitMix64. A zero seed uses the shared seed source.
pub fn Xoshiro256StarStarUniformRng::new(
  seed~ : UInt64 = 0UL,
) -> Xoshiro256StarStarUniformRng {
  let actual_seed = if seed == 0UL {
    SeedGenerator::instance().get()
  } else {
    seed
  }
  let splitmix = SplitMix64::{ state: actual_seed, }
  let s0 = splitmix.next()
  let s1 = splitmix.next()
  let s2 = splitmix.next()
  let s3 = splitmix.next()
  { s0, s1, s2, s3, }
}

///|
/// Construct from an explicit four-word state, matching the C++ overload.
pub fn Xoshiro256StarStarUniformRng::from_state(
  s0 : UInt64,
  s1 : UInt64,
  s2 : UInt64,
  s3 : UInt64,
) -> Xoshiro256StarStarUniformRng {
  { s0, s1, s2, s3, }
}

///|
/// Return an independent generator with the same state (K0025, D0054).
pub fn Xoshiro256StarStarUniformRng::copy(
  self : Xoshiro256StarStarUniformRng,
) -> Xoshiro256StarStarUniformRng {
  Xoshiro256StarStarUniformRng::from_state(self.s0, self.s1, self.s2, self.s3)
}

///|
fn SplitMix64::next(self : SplitMix64) -> UInt64 {
  self.state += 0x9e3779b97f4a7c15UL
  let z = (self.state ^ (self.state >> 30)) * 0xbf58476d1ce4e5b9UL
  let z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL
  z ^ (z >> 31)
}

///|
fn rotate_left(value : UInt64, count : Int32) -> UInt64 {
  (value << count) | (value >> (64 - count))
}

///|
/// Return the next unsigned 64-bit value.
pub fn Xoshiro256StarStarUniformRng::nextInt64(
  self : Xoshiro256StarStarUniformRng,
) -> UInt64 {
  let result = rotate_left(self.s1 * 5UL, 7) * 9UL
  let t = self.s1 << 17
  self.s2 = self.s2 ^ self.s0
  self.s3 = self.s3 ^ self.s1
  self.s1 = self.s1 ^ self.s2
  self.s0 = self.s0 ^ self.s3
  self.s2 = self.s2 ^ t
  self.s3 = rotate_left(self.s3, 45)
  result
}

///|
/// Return a uniform real in the open interval (0, 1).
pub fn Xoshiro256StarStarUniformRng::nextReal(
  self : Xoshiro256StarStarUniformRng,
) -> Double {
  ((self.nextInt64() >> 11).to_double() + 0.5) * (1.0 / 9007199254740992.0)
}

///|
pub fn Xoshiro256StarStarUniformRng::next(
  self : Xoshiro256StarStarUniformRng,
) -> Sample[Double] {
  Sample::new(self.nextReal(), 1.0)
}

///|
pub impl UniformRng for Xoshiro256StarStarUniformRng with fn next(self) {
  Xoshiro256StarStarUniformRng::next(self)
}
