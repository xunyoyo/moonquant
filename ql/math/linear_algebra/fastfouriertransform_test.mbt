// Ported from QuantLib v1.44 test-suite/fastfouriertransform.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang
// Copyright (C) 2009 Liquidnet Holdings, Inc.

///|
test "fastfouriertransform.cpp::testSimple" {
  let input = [
    @complex.Complex::new(0.0, imag=0.0),
    @complex.Complex::new(1.0, imag=1.0),
    @complex.Complex::new(3.0, imag=3.0),
    @complex.Complex::new(4.0, imag=4.0),
    @complex.Complex::new(4.0, imag=4.0),
    @complex.Complex::new(3.0, imag=3.0),
    @complex.Complex::new(1.0, imag=1.0),
    @complex.Complex::new(0.0, imag=0.0),
  ]
  let fft = @ql_math.FastFourierTransform::new(3) catch {
    _ => abort("valid FFT order rejected")
  }
  let output = Array::make(8, @complex.Complex::new(0.0))
  fft.transform(input, output) catch {
    _ => abort("FFT transform failed")
  }
  let expected = [
    @complex.Complex::new(16.0, imag=16.0),
    @complex.Complex::new(-4.8284, imag=-11.6569),
    @complex.Complex::new(0.0, imag=0.0),
    @complex.Complex::new(-0.3431, imag=0.8284),
    @complex.Complex::new(0.0, imag=0.0),
    @complex.Complex::new(0.8284, imag=-0.3431),
    @complex.Complex::new(0.0, imag=0.0),
    @complex.Complex::new(-11.6569, imag=-4.8284),
  ]
  for i in 0..<8 {
    assert_true((output[i].real() - expected[i].real()).abs() <= 1.0e-2)
    assert_true((output[i].imag() - expected[i].imag()).abs() <= 1.0e-2)
  }
}

///|
test "fastfouriertransform.cpp::testInverse" {
  let input = [1.0, 2.0, 3.0]
  let order = @ql_math.FastFourierTransform::min_order(input.length()) + 1
  let fft = @ql_math.FastFourierTransform::new(order) catch {
    _ => abort("valid FFT order rejected")
  }
  let n_frq = fft.output_size()
  let frequencies = Array::make(n_frq, @complex.Complex::new(0.0))
  let tmp = Array::make(n_frq, 0.0)
  fft.inverse_transform(input, frequencies) catch {
    _ => abort("first inverse FFT failed")
  }
  for i in 0..<n_frq {
    tmp[i] = frequencies[i].norm()
    frequencies[i] = @complex.Complex::new(0.0)
  }
  fft.inverse_transform(tmp, frequencies) catch {
    _ => abort("second inverse FFT failed")
  }

  let calculated_0 = frequencies[0].real() / n_frq.to_double()
  let expected_0 = input[0] * input[0] +
    input[1] * input[1] +
    input[2] * input[2]
  assert_true((calculated_0 - expected_0).abs() <= 1.0e-10)

  let calculated_1 = frequencies[1].real() / n_frq.to_double()
  let expected_1 = input[0] * input[1] + input[1] * input[2]
  assert_true((calculated_1 - expected_1).abs() <= 1.0e-10)

  let calculated_2 = frequencies[2].real() / n_frq.to_double()
  let expected_2 = input[0] * input[2]
  assert_true((calculated_2 - expected_2).abs() <= 1.0e-10)
}

///|
test "fastfouriertransform.cpp::testTrivialOrder" {
  assert_eq(@ql_math.FastFourierTransform::min_order(1), 0)

  let fft = @ql_math.FastFourierTransform::new(0) catch {
    _ => abort("valid zero FFT order rejected")
  }
  assert_eq(fft.output_size(), 1)

  let input = [@complex.Complex::new(2.5, imag=-1.5)]
  let output = Array::make(1, @complex.Complex::new(0.0))
  fft.transform(input, output) catch {
    _ => abort("size-1 FFT transform failed")
  }
  assert_true((output[0].real() - input[0].real()).abs() <= 1.0e-12)
  assert_true((output[0].imag() - input[0].imag()).abs() <= 1.0e-12)
}
