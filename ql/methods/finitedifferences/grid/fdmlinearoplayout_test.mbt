// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearoplayout.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
test "fdm linear operator layout boundary mapping" {
  let layout = FdmLinearOpLayout::new([3, 2])
  assert_eq(layout.dim(), [3, 2])
  assert_eq(layout.spacing(), [1, 3])
  assert_eq(layout.size(), 6)
  assert_eq(layout.index([2, 1]), 5)

  let point = FdmLinearOpIterator::with_state([3, 2], [0, 1], 3)
  assert_eq(layout.neighbourhood(point, 0, -1), 4)
  assert_eq(layout.neighbourhood(point, 0, -2), 5)
  assert_eq(layout.neighbourhood_2d(point, 0, 1, 1, -1), 1)

  let upper = FdmLinearOpIterator::with_state([3, 2], [2, 1], 5)
  assert_eq(layout.neighbourhood(upper, 0, 1), 4)
  assert_eq(layout.iter_neighbourhood(upper, 1, -1).index(), 2)
}

///|
test "fdm linear operator iterator traverses first dimension fastest" {
  let layout = FdmLinearOpLayout::new([3, 2])
  let iterator = layout.begin()
  let end = layout.end()
  let expected = [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1]]
  for i in 0..<layout.size() {
    assert_true(iterator != end)
    assert_eq(iterator.index(), i)
    assert_eq(iterator.coordinates(), expected[i])
    iterator.next()
  }
  assert_eq(iterator.index(), end.index())
  assert_true(iterator.coordinates() != end.coordinates())
  assert_true(iterator == end)
  assert_false(iterator != end)
}
