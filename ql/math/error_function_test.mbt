///|
let python_error_function_cases : ReadOnlyArray[(Double, Double, Double)] = [
  (0.0, 0.0, 1.0),
  (0.5, 0.5204998778130465, 0.4795001221869535),
  (-1.0, -0.8427007929497149, 1.842700792949715),
  (2.0, 0.9953222650189527, 0.004677734981047265),
  (6.0, 1.0, 2.1519736712498916e-17),
  (20.0, 1.0, 5.3958656116079005e-176),
]

///|
test "error functions agree with Python references across their regions" {
  for (input, erf, erfc) in python_error_function_cases {
    @testkit.assert_golden(@math.erf(input), erf, atol=0.0, rtol=1.0e-14)
    @testkit.assert_golden(@math.erfc(input), erfc, atol=0.0, rtol=1.0e-14)
  }
}

///|
test "ErrorFunction agrees with Python erf references" {
  let error_function = @math.ErrorFunction::new()
  for (input, erf, _) in python_error_function_cases {
    @testkit.assert_golden(
      error_function.evaluate(input),
      erf,
      atol=0.0,
      rtol=1.0e-14,
    )
  }
}
