// Ported from QuantLib v1.44 ql/methods/montecarlo/path.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2003 Ferdinando Ametrano

///|
/// Single-factor random walk, including the initial asset value as its first point.
pub struct Path {
  priv time_grid : @lattice.TimeGrid
  priv values : @linear_algebra.QlArray
}

///|
/// Creates a path whose values match the supplied time grid.
pub fn Path::new(
  time_grid : @lattice.TimeGrid,
  values? : @linear_algebra.QlArray,
) -> Path raise @base.QlError {
  let values = match values {
    Some(values) if !values.is_empty() => values.copy()
    Some(_) | None => @linear_algebra.QlArray::new(time_grid.size())
  }
  @base.ql_require(
    values.length() == time_grid.size(),
    "different number of times and asset values",
  )
  { time_grid, values, }
}

///|
/// Whether the time grid has no points.
pub fn Path::empty(self : Path) -> Bool {
  self.time_grid.empty()
}

///|
/// Number of points in the path.
pub fn Path::length(self : Path) -> Int32 {
  self.time_grid.size()
}

///|
/// Asset value at a path point, raising on an invalid index.
pub fn Path::at(self : Path, i : Int32) -> Double raise @base.QlError {
  self.values.get_checked(i)
}

///|
/// Asset value at a path point, raising on an invalid index.
#alias("_[_]")
pub fn Path::get(self : Path, i : Int32) -> Double {
  self.values[i]
}

///|
/// Sets the asset value at a path point, raising on an invalid index.
pub fn Path::set_at(
  self : Path,
  i : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  self.values.set_checked(i, value)
}

///|
/// Sets the asset value through indexing syntax.
#alias("_[_]=_")
pub fn Path::set(self : Path, i : Int32, value : Double) -> Unit {
  self.values[i] = value
}

///|
/// Initial asset value.
pub fn Path::front(self : Path) -> Double {
  self.values.front()
}

///|
/// Sets the initial asset value.
pub fn Path::set_front(self : Path, value : Double) -> Unit {
  self.values.set(0, value)
}

///|
/// Final asset value.
pub fn Path::back(self : Path) -> Double {
  self.values.back()
}

///|
/// Sets the final asset value.
pub fn Path::set_back(self : Path, value : Double) -> Unit {
  self.values.set(self.values.length() - 1, value)
}

///|
/// Asset value at a path point.
pub fn Path::value(self : Path, i : Int32) -> Double {
  self.values[i]
}

///|
/// Sets an asset value at a path point.
pub fn Path::set_value(self : Path, i : Int32, value : Double) -> Unit {
  self.values[i] = value
}

///|
/// Time at a path point.
pub fn Path::time(self : Path, i : Int32) -> Double {
  self.time_grid[i]
}

///|
/// Time grid for the path.
pub fn Path::time_grid(self : Path) -> @lattice.TimeGrid {
  self.time_grid
}

///|
/// Forward iterator over the path values.
pub fn Path::begin(self : Path) -> Iter[Double] {
  self.values.iter()
}

///|
/// End iterator over the path values.
pub fn Path::end(_self : Path) -> Iter[Double] {
  ([] : Array[Double]).iter()
}

///|
/// Reverse iterator over the path values.
pub fn Path::rbegin(self : Path) -> Iter[Double] {
  self.values.rev_iter()
}

///|
/// Reverse end iterator over the path values.
pub fn Path::rend(_self : Path) -> Iter[Double] {
  ([] : Array[Double]).rev_iter()
}
