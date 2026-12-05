// Ported from QuantLib v1.44 ql/math/randomnumbers/faurersg.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/faurersg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2004 Gianni Piolanti

///|
/// Faure low-discrepancy sequence generator.
pub struct FaureRsg {
  dimension : Int32
  base : Int32
  mbit : Int32
  priv progress : Ref[FaureRsgProgress]
  pow_base : Array[Array[Int64]]
  add_one : Array[Int64]
  pascal : Array[Array[Array[Int64]]]
  normalization_factor : Double
}

///|
priv struct FaureRsgProgress {
  sequence : Sample[Array[Double]]
  integer_sequence : Array[Int64]
  bary : Array[Int64]
  gray : Array[Array[Int64]]
}

///|
pub fn FaureRsg::new(dimension : Int32) -> FaureRsg raise @base.QlError {
  @base.ql_require(dimension > 0, "dimensionality must be greater than 0")
  let mut base = 2
  let mut prime_index = 1
  while base < dimension {
    base = @math.PrimeNumbers::get(prime_index).to_int()
    prime_index += 1
  }
  let mbit = (@core_math.ln(9223372036854775807.0) /
  @core_math.ln(base.to_double())).to_int()
  let gray = Array::makei(dimension, _ => Array::make(mbit + 1, 0L))
  let bary = Array::make(mbit + 1, 0L)
  let pow_base = Array::makei(mbit, _ => Array::make(2 * base - 1, 0L))
  pow_base[mbit - 1][base] = 1L
  for i = mbit - 2; i >= 0; i = i - 1 {
    pow_base[i][base] = pow_base[i + 1][base] * base.to_int64()
  }
  for i in 0..<mbit {
    for j in (base + 1)..<(2 * base - 1) {
      pow_base[i][j] = pow_base[i][j - 1] + pow_base[i][base]
    }
    for j = base - 1; j >= 0; j = j - 1 {
      pow_base[i][j] = pow_base[i][j + 1] - pow_base[i][base]
    }
  }
  let add_one = Array::make(base, 0L)
  for j in 0..<base {
    add_one[j] = ((j + 1) % base).to_int64()
  }
  let pascal = Array::makei(mbit, k => {
    Array::makei(dimension + 1, _ => Array::make(k + 1, 0L))
  })
  for k in 0..<mbit {
    pascal[k][0][k] = 1L
    pascal[k][1][0] = 1L
    pascal[k][1][k] = 1L
  }
  for k in 2..<mbit {
    for i in 1..<k {
      pascal[k][1][i] = (pascal[k - 1][1][i - 1] + pascal[k - 1][1][i]) %
        base.to_int64()
    }
  }
  let mut fact = 1L
  for j in 2..<dimension {
    for kk = mbit - 1; kk >= 0; kk = kk - 1 {
      let diagonal = mbit - kk - 1
      fact = if diagonal == 0 {
        1L
      } else {
        fact * j.to_int64() % base.to_int64()
      }
      for ii in 0..<=kk {
        pascal[diagonal + ii][j][ii] = fact *
          pascal[diagonal + ii][1][ii] %
          base.to_int64()
      }
    }
  }
  {
    dimension,
    base,
    mbit,
    progress: Ref({
      sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
      integer_sequence: Array::make(dimension, 0L),
      bary,
      gray,
    }),
    pow_base,
    add_one,
    pascal,
    normalization_factor: base.to_double() * pow_base[0][base].to_double(),
  }
}

///|
fn FaureRsg::generate_next_int_sequence(self : FaureRsg) -> Bool {
  let progress = self.progress.val
  let mut bit = 0
  progress.bary[bit] = self.add_one[progress.bary[bit].to_int()]
  while progress.bary[bit] == 0L {
    bit += 1
    progress.bary[bit] = self.add_one[progress.bary[bit].to_int()]
  }
  if bit == self.mbit {
    return false
  }
  for i in 0..<self.dimension {
    for j in 0..<=bit {
      let previous = progress.gray[i][j]
      progress.gray[i][j] = (self.pascal[bit][i][j] + previous) %
        self.base.to_int64()
      let g1 = progress.gray[i][j]
      let g2 = self.base.to_int64() - 1L + g1 - previous
      progress.integer_sequence[i] += self.pow_base[j][g2.to_int()]
    }
  }
  true
}

///|
pub fn FaureRsg::nextIntSequence(
  self : FaureRsg,
) -> Array[Int64] raise @base.QlError {
  @base.ql_require(
    self.generate_next_int_sequence(),
    "Error processing Faure sequence.",
  )
  self.lastIntSequence()
}

///|
/// Return a snapshot of the last integer sequence (K0033).
pub fn FaureRsg::lastIntSequence(self : FaureRsg) -> Array[Int64] {
  self.progress.val.integer_sequence.copy()
}

///|
pub fn FaureRsg::nextSequence(
  self : FaureRsg,
) -> Sample[Array[Double]] raise @base.QlError {
  @base.ql_require(
    self.generate_next_int_sequence(),
    "Error processing Faure sequence.",
  )
  let progress = self.progress.val
  for i in 0..<self.dimension {
    progress.sequence.value[i] = progress.integer_sequence[i].to_double() /
      self.normalization_factor
  }
  self.lastSequence()
}

///|
/// Return a snapshot of the last real sequence (K0033).
pub fn FaureRsg::lastSequence(self : FaureRsg) -> Sample[Array[Double]] {
  let sequence = self.progress.val.sequence
  Sample::new(sequence.value.copy(), sequence.weight)
}

///|
pub fn FaureRsg::dimension(self : FaureRsg) -> Int32 {
  self.dimension
}

///|
pub impl UniformRsg for FaureRsg with fn next_sequence(self) {
  if self.generate_next_int_sequence() {
    let progress = self.progress.val
    for i in 0..<self.dimension {
      progress.sequence.value[i] = progress.integer_sequence[i].to_double() /
        self.normalization_factor
    }
  }
  let sequence = self.progress.val.sequence
  Sample::new(sequence.value.copy(), sequence.weight)
}

///|
pub impl UniformRsg for FaureRsg with fn dimension(self) {
  self.dimension
}

///|
/// Return an independent deep copy of all Faure generator state.
pub fn FaureRsg::copy(self : FaureRsg) -> FaureRsg {
  {
    dimension: self.dimension,
    base: self.base,
    mbit: self.mbit,
    progress: Ref({
      sequence: Sample::new(
        self.progress.val.sequence.value.copy(),
        self.progress.val.sequence.weight,
      ),
      integer_sequence: self.progress.val.integer_sequence.copy(),
      bary: self.progress.val.bary.copy(),
      gray: self.progress.val.gray.map(fn(row) { row.copy() }),
    }),
    pow_base: self.pow_base.map(fn(row) { row.copy() }),
    add_one: self.add_one.copy(),
    pascal: self.pascal.map(fn(matrix) { matrix.map(fn(row) { row.copy() }) }),
    normalization_factor: self.normalization_factor,
  }
}
