// Ported from QuantLib v1.44 ql/methods/montecarlo/multipath.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// A collection of paths, one for each asset.
pub struct MultiPath {
  priv paths : Array[Path]
}

///|
/// Creates an empty multipath, corresponding to the default C++ constructor.
pub impl Default for MultiPath with fn default() {
  { paths: [], }
}

///|
/// Creates an empty multipath, corresponding to the default C++ constructor.
pub fn MultiPath::empty() -> MultiPath {
  Default::default()
}

///|
fn MultiPath::copy_path(path : Path) -> Path {
  { time_grid: path.time_grid, values: path.values.copy(), }
}

///|
/// Creates one path on the supplied time grid for each asset.
pub fn MultiPath::new(
  asset_count : Int32,
  time_grid : @lattice.TimeGrid,
) -> MultiPath raise @base.QlError {
  @base.ql_require(asset_count > 0, "number of asset must be positive")
  let first_path = Path::new(time_grid)
  let paths = Array::make(asset_count, first_path)
  for i in 1..<asset_count {
    paths[i] = Path::new(time_grid)
  }
  { paths, }
}

///|
/// Creates a multipath from an existing collection of paths.
pub fn MultiPath::from_paths(paths : Array[Path]) -> MultiPath {
  { paths: paths.map(path => MultiPath::copy_path(path)), }
}

///|
pub fn MultiPath::asset_number(self : MultiPath) -> Int32 {
  self.paths.length()
}

///|
pub fn MultiPath::path_size(self : MultiPath) -> Int32 {
  self.paths[0].length()
}

///|
/// Returns a path by index, raising on an invalid index.
pub fn MultiPath::at(
  self : MultiPath,
  index : Int32,
) -> Path raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.paths.length(),
    "index out of range",
  )
  self.paths[index]
}

///|
/// Returns a path through indexing syntax.
#alias("_[_]")
pub fn MultiPath::get(self : MultiPath, index : Int32) -> Path {
  self.paths[index]
}

///|
/// Replaces the path at the supplied index.
#alias("_[_]=_")
pub fn MultiPath::set(self : MultiPath, index : Int32, path : Path) -> Unit {
  self.paths[index] = MultiPath::copy_path(path)
}
