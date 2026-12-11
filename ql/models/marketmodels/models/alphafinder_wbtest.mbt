// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphafinder.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
priv struct AlphaFinderTestForm {
  mut alpha : Double
}

///|
impl AlphaForm for AlphaFinderTestForm with fn call(self, step) {
  if step == 0 {
    1.0
  } else {
    1.0 + self.alpha
  }
}

///|
impl AlphaForm for AlphaFinderTestForm with fn set_alpha(self, alpha) {
  self.alpha = alpha
}

///|
test "alpha finder rejects a NaN turning point during homogeneity search" {
  let finder = AlphaFinder::new(AlphaFinderTestForm::{ alpha: 0.0, })
  let alpha = @ref.Ref::new(2.0)
  let a = @ref.Ref::new(3.0)
  let b = @ref.Ref::new(4.0)
  let vols = [5.0, 6.0]
  assert_false(
    finder.solveWithMaxHomogeneity(
      0.0,
      0,
      [0.1],
      [0.0, 0.1],
      [0.0],
      1.0,
      1.0,
      0.01,
      0.001,
      1.0,
      -1.0,
      4,
      alpha,
      a,
      b,
      vols,
    ),
  )
  assert_eq(alpha.val, 2.0)
  assert_eq(a.val, 3.0)
  assert_eq(b.val, 4.0)
  assert_eq(vols, [5.0, 6.0])
}

///|
test "alpha finder updates each bisection bracket before checking tolerance" {
  let finder = AlphaFinder::new(AlphaFinderTestForm::{ alpha: 0.0, })
  let alpha = @ref.Ref::new(-1.0)
  assert_true(
    finder.solve(
      0.001,
      1,
      [1.0, 1.0],
      [1.0, 1.0, 1.0],
      [1.0, 0.0],
      1.0,
      1.0,
      1.5002,
      0.001,
      0.002,
      0.0,
      4,
      alpha,
      @ref.Ref::new(0.0),
      @ref.Ref::new(0.0),
      [0.0, 0.0, 0.0],
    ),
  )
  assert_eq(alpha.val, 0.00025)

  // The midpoint is infeasible on both brackets. Shrink the upper bound
  // for the highest search and the lower bound for the lowest search.
  assert_eq(find_highest_ok(finder, 0.0, 0.001, 0.001), 0.00025)
  finder.initialize(
    1,
    [1.0, 1.0],
    [1.0, 1.0, 1.0],
    [0.0, 1.0],
    1.0,
    1.0,
    1.49965,
  )
  assert_eq(find_lowest_ok(finder, 0.0, 0.001, 0.002), 0.00075)
}

///|
test "alpha finder multiplies accumulated terms by grouped weights" {
  let finder = AlphaFinder::new(AlphaFinderTestForm::{ alpha: 0.0, })
  let target = 0.1 * 0.1 * (0.9 * 0.9)
  let alpha = @ref.Ref::new(-1.0)
  assert_true(
    finder.solve(
      0.0,
      0,
      [0.1],
      [0.2, 0.2],
      [0.0],
      0.9,
      1.0,
      target,
      0.001,
      1.0,
      -1.0,
      4,
      alpha,
      @ref.Ref::new(0.0),
      @ref.Ref::new(0.0),
      [0.0, 0.0],
    ),
  )
  assert_eq(alpha.val, 0.0)

  finder.initialize(0, [0.1], [0.1, 0.1], [0.5], 0.9, 0.9, target)
  assert_eq(
    finder.compute_linear_part(0.0),
    0.1 * 0.1 * 0.5 * (2.0 * 0.9 * 0.9),
  )
  assert_eq(finder.compute_quadratic_part(0.0), target)
}
