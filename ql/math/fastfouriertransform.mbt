// Ported from QuantLib v1.44 ql/math/fastfouriertransform.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Based on public domain code by Christopher Diggins.

///|
/// Values that can be supplied as FFT input and represented in the complex output.
pub(open) trait FftInput {
  fn to_complex(Self) -> @complex.Complex
}

///|
pub impl FftInput for Double with fn to_complex(value) {
  @complex.Complex::new(value)
}

///|
pub impl FftInput for @complex.Complex with fn to_complex(value) {
  value
}

///|
/// Radix-2 fast Fourier transform with real or complex input.
pub struct FastFourierTransform {
  priv cosine : Array[Double]
  priv sine : Array[Double]
}

///|
pub fn FastFourierTransform::min_order(input_size : Int32) -> Int32 {
  if input_size <= 1 {
    0
  } else {
    @core_math.ceil(@core_math.ln(input_size.to_double()) / @base.M_LN2).to_int()
  }
}

///|
pub fn FastFourierTransform::new(
  order : Int32,
) -> FastFourierTransform raise @base.QlError {
  @base.ql_require(
    order >= 0 && order < 31,
    "FFT order must be between 0 and 30",
  )
  let cosine = Array::make(order, 0.0)
  let sine = Array::make(order, 0.0)
  if order > 0 {
    let m = 1 << order
    cosine[order - 1] = @core_math.cos(2.0 * @base.M_PI / m.to_double())
    sine[order - 1] = @core_math.sin(2.0 * @base.M_PI / m.to_double())
    for i = order - 1; i > 0; i = i - 1 {
      cosine[i - 1] = cosine[i] * cosine[i] - sine[i] * sine[i]
      sine[i - 1] = 2.0 * sine[i] * cosine[i]
    }
  }
  { cosine, sine, }
}

///|
pub fn FastFourierTransform::output_size(self : FastFourierTransform) -> Int32 {
  1 << self.cosine.length()
}

///|
pub fn[T : FftInput] FastFourierTransform::transform(
  self : FastFourierTransform,
  input : ArrayView[T],
  output : Array[@complex.Complex],
) -> Unit raise @base.QlError {
  self.transform_impl(input, output, false)
}

///|
pub fn[T : FftInput] FastFourierTransform::inverse_transform(
  self : FastFourierTransform,
  input : ArrayView[T],
  output : Array[@complex.Complex],
) -> Unit raise @base.QlError {
  self.transform_impl(input, output, true)
}

///|
fn[T : FftInput] FastFourierTransform::transform_impl(
  self : FastFourierTransform,
  input : ArrayView[T],
  output : Array[@complex.Complex],
  inverse : Bool,
) -> Unit raise @base.QlError {
  let size = self.output_size()
  @base.ql_require(input.length() <= size, "FFT order is too small")
  @base.ql_require(output.length() >= size, "FFT output is too small")
  for i in 0..<input.length() {
    output[bit_reverse(i, self.cosine.length())] = FftInput::to_complex(
      input[i],
    )
  }
  for stage = 1; stage <= self.cosine.length(); stage = stage + 1 {
    let m = 1 << stage
    let wm = @complex.Complex::new(
      self.cosine[stage - 1],
      imag=if inverse { self.sine[stage - 1] } else { -self.sine[stage - 1] },
    )
    let mut w = @complex.Complex::new(1.0)
    for j in 0..<(m / 2) {
      for k = j; k < size; k = k + m {
        let t = w * output[k + m / 2]
        let u = output[k]
        output[k] = u + t
        output[k + m / 2] = u - t
      }
      w = w * wm
    }
  }
}

///|
fn bit_reverse(x : Int32, order : Int32) -> Int32 {
  let mut value = x
  let mut reversed = 0
  for _ in 0..<order {
    reversed = (reversed << 1) | (value & 1)
    value = value >> 1
  }
  reversed
}
