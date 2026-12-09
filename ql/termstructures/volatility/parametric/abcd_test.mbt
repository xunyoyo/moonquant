///|
test "ABCD integrated covariance matches the instantaneous product up to fixing" {
  let model = @parametric.AbcdFunction::new()
  let t = 2.0
  let s = 1.0
  let start = 0.25
  let step = (s - start) / 128.0
  let mut sum = model.covariance(start, t, s) + model.covariance(s, t, s)
  for i in 1..<128 {
    let weight = if i % 2 == 0 { 2.0 } else { 4.0 }
    sum += weight * model.covariance(start + step * i.to_double(), t, s)
  }
  let expected = sum * step / 3.0
  assert_true(
    (model.integrated_covariance(start, 3.0, t, s) - expected).abs() < 1.0e-11,
  )
  assert_true(
    (model.integrated_covariance(start, 3.0, s, t) - expected).abs() < 1.0e-11,
  )
  let squared = @parametric.AbcdSquared::new(
    model.a(),
    model.b(),
    model.c(),
    model.d(),
    t,
    s,
  )
  assert_eq(squared.evaluate(start), model.covariance(start, t, s))
  assert_eq(squared.evaluate(1.5), 0.0)
  assert_eq(model.primitive(1.5, t, s), 0.0)
  assert_eq(model.integrated_covariance(s, 3.0, t, s), 0.0)
  assert_eq(model.integrated_covariance(start, start, t, s), 0.0)
  let reversed = Ok(model.integrated_covariance(3.0, 2.0, t, s)) catch {
    error => Err(error)
  }
  assert_true(reversed is Err(@base.Requirement(_)))
}

///|
test "ABCD volatility annualizes integrated variance and handles zero-length intervals" {
  let model = @parametric.AbcdFunction::new(a=0.0, b=0.0, d=0.25)
  assert_eq(model.maximum_volatility(), 0.25)
  assert_eq(model.short_term_volatility(), 0.25)
  assert_eq(model.long_term_volatility(), 0.25)
  assert_true((model.variance(0.0, 2.0, 3.0) - 0.125).abs() < 1.0e-14)
  assert_true((model.volatility(0.0, 2.0, 3.0) - 0.25).abs() < 1.0e-14)
  assert_eq(model.volatility(2.0, 2.0, 3.0), 0.25)
  assert_eq(model.volatility(4.0, 4.0, 3.0), 0.0)
  assert_eq(@parametric.abcd_black_volatility(0.0, 0.0, 0.0, 0.54, 0.25), 0.25)
  let coefficients = model.derivative_coefficients()
  coefficients[2] = 0.0
  assert_eq(model.derivative_coefficients()[2], model.c())
}
