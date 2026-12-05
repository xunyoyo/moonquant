///|
test "multidimensional Gaussian callbacks receive a point copy" {
  let integral = @integrals.MultiDimGaussianIntegration::new([1], order => {
    @integrals.GaussianQuadrature::new(
      order,
      @integrals.GaussLegendrePolynomial::new(),
    )
  })
  ignore(
    integral.call(point => {
      point[0] = 3.0
      0.0
    }),
  )
  assert_eq(integral.call(point => point[0]), 0.0)
}

///|
test "Gaussian quadrature integrator retains the null accuracy sentinel" {
  let integrator : @integrals.GaussLegendreIntegrator = @integrals.GaussLegendreIntegrator::new(
    6,
  )
  let expected_accuracy : Double = @base.null()
  assert_eq(
    @integrals.Integrator::absolute_accuracy(integrator),
    expected_accuracy,
  )
}
