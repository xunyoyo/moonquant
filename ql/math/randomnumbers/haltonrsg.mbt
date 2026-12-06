// Ported from QuantLib v1.44 ql/math/randomnumbers/haltonrsg.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/haltonrsg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2002 Peter Jäckel "Monte Carlo Methods in Finance".

///|
/// Halton low-discrepancy sequence generator.
pub struct HaltonRsg {
  priv dimensionality : Int32
  priv mut sequence_counter : UInt64
  priv sequence : Sample[Array[Double]]
  priv random_start : Array[UInt64]
  priv random_shift : Array[Double]
}

///|
pub fn HaltonRsg::new(
  dimensionality : Int32,
  seed~ : UInt64 = 0UL,
  random_start~ : Bool = true,
  random_shift~ : Bool = false,
) -> HaltonRsg raise @base.QlError {
  @base.ql_require(dimensionality > 0, "dimensionality must be greater than 0")
  let mut random_start_values = Array::make(dimensionality, 0UL)
  let mut random_shift_values = Array::make(dimensionality, 0.0)
  if random_start || random_shift {
    let uniform_rsg = RandomSequenceGenerator::from_seed(dimensionality, seed~)
    if random_start {
      random_start_values = uniform_rsg.next_int32_sequence()
    }
    if random_shift {
      random_shift_values = uniform_rsg.next_sequence().value
    }
  }
  {
    dimensionality,
    sequence_counter: 0UL,
    sequence: Sample::new(Array::make(dimensionality, 0.0), 1.0),
    random_start: random_start_values,
    random_shift: random_shift_values,
  }
}

///|
pub fn HaltonRsg::dimension(self : HaltonRsg) -> Int32 {
  self.dimensionality
}

///|
/// Return a snapshot of the last sequence value.
pub fn HaltonRsg::lastSequence(self : HaltonRsg) -> Sample[Array[Double]] {
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
pub fn HaltonRsg::nextSequence(
  self : HaltonRsg,
) -> Sample[Array[Double]] raise @base.QlError {
  self.sequence_counter += 1UL
  for i in 0..<self.dimensionality {
    let base = @math.PrimeNumbers::get(i)
    let mut index = self.sequence_counter + self.random_start[i]
    let mut fraction = 1.0
    let mut value = 0.0
    while index != 0UL {
      fraction /= base.to_double()
      value += (index % base).to_double() * fraction
      index /= base
    }
    value += self.random_shift[i]
    self.sequence.value[i] = value - value.floor()
  }
  self.lastSequence()
}

///|
pub impl UniformRsg for HaltonRsg with fn next_sequence(self) {
  try! self.nextSequence()
}

///|
pub impl UniformRsg for HaltonRsg with fn dimension(self) {
  self.dimension()
}
