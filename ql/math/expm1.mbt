// Ported from QuantLib v1.44 ql/math/expm1.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Klaus Spanderen

///|
pub fn expm1(z : @complex.Complex) -> @complex.Complex {
  if z.abs() < 1.0 {
    let exp_1 = @core_math.expm1(z.real())
    let sine_half = @core_math.sin(0.5 * z.imag())
    let cos_1 = -2.0 * sine_half * sine_half
    @complex.Complex::new(
      exp_1 * cos_1 + exp_1 + cos_1,
      imag=@core_math.sin(z.imag()) * @core_math.exp(z.real()),
    )
  } else {
    z.exp() - @complex.Complex::new(1.0)
  }
}

///|
pub fn log1p(z : @complex.Complex) -> @complex.Complex {
  let one_plus_z = z.add_real(1.0)
  if z.real().abs() < 0.5 && z.imag().abs() < 0.5 {
    @complex.Complex::new(
      0.5 *
      @core_math.ln_1p(
        z.real() * z.real() + 2.0 * z.real() + z.imag() * z.imag(),
      ),
      imag=one_plus_z.arg(),
    )
  } else {
    one_plus_z.log()
  }
}
