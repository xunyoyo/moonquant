///|
test "Vanna Volga recovers the three input quotes at their strikes" {
  let interpolation = @barrieroption.VannaVolga::new(100.0, 0.95, 0.98, 1.0).interpolate(
    [85.0, 100.0, 115.0],
    [0.23, 0.20, 0.22],
  )
  @testkit.assert_golden(interpolation.call(85.0), 0.23, atol=1.0e-6, rtol=0.0)
  @testkit.assert_golden(interpolation.call(100.0), 0.20, atol=1.0e-6, rtol=0.0)
  @testkit.assert_golden(interpolation.call(115.0), 0.22, atol=1.0e-6, rtol=0.0)
}
