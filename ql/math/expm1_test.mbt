///|
test "complex expm1 and log1p preserve small values" {
  let z = @complex.Complex::new(1.0e-10, imag=2.0e-10)
  let expm1_z = @math.expm1(z)
  @testkit.assert_golden(expm1_z.real(), z.real(), atol=1.0e-20, rtol=1.0e-9)
  @testkit.assert_golden(expm1_z.imag(), z.imag(), atol=1.0e-20, rtol=1.0e-9)
  let log1p_z = @math.log1p(z)
  @testkit.assert_golden(log1p_z.real(), z.real(), atol=1.0e-20, rtol=1.0e-9)
  @testkit.assert_golden(log1p_z.imag(), z.imag(), atol=1.0e-20, rtol=1.0e-9)
}

///|
test "complex log1p preserves the negative-zero branch side" {
  let result = @math.log1p(@complex.Complex::new(-2.0, imag=-0.0))
  assert_eq(result.real(), 0.0)
  assert_eq(result.imag(), -@base.M_PI)
}
