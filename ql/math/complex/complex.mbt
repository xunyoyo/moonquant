// moonquant infrastructure, no QuantLib source. See M0001.

///|
#derive(Eq)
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
  @core_math.atan2(self.imag, self.real)
}

///|
pub impl Show for Complex with fn to_string(self) {
  "(\{self.real},\{self.imag})"
}

///|
pub impl Neg for Complex with fn neg(self) {
  { real: -self.real, imag: -self.imag, }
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
  let self_scale = max_double(self.real.abs(), self.imag.abs())
  let other_scale = max_double(other.real.abs(), other.imag.abs())
  if self_scale == 0.0 || other_scale == 0.0 {
    {
      real: self.real * other.real - self.imag * other.imag,
      imag: self.real * other.imag + self.imag * other.real,
    }
  } else {
    let ar = self.real / self_scale
    let ai = self.imag / self_scale
    let br = other.real / other_scale
    let bi = other.imag / other_scale
    let real_part = ar * br - ai * bi
    let imag_part = ar * bi + ai * br
    {
      real: scaled_product(real_part, self_scale, other_scale),
      imag: scaled_product(imag_part, self_scale, other_scale),
    }
  }
}

///|
pub impl Div for Complex with fn div(self, other) {
  let denominator_scale = max_double(other.real.abs(), other.imag.abs())
  let numerator_scale = max_double(self.real.abs(), self.imag.abs())
  let c = other.real / denominator_scale
  let d = other.imag / denominator_scale
  let a = if numerator_scale == 0.0 {
    self.real
  } else {
    self.real / numerator_scale
  }
  let b = if numerator_scale == 0.0 {
    self.imag
  } else {
    self.imag / numerator_scale
  }
  let quotient = if c.abs() >= d.abs() {
    let ratio = d / c
    let divisor = c + d * ratio
    { real: (a + b * ratio) / divisor, imag: (b - a * ratio) / divisor, }
  } else {
    let ratio = c / d
    let divisor = d + c * ratio
    { real: (a * ratio + b) / divisor, imag: (b * ratio - a) / divisor, }
  }
  {
    real: restore_quotient_scale(
      quotient.real,
      numerator_scale,
      denominator_scale,
    ),
    imag: restore_quotient_scale(
      quotient.imag,
      numerator_scale,
      denominator_scale,
    ),
  }
}

///|
fn restore_quotient_scale(
  value : Double,
  numerator_scale : Double,
  denominator_scale : Double,
) -> Double {
  if denominator_scale >= 1.0 {
    value * (numerator_scale / denominator_scale)
  } else {
    value * numerator_scale / denominator_scale
  }
}

///|
fn scaled_product(
  value : Double,
  first_scale : Double,
  second_scale : Double,
) -> Double {
  let small_scale = min_double(first_scale, second_scale)
  let large_scale = max_double(first_scale, second_scale)
  if small_scale < 1.0 && value != 0.0 && value * small_scale == 0.0 {
    value * large_scale * small_scale
  } else {
    value * small_scale * large_scale
  }
}

///|
fn max_double(left : Double, right : Double) -> Double {
  if left >= right {
    left
  } else {
    right
  }
}
