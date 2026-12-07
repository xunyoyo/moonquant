///|
test "MultiPath owns independent copies of inserted paths" {
  let grid = @lattice.TimeGrid::new(1.0, 1)
  let values = @linear_algebra.QlArray::new(2, fill=100.0)
  let source = Path::new(grid, values~)
  let paths = MultiPath::from_paths([source, source])

  paths.at(0).set_front(105.0)
  assert_eq(paths.at(0).front(), 105.0)
  assert_eq(paths.at(1).front(), 100.0)
  assert_eq(source.front(), 100.0)
}

///|
test "MultiPath slot assignment copies the assigned path" {
  let grid = @lattice.TimeGrid::new(1.0, 1)
  let source = Path::new(grid)
  let paths = MultiPath::new(2, grid)
  paths[0] = source
  paths[1] = source

  paths.at(0).set_front(105.0)
  assert_eq(paths.at(1).front(), 0.0)
  assert_eq(source.front(), 0.0)
}

///|
test "MultiPath has an empty default constructor" {
  assert_eq(MultiPath::empty().asset_number(), 0)
}
