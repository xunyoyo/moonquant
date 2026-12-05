///|
test "Quadratic evaluates and returns real or fallback roots" {
  let polynomial = @math.Quadratic::new(1.0, -3.0, 2.0)
  assert_eq(polynomial.evaluate(2.0), 0.0)
  assert_eq(polynomial.turning_point(), 1.5)
  let root1 = Ref(0.0)
  let root2 = Ref(0.0)
  let real_roots = polynomial.roots(root1, root2)
  assert_true(real_roots)
  assert_eq(root1.val, 1.0)
  assert_eq(root2.val, 2.0)
  let no_real_roots = @math.Quadratic::new(1.0, 0.0, 1.0)
  let has_real_roots = no_real_roots.roots(root1, root2)
  assert_true(!has_real_roots)
  assert_eq(root1.val, 0.0)
  assert_eq(root2.val, 0.0)
}
