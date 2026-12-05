///|
test "Peizer-Pratt method 2 callable wrapper matches the free function" {
  let inversion = @distributions.PeizerPrattMethod2Inversion::new()
  assert_eq(
    inversion.call(1.25, 101UL),
    @distributions.peizer_pratt_method2_inversion(1.25, 101UL),
  )
}
