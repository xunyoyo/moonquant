// Ported from QuantLib v1.44 ql/math/modifiedbessel.hpp.
// Ported from QuantLib v1.44 ql/math/modifiedbessel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen

///|
fn bessel_complex_scale(
  value : @complex.Complex,
  factor : Double,
) -> @complex.Complex {
  value * @complex.Complex::new(factor)
}

///|
fn bessel_complex_divide(
  value : @complex.Complex,
  divisor : Double,
) -> @complex.Complex {
  value / @complex.Complex::new(divisor)
}

///|
fn bessel_complex_power(
  value : @complex.Complex,
  exponent : Double,
) -> @complex.Complex {
  if exponent == 0.0 {
    @complex.Complex::new(1.0)
  } else if value.abs() == 0.0 && exponent > 0.0 {
    @complex.Complex::new(0.0)
  } else {
    @complex.Complex::exp(
      bessel_complex_scale(@complex.Complex::log(value), exponent),
    )
  }
}

///|
fn bessel_i_impl(
  nu : Double,
  x : @complex.Complex,
  weighted : Bool,
  complex_version : Bool,
) -> @complex.Complex raise @base.QlError {
  let nearest_order = @core_math.floor(nu.abs() + 0.5)
  if nu < 0.0 && nu.abs() == nearest_order {
    bessel_i_impl(nearest_order, x, weighted, complex_version)
  } else if x.abs() < 13.0 {
    let alpha = bessel_complex_power(bessel_complex_scale(x, 0.5), nu) /
      @complex.Complex::new(GammaFunction::new().value(1.0 + nu))
    let y = bessel_complex_scale(x * x, 0.25)
    let mut k = 1
    let mut sum = alpha
    let mut term = alpha
    let mut running = true
    while running {
      term = bessel_complex_scale(
        term * y,
        1.0 / (k.to_double() * (k.to_double() + nu)),
      )
      if term.abs() > sum.abs() * @base.QL_EPSILON {
        sum = sum + term
        k += 1
        @base.ql_require(k < 1000, "max iterations exceeded")
      } else {
        running = false
      }
    }
    if weighted {
      sum * @complex.Complex::exp(bessel_complex_scale(x, -1.0))
    } else {
      sum
    }
  } else {
    let mut na_k = 1.0
    let mut sign = 1.0
    let mut da_k = @complex.Complex::new(1.0)
    let mut s1 = @complex.Complex::new(1.0)
    let mut s2 = @complex.Complex::new(1.0)
    for k = 1; k < 30; k = k + 1 {
      sign = -sign
      let odd = 2.0 * k.to_double() - 1.0
      na_k *= 4.0 * nu * nu - odd * odd
      da_k = bessel_complex_scale(da_k * x, 8.0 * k.to_double())
      let a_k = bessel_complex_divide(@complex.Complex::new(na_k), 1.0) / da_k
      s2 = s2 + a_k
      s1 = s1 + bessel_complex_scale(a_k, sign)
    }
    let i = @complex.Complex::new(0.0, imag=1.0)
    let phase = @complex.Complex::exp(bessel_complex_scale(i, nu * @base.M_PI))
    let first_weight = if weighted {
      @complex.Complex::new(1.0)
    } else {
      @complex.Complex::exp(x)
    }
    let second_weight = if weighted {
      @complex.Complex::exp(bessel_complex_scale(x, -2.0))
    } else {
      @complex.Complex::exp(bessel_complex_scale(x, -1.0))
    }
    let leading = bessel_complex_power(
      bessel_complex_scale(x, 2.0 * @base.M_PI),
      -0.5,
    )
    let correction = if complex_version {
      i * phase * second_weight * s2
    } else {
      @complex.Complex::new(0.0)
    }
    leading * (first_weight * s1 + correction)
  }
}

///|
fn bessel_digamma_integer(m : Int32) -> Double {
  let mut sum = -0.57721566490153286060651209008240243
  for j = 1; j < m; j = j + 1 {
    sum += 1.0 / j.to_double()
  }
  sum
}

///|
fn bessel_k_integer_impl(
  n : Int32,
  x : @complex.Complex,
  weighted : Bool,
  complex_version : Bool,
) -> @complex.Complex raise @base.QlError {
  let half = bessel_complex_scale(x, 0.5)
  let y = half * half
  let mut sum1 = @complex.Complex::new(0.0)
  if n > 0 {
    let mut coeff = 1.0
    for j = 1; j < n; j = j + 1 {
      coeff *= j.to_double()
    }
    let mut minus_y = @complex.Complex::new(1.0)
    let mut k_factorial = 1.0
    for k = 0; k < n; k = k + 1 {
      if k > 0 {
        k_factorial *= k.to_double()
        coeff /= (n - k).to_double()
        minus_y = bessel_complex_scale(minus_y * y, -1.0)
      }
      sum1 = sum1 + bessel_complex_scale(minus_y, coeff / k_factorial)
    }
    sum1 = bessel_complex_scale(
      sum1 * bessel_complex_power(half, -n.to_double()),
      0.5,
    )
  }

  let sign = if n % 2 == 0 { -1.0 } else { 1.0 }
  let sum2 = bessel_complex_scale(
    @complex.Complex::log(half) *
    bessel_i_impl(n.to_double(), x, false, complex_version),
    sign,
  )
  let mut sum3 = @complex.Complex::new(0.0)
  let mut y_power = @complex.Complex::new(1.0)
  let mut k_factorial = 1.0
  let mut nk_factorial = 1.0
  for j = 1; j <= n; j = j + 1 {
    nk_factorial *= j.to_double()
  }
  let mut k = 0
  let mut running = true
  while running && k < 1000 {
    if k > 0 {
      k_factorial *= k.to_double()
      nk_factorial *= (n + k).to_double()
      y_power = y_power * y
    }
    let term = bessel_complex_scale(
      y_power,
      (bessel_digamma_integer(k + 1) + bessel_digamma_integer(n + k + 1)) /
      (k_factorial * nk_factorial),
    )
    sum3 = sum3 + term
    if k > 2 && term.abs() <= sum3.abs() * @base.QL_EPSILON {
      running = false
    } else {
      k += 1
    }
  }
  sum3 = bessel_complex_scale(
    sum3 * bessel_complex_power(half, n.to_double()),
    -sign * 0.5,
  )
  let result = sum1 + sum2 + sum3
  if weighted {
    result * @complex.Complex::exp(bessel_complex_scale(x, -1.0))
  } else {
    result
  }
}

