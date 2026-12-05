///|
test "FFT transforms and inverts a single nonzero sample" {
  let fft = @math.FastFourierTransform::new(2) catch {
    _ => abort("valid FFT order rejected")
  }
  assert_eq(fft.output_size(), 4)
  let input = [
    @complex.Complex::new(1.0),
    @complex.Complex::new(0.0),
    @complex.Complex::new(0.0),
    @complex.Complex::new(0.0),
  ]
  let output = Array::make(4, @complex.Complex::new(0.0))
  fft.transform(input, output) catch {
    _ => abort("FFT transform failed")
  }
  for value in output {
    assert_eq(value.real(), 1.0)
    assert_eq(value.imag(), 0.0)
  }
  let inverse = Array::make(4, @complex.Complex::new(0.0))
  fft.inverse_transform(output, inverse) catch {
    _ => abort("inverse FFT failed")
  }
  assert_eq(inverse[0].real(), 4.0)
  assert_eq(inverse[1].real(), 0.0)
}

///|
test "FFT accepts real-valued input directly" {
  let fft = @math.FastFourierTransform::new(1) catch {
    _ => abort("valid FFT order rejected")
  }
  let output = Array::make(2, @complex.Complex::new(0.0))
  fft.transform([1.0, 2.0], output) catch {
    _ => abort("real-input FFT failed")
  }
  assert_eq(output[0].real(), 3.0)
  assert_eq(output[0].imag(), 0.0)
  assert_eq(output[1].real(), -1.0)
  assert_eq(output[1].imag(), 0.0)
  let inverse = Array::make(2, @complex.Complex::new(0.0))
  fft.inverse_transform([1.0, 2.0], inverse) catch {
    _ => abort("real-input inverse FFT failed")
  }
  assert_eq(inverse[0].real(), 3.0)
  assert_eq(inverse[0].imag(), 0.0)
  assert_eq(inverse[1].real(), -1.0)
  assert_eq(inverse[1].imag(), 0.0)
}
