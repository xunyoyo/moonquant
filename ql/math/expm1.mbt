// Ported from QuantLib v1.44 ql/math/expm1.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Klaus Spanderen

///|
/// Value type corresponding to C++ std::complex<double>.
pub struct Complex {
  priv real : Double
  priv imag : Double
}

///|
pub fn Complex::new(real : Double, imag~ : Double = 0.0) -> Complex {
  { real, imag, }
}

///|
pub fn Complex::real(self : Complex) -> Double {
  self.real
}

///|
pub fn Complex::imag(self : Complex) -> Double {
  self.imag
}

///|
pub fn Complex::abs(self : Complex) -> Double {
  @core_math.hypot(self.real, self.imag)
}

///|
pub fn Complex::arg(self : Complex) -> Double {
  if self.real > 0.0 {
    @core_math.atan2(self.imag, self.real)
  } else if self.real < 0.0 && self.imag >= 0.0 {
    @core_math.atan2(self.imag, self.real)
  } else if self.real < 0.0 {
    @core_math.atan2(self.imag, self.real)
  } else if self.imag > 0.0 {
    @base.M_PI_2
  } else if self.imag < 0.0 {
    -@base.M_PI_2
  } else {
    0.0
  }
}

///|
pub impl Add for Complex with fn add(self, other) {
  { real: self.real + other.real, imag: self.imag + other.imag, }
}

///|
pub impl Sub for Complex with fn sub(self, other) {
  { real: self.real - other.real, imag: self.imag - other.imag, }
}

///|
pub impl Mul for Complex with fn mul(self, other) {
  {
    real: self.real * other.real - self.imag * other.imag,
    imag: self.real * other.imag + self.imag * other.real,
  }
}

///|
pub impl Div for Complex with fn div(self, other) {
  let denominator = other.real * other.real + other.imag * other.imag
  {
    real: (self.real * other.real + self.imag * other.imag) / denominator,
    imag: (self.imag * other.real - self.real * other.imag) / denominator,
  }
}

///|
pub fn expm1(z : Complex) -> Complex {
  if z.abs() < 1.0 {
    let exp_1 = @core_math.expm1(z.real)
    let sine_half = @core_math.sin(0.5 * z.imag)
    let cos_1 = -2.0 * sine_half * sine_half
    {
      real: exp_1 * cos_1 + exp_1 + cos_1,
      imag: @core_math.sin(z.imag) * @core_math.exp(z.real),
    }
  } else {
    Complex::exp(z) - Complex::new(1.0)
  }
}

///|
pub fn log1p(z : Complex) -> Complex {
  let one_plus_z = add_real(z, 1.0)
  if z.real.abs() < 0.5 && z.imag.abs() < 0.5 {
    {
      real: 0.5 *
      @core_math.ln_1p(z.real * z.real + 2.0 * z.real + z.imag * z.imag),
      imag: one_plus_z.arg(),
    }
  } else {
    Complex::log(one_plus_z)
  }
}

///|
fn add_real(z : Complex, value : Double) -> Complex {
  { real: value + z.real, imag: z.imag, }
}

///|
pub fn Complex::exp(z : Complex) -> Complex {
  let scale = @core_math.exp(z.real)
  {
    real: scale * @core_math.cos(z.imag),
    imag: scale * @core_math.sin(z.imag),
  }
}

///|
pub fn Complex::log(z : Complex) -> Complex {
  { real: @core_math.ln(z.abs()), imag: z.arg(), }
}
