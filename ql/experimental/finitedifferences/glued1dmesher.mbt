// Ported from QuantLib v1.44 ql/experimental/finitedifferences/glued1dmesher.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/glued1dmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers

///|
/// A one-dimensional mesher formed by joining two ordered meshers.
pub struct Glued1dMesher {
  base_ : @grid.Fdm1dMesherBase
  common_point_ : Bool
}

///|
pub fn Glued1dMesher::new(
  left_mesher : &@grid.Fdm1dMesher,
  right_mesher : &@grid.Fdm1dMesher,
) -> Glued1dMesher raise @base.QlError {
  let left = left_mesher.locations()
  let right = right_mesher.locations()
  @base.ql_require(
    left.length() > 0 && right.length() > 0,
    "meshers must not be empty",
  )
  let common_point = @math.close(left[left.length() - 1], right[0])
  @base.ql_require(
    left[left.length() - 1] <= right[0],
    "left mesher rightmost point must not be greater than right mesher leftmost point",
  )
  let duplicate_count = if common_point { 1 } else { 0 }
  let size = left.length() + right.length() - duplicate_count
  let mesher_base = @grid.Fdm1dMesherBase::new(size)
  for i in 0..<left.length() {
    mesher_base.set_location(i, left[i])
  }
  let right_start = if common_point { 1 } else { 0 }
  for i in right_start..<right.length() {
    mesher_base.set_location(left.length() + i - right_start, right[i])
  }
  for i in 0..<(size - 1) {
    let spacing = mesher_base.location(i + 1) - mesher_base.location(i)
    mesher_base.set_dplus(i, spacing)
    mesher_base.set_dminus(i + 1, spacing)
  }
  mesher_base.set_dplus(size - 1, @base.null())
  mesher_base.set_dminus(0, @base.null())
  { base_: mesher_base, common_point_: common_point, }
}

///|
pub impl @grid.Fdm1dMesher for Glued1dMesher with fn base(self) {
  self.base_
}
