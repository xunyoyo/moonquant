// Ported from QuantLib v1.44 ql/math/randomnumbers/lecuyeruniformrng.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/lecuyeruniformrng.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// L'Ecuyer generator with Bays-Durham shuffle.
pub struct LecuyerUniformRng {
  mut temp1 : Int64
  mut temp2 : Int64
  mut y : Int64
  buffer : Array[Int64]
}

///|
/// Initialize from a nonzero seed, or SeedGenerator when seed is zero.
pub fn LecuyerUniformRng::new(seed~ : Int64 = 0L) -> LecuyerUniformRng {
  let actual_seed = if seed != 0L {
    seed
  } else {
    SeedGenerator::instance().get().reinterpret_as_int64()
  }
  let rng = {
    temp1: actual_seed,
    temp2: actual_seed,
    y: 0L,
    buffer: Array::make(32, 0L),
  }
  for j = 39; j >= 0; j = j - 1 {
    let k = rng.temp1 / 53668L
    rng.temp1 = 40014L * (rng.temp1 - k * 53668L) - k * 12211L
    if rng.temp1 < 0L {
      rng.temp1 += 2147483563L
    }
    if j < 32 {
      rng.buffer[j] = rng.temp1
    }
  }
  rng.y = rng.buffer[0]
  rng
}

///|
/// Return the next shuffled uniform sample.
pub fn LecuyerUniformRng::next(self : LecuyerUniformRng) -> Sample[Double] {
  let mut k = self.temp1 / 53668L
  self.temp1 = 40014L * (self.temp1 - k * 53668L) - k * 12211L
  if self.temp1 < 0L {
    self.temp1 += 2147483563L
  }
  k = self.temp2 / 52774L
  self.temp2 = 40692L * (self.temp2 - k * 52774L) - k * 3791L
  if self.temp2 < 0L {
    self.temp2 += 2147483399L
  }
  let j = (self.y / 67108862L).to_int()
  self.y = self.buffer[j] - self.temp2
  self.buffer[j] = self.temp1
  if self.y < 1L {
    self.y += 2147483562L
  }
  let result = self.y.to_double() / 2147483563.0
  let max_random = 1.0 - @base.QL_EPSILON
  Sample::new(if result > max_random { max_random } else { result }, 1.0)
}

///|
/// Return an independent generator with the same state (K0025, D0054).
pub fn LecuyerUniformRng::copy(self : LecuyerUniformRng) -> LecuyerUniformRng {
  {
    temp1: self.temp1,
    temp2: self.temp2,
    y: self.y,
    buffer: self.buffer.copy(),
  }
}

///|
pub impl UniformRng for LecuyerUniformRng with fn next(self) {
  LecuyerUniformRng::next(self)
}
