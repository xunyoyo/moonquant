// Ported from QuantLib v1.44 ql/math/randomnumbers/latticersg.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Lattice-rule low-discrepancy sequence generator.
pub struct LatticeRsg {
  dimension : Int32
  modulus : Int32
  mut index : UInt64
  z : Array[Double]
  sequence : Sample[Array[Double]]
}

///|
pub fn LatticeRsg::new(
  dimension : Int32,
  z : Array[Double],
  modulus : Int32,
) -> LatticeRsg {
  {
    dimension,
    modulus,
    index: 0UL,
    z: z.copy(),
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
  }
}

///|
/// Advance the sequence index by `n` points.
pub fn LatticeRsg::skipTo(self : LatticeRsg, n : UInt64) -> Unit {
  self.index += n
}

///|
/// Calculate and return the current lattice point, then advance the index.
pub fn LatticeRsg::nextSequence(self : LatticeRsg) -> Sample[Array[Double]] {
  for j in 0..<self.dimension {
    let theta = self.index.to_double() * self.z[j] / self.modulus.to_double()
    self.sequence.value[j] = if theta < 0.0 {
      theta + (-theta).floor()
    } else {
      theta - theta.floor()
    }
  }
  self.index += 1UL
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
pub fn LatticeRsg::lastSequence(self : LatticeRsg) -> Sample[Array[Double]] {
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
pub fn LatticeRsg::dimension(self : LatticeRsg) -> Int32 {
  self.dimension
}

///|
pub impl UniformRsg for LatticeRsg with fn next_sequence(self) {
  self.nextSequence()
}

///|
pub impl UniformRsg for LatticeRsg with fn dimension(self) {
  self.dimension
}