///|
fn bessel_k_impl(
  nu : Double,
  x : @complex.Complex,
  weighted : Bool,
  complex_version : Bool,
) -> @complex.Complex raise @base.QlError {
  if x.abs() >= 13.0 {
    let mut na_k = 1.0
    let mut da_k = @complex.Complex::new(1.0)
    let mut sum = @complex.Complex::new(1.0)
    for k = 1; k < 30; k = k + 1 {
      let odd = 2.0 * k.to_double() - 1.0
      na_k *= 4.0 * nu * nu - odd * odd
      da_k = bessel_complex_scale(da_k * x, 8.0 * k.to_double())
      sum = sum + bessel_complex_divide(@complex.Complex::new(na_k), 1.0) / da_k
    }
    let factor = bessel_complex_power(
      @complex.Complex::new(@base.M_PI) / bessel_complex_scale(x, 2.0),
      0.5,
    )
    let weight = if weighted {
      @complex.Complex::exp(bessel_complex_scale(x, -2.0))
    } else {
      @complex.Complex::exp(bessel_complex_scale(x, -1.0))
    }
    factor * weight * sum
  } else {
    let nearest = @core_math.floor(nu.abs() + 0.5)
    if (nu.abs() - nearest).abs() < 1.0e-9 {
      bessel_k_integer_impl(nearest.to_int(), x, weighted, complex_version)
    } else {
      let numerator = bessel_i_impl(-nu, x, weighted, complex_version) -
        bessel_i_impl(nu, x, weighted, complex_version)
      bessel_complex_scale(
        numerator,
        @base.M_PI_2 / @core_math.sin(@base.M_PI * nu),
      )
    }
  }
}

///|
/// Modified Bessel function of the first kind for a nonnegative real argument.
pub fn modified_bessel_function_i(
  nu : Double,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    x >= 0.0,
    "negative argument requires complex version of modifiedBesselFunction",
  )
  bessel_i_impl(nu, @complex.Complex::new(x), false, false).real()
}

///|
pub fn modified_bessel_function_i_complex(
  nu : Double,
  z : @complex.Complex,
) -> @complex.Complex raise @base.QlError {
  if z.imag() == 0.0 && z.real() >= 0.0 {
    @complex.Complex::new(modified_bessel_function_i(nu, z.real()))
  } else {
    bessel_i_impl(nu, z, false, true)
  }
}

///|
pub fn modified_bessel_function_i_exponentially_weighted(
  nu : Double,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    x >= 0.0,
    "negative argument requires complex version of modifiedBesselFunction",
  )
  bessel_i_impl(nu, @complex.Complex::new(x), true, false).real()
}

///|
pub fn modified_bessel_function_i_exponentially_weighted_complex(
  nu : Double,
  z : @complex.Complex,
) -> @complex.Complex raise @base.QlError {
  if z.imag() == 0.0 && z.real() >= 0.0 {
    @complex.Complex::new(
      modified_bessel_function_i_exponentially_weighted(nu, z.real()),
    )
  } else {
    bessel_i_impl(nu, z, true, true)
  }
}

///|
pub fn modified_bessel_function_k(
  nu : Double,
  x : Double,
) -> Double raise @base.QlError {
  bessel_k_impl(nu, @complex.Complex::new(x), false, false).real()
}

///|
pub fn modified_bessel_function_k_complex(
  nu : Double,
  z : @complex.Complex,
) -> @complex.Complex raise @base.QlError {
  if z.imag() == 0.0 && z.real() >= 0.0 {
    @complex.Complex::new(modified_bessel_function_k(nu, z.real()))
  } else {
    bessel_k_impl(nu, z, false, true)
  }
}

///|
pub fn modified_bessel_function_k_exponentially_weighted(
  nu : Double,
  x : Double,
) -> Double raise @base.QlError {
  bessel_k_impl(nu, @complex.Complex::new(x), true, false).real()
}

///|
pub fn modified_bessel_function_k_exponentially_weighted_complex(
  nu : Double,
  z : @complex.Complex,
) -> @complex.Complex raise @base.QlError {
  if z.imag() == 0.0 && z.real() >= 0.0 {
    @complex.Complex::new(
      modified_bessel_function_k_exponentially_weighted(nu, z.real()),
    )
  } else {
    bessel_k_impl(nu, z, true, true)
  }
}
