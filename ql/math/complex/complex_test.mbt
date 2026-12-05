// moonquant infrastructure, no QuantLib source. See M0001.

///|
fn assert_complex(actual : Complex, real : Double, imag : Double) -> Unit raise {
  @testkit.assert_golden(actual.real(), real, atol=0.0, rtol=1.0e-15)
  @testkit.assert_golden(actual.imag(), imag, atol=0.0, rtol=1.0e-15)
}

///|
test "Complex construction, accessors, formatting, and basic operators" {
  let z = Complex::new(1.0, imag=2.0)
  assert_true(z == Complex::new(1.0, imag=2.0))
  assert_false(z == Complex::new(1.0, imag=3.0))
  assert_eq(z.real(), 1.0)
  assert_eq(z.imag(), 2.0)
  inspect(Show::to_string(z), content="(1,2)")
  @testkit.assert_golden(z.abs(), 2.23606797749979, atol=0.0, rtol=1.0e-15)
  @testkit.assert_golden(z.arg(), 1.1071487177940904, atol=0.0, rtol=1.0e-15)
  // Python: cmath.phase(1 + 2j)
  assert_complex(-z, -1.0, -2.0)
  assert_complex(z + Complex::new(3.0, imag=-1.0), 4.0, 1.0)
  assert_complex(z - Complex::new(3.0, imag=-1.0), -2.0, 3.0)
  assert_complex(z * Complex::new(3.0, imag=-1.0), 5.0, 5.0)
  // Python: (1 + 2j) / (3 - 4j)
  assert_complex(z / Complex::new(3.0, imag=-4.0), -0.2, 0.4)
}

///|
test "Complex polar, conjugate, norm, and real arithmetic" {
  let z = Complex::new(1.0, imag=2.0)
  assert_complex(z.conj(), 1.0, -2.0)
  assert_eq(z.norm(), 5.0)
  // Python: cmath.rect(2.0, 0.7)
  assert_complex(
    Complex::polar(2.0, theta=0.7),
    1.529684374568977,
    1.288435374475382,
  )
  assert_complex(z.add_real(3.0), 4.0, 2.0)
  assert_complex(z.sub_real(3.0), -2.0, 2.0)
  assert_complex(z.mul_real(3.0), 3.0, 6.0)
  assert_complex(z.div_real(2.0), 0.5, 1.0)
  assert_complex(Complex::real_sub(3.0, z), 2.0, -2.0)
  // Python: 3.0 / (1 + 2j)
  assert_complex(Complex::real_div(3.0, z), 0.6, -1.2)
}

///|
test "Complex elementary functions match cmath" {
  let z = Complex::new(1.0, imag=2.0)
  // Python: cmath.exp(1 + 2j)
  assert_complex(z.exp(), -1.1312043837568135, 2.4717266720048188)
  // Python: cmath.log(1 + 2j)
  assert_complex(z.log(), 0.8047189562170503, 1.1071487177940904)
  // Python: cmath.log10(1 + 2j)
  assert_complex(z.log10(), 0.3494850021680094, 0.480828578784234)
  // Python: cmath.sqrt(1 + 2j)
  assert_complex(z.sqrt(), 1.272019649514069, 0.7861513777574233)
  // Python: (1 + 2j) ** (2 + 1j)
  assert_complex(
    z.pow(Complex::new(2.0, imag=1.0)),
    -1.6401010184280038,
    0.202050398556709,
  )
  // Python: (1 + 2j) ** 2.5
  assert_complex(z.pow_real(2.5), -6.960664459571901, 2.7296244647840084)
  // Python: cmath.sin(1 + 2j)
  assert_complex(z.sin(), 3.165778513216168, 1.959601041421606)
  // Python: cmath.cos(1 + 2j)
  assert_complex(z.cos(), 2.0327230070196656, -3.0518977991517997)
  // Python: cmath.tan(1 + 2j)
  assert_complex(z.tan(), 0.0338128260798967, 1.0147936161466333)
  // Python: cmath.tan(1.5707963167948966 + 0j)
  assert_complex(Complex::new(1.5707963167948966).tan(), 99999999.9954237, 0.0)
  // Python: cmath.sinh(1 + 2j)
  assert_complex(z.sinh(), -0.4890562590412937, 1.4031192506220405)
  // Python: cmath.cosh(1 + 2j)
  assert_complex(z.cosh(), -0.64214812471552, 1.0686074213827783)
  // Python: cmath.tanh(1 + 2j)
  assert_complex(z.tanh(), 1.16673625724092, -0.24345820118572534)
  // Python: cmath.tanh(0 + 1.5707963167948966j)
  assert_complex(
    Complex::new(0.0, imag=1.5707963167948966).tanh(),
    0.0,
    99999999.9954237,
  )
}

///|
test "Complex branch cuts preserve signed zero" {
  let positive_zero_root = Complex::new(0.0, imag=0.0).sqrt()
  let negative_zero_root = Complex::new(0.0, imag=-0.0).sqrt()
  assert_eq(positive_zero_root.real(), 0.0)
  assert_eq(positive_zero_root.imag(), 0.0)
  assert_eq(negative_zero_root.real(), 0.0)
  assert_eq(negative_zero_root.imag(), 0.0)
  // Python: cmath.sqrt(complex(0.0, 0.0))
  assert_eq(
    @core_math.atan2(positive_zero_root.imag(), -1.0),
    3.141592653589793,
  )
  // Python: cmath.sqrt(complex(0.0, -0.0))
  assert_eq(
    @core_math.atan2(negative_zero_root.imag(), -1.0),
    -3.141592653589793,
  )
  let upper = Complex::new(-1.0, imag=1.0e-15)
  let lower = Complex::new(-1.0, imag=-1.0e-15)
  // Python: cmath.log(-1.0 + 1.0e-15j)
  assert_complex(upper.log(), 5.0e-31, 3.1415926535897922)
  // Python: cmath.log(-1.0 - 1.0e-15j)
  assert_complex(lower.log(), 5.0e-31, -3.1415926535897922)
  // Python: cmath.sqrt(-4.0 + 1.0e-15j)
  assert_complex(Complex::new(-4.0, imag=1.0e-15).sqrt(), 2.5e-16, 2.0)
  // Python: cmath.sqrt(-4.0 - 1.0e-15j)
  assert_complex(Complex::new(-4.0, imag=-1.0e-15).sqrt(), 2.5e-16, -2.0)
  let negative_zero_root = Complex::new(-4.0, imag=-0.0).sqrt()
  assert_eq(negative_zero_root.real(), 0.0)
  assert_eq(negative_zero_root.imag(), -2.0)
  // Python: cmath.sqrt(complex(-4.0, -0.0))
  // Python: cmath.phase(complex(-1.0, -0.0))
  @testkit.assert_golden(
    Complex::new(-1.0, imag=-0.0).arg(),
    -3.141592653589793,
    atol=0.0,
    rtol=1.0e-15,
  )
}

///|
test "Complex magnitude and division avoid large intermediate overflow" {
  @testkit.assert_golden(
    Complex::new(1.0e300, imag=1.0e300).abs(),
    1.4142135623730952e300,
    atol=0.0,
    rtol=1.0e-15,
  )
  assert_complex(
    Complex::new(1.0e300, imag=1.0e300) / Complex::new(1.0e300, imag=1.0e300),
    1.0,
    0.0,
  )
  // Python: (1.0e308 + 0j) / (0.5 + 0.5j)
  assert_complex(
    Complex::new(1.0e308) / Complex::new(0.5, imag=0.5),
    1.0e308,
    -1.0e308,
  )
}
