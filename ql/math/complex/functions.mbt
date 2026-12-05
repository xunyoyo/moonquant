// moonquant infrastructure, no QuantLib source. See M0001.

///|
pub fn Complex::conj(self : Complex) -> Complex {
  { real: self.real, imag: -self.imag, }
}

///|
pub fn Complex::norm(self : Complex) -> Double {
  self.real * self.real + self.imag * self.imag
}

///|
pub fn Complex::polar(rho : Double, theta~ : Double = 0.0) -> Complex {
  { real: rho * @core_math.cos(theta), imag: rho * @core_math.sin(theta), }
}

///|
pub fn Complex::add_real(self : Complex, value : Double) -> Complex {
  { real: self.real + value, imag: self.imag, }
}

///|
pub fn Complex::sub_real(self : Complex, value : Double) -> Complex {
  { real: self.real - value, imag: self.imag, }
}

///|
pub fn Complex::mul_real(self : Complex, value : Double) -> Complex {
  { real: self.real * value, imag: self.imag * value, }
}

///|
pub fn Complex::div_real(self : Complex, value : Double) -> Complex {
  { real: self.real / value, imag: self.imag / value, }
}

///|
pub fn Complex::real_sub(value : Double, self : Complex) -> Complex {
  { real: value - self.real, imag: -self.imag, }
}

///|
pub fn Complex::real_div(value : Double, self : Complex) -> Complex {
  Complex::new(value) / self
}

///|
pub fn Complex::exp(self : Complex) -> Complex {
  let scale = @core_math.exp(self.real)
  {
    real: scale * @core_math.cos(self.imag),
    imag: scale * @core_math.sin(self.imag),
  }
}

///|
pub fn Complex::log(self : Complex) -> Complex {
  let scale = max_double(self.real.abs(), self.imag.abs())
  let small = min_double(self.real.abs(), self.imag.abs())
  let log_magnitude = if scale == 0.0 {
    @core_math.ln(0.0)
  } else {
    let ratio = small / scale
    @core_math.ln(scale) + 0.5 * @core_math.ln_1p(ratio * ratio)
  }
  { real: log_magnitude, imag: self.arg(), }
}

///|
fn min_double(left : Double, right : Double) -> Double {
  if left <= right {
    left
  } else {
    right
  }
}

///|
pub fn Complex::log10(self : Complex) -> Complex {
  let value = self.log()
  {
    real: value.real / 2.302585092994046,
    imag: value.imag / 2.302585092994046,
  }
}

///|
pub fn Complex::sqrt(self : Complex) -> Complex {
  if self.real == 0.0 && self.imag == 0.0 {
    { real: self.real.abs(), imag: self.imag, }
  } else if self.imag == 0.0 && self.real < 0.0 {
    let root = (-self.real).sqrt()
    if @core_math.atan2(self.imag, -1.0) < 0.0 {
      { real: 0.0, imag: -root, }
    } else {
      { real: 0.0, imag: root, }
    }
  } else {
    let radius = self.abs()
    if self.real >= 0.0 {
      let real_part = (radius * 0.5 + self.real * 0.5).sqrt()
      let imag_part = self.imag / (2.0 * real_part)
      { real: real_part, imag: imag_part, }
    } else {
      let imag_magnitude = (radius * 0.5 - self.real * 0.5).sqrt()
      let real_part = self.imag.abs() / (2.0 * imag_magnitude)
      let imag_part = if self.imag < 0.0 {
        -imag_magnitude
      } else {
        imag_magnitude
      }
      { real: real_part, imag: imag_part, }
    }
  }
}

///|
pub fn Complex::pow(self : Complex, exponent : Complex) -> Complex {
  (exponent * self.log()).exp()
}

///|
pub fn Complex::pow_real(self : Complex, exponent : Double) -> Complex {
  (Complex::new(exponent) * self.log()).exp()
}

///|
pub fn Complex::sin(self : Complex) -> Complex {
  {
    real: @core_math.sin(self.real) * @core_math.cosh(self.imag),
    imag: @core_math.cos(self.real) * @core_math.sinh(self.imag),
  }
}

///|
pub fn Complex::cos(self : Complex) -> Complex {
  {
    real: @core_math.cos(self.real) * @core_math.cosh(self.imag),
    imag: -@core_math.sin(self.real) * @core_math.sinh(self.imag),
  }
}

///|
pub fn Complex::tan(self : Complex) -> Complex {
  let twice_real = 2.0 * self.real
  let twice_imag_abs = 2.0 * self.imag.abs()
  let decay = @core_math.exp(-twice_imag_abs)
  let one_minus_decay = -@core_math.expm1(-twice_imag_abs)
  let denominator = one_minus_decay * one_minus_decay +
    4.0 * decay * @core_math.cos(self.real) * @core_math.cos(self.real)
  let real_part = 2.0 * @core_math.sin(twice_real) * decay / denominator
  let imag_magnitude = -@core_math.expm1(-2.0 * twice_imag_abs) / denominator
  let imag_part = if self.imag < 0.0 { -imag_magnitude } else { imag_magnitude }
  { real: real_part, imag: imag_part, }
}

///|
pub fn Complex::sinh(self : Complex) -> Complex {
  {
    real: @core_math.sinh(self.real) * @core_math.cos(self.imag),
    imag: @core_math.cosh(self.real) * @core_math.sin(self.imag),
  }
}

///|
pub fn Complex::cosh(self : Complex) -> Complex {
  {
    real: @core_math.cosh(self.real) * @core_math.cos(self.imag),
    imag: @core_math.sinh(self.real) * @core_math.sin(self.imag),
  }
}

///|
pub fn Complex::tanh(self : Complex) -> Complex {
  let twice_real_abs = 2.0 * self.real.abs()
  let twice_imag = 2.0 * self.imag
  let decay = @core_math.exp(-twice_real_abs)
  let one_minus_decay = -@core_math.expm1(-twice_real_abs)
  let denominator = one_minus_decay * one_minus_decay +
    4.0 * decay * @core_math.cos(self.imag) * @core_math.cos(self.imag)
  let real_magnitude = -@core_math.expm1(-2.0 * twice_real_abs) / denominator
  let real_part = if self.real < 0.0 { -real_magnitude } else { real_magnitude }
  let imag_part = 2.0 * @core_math.sin(twice_imag) * decay / denominator
  { real: real_part, imag: imag_part, }
}
