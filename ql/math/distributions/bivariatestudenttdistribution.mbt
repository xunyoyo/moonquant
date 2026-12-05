// Ported from QuantLib v1.44 ql/math/distributions/bivariatestudenttdistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/bivariatestudenttdistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Michal Kaut

///|
/// Cumulative distribution for a bivariate Student t random variable.
/// Implemented following Dunnett and Sobel (1954).
pub struct BivariateCumulativeStudentDistribution {
  priv n : @base.Natural
  priv rho : Double
}

///|
fn sign(value : Double) -> Double {
  if value == 0.0 {
    0.0
  } else if value < 0.0 {
    -1.0
  } else {
    1.0
  }
}

///|
// atan2 uses the C++ source's argument order and returns [0, 2*pi].
fn student_arctan(x : Double, y : Double) -> Double {
  let result = @core_math.atan2(x, y)
  if result >= 0.0 {
    result
  } else {
    result + 2.0 * @base.M_PI
  }
}

///|
fn student_f_x(m : Double, h : Double, k : Double, rho : Double) -> Double {
  let uncorrelated = 1.0 - rho * rho
  let difference = h - rho * k
  let squared_difference = difference * difference
  let denominator = squared_difference + uncorrelated * (m + k * k)
  if denominator < 1.0e-8 {
    0.0
  } else {
    squared_difference / denominator
  }
}

///|
fn student_p_n(
  h : Double,
  k : Double,
  n : @base.Natural,
  rho : Double,
) -> Double {
  let uncorrelated = 1.0 - rho * rho
  let degrees = n.to_double()
  let divisor = 4.0 * (degrees * @base.M_PI).sqrt()
  let x_hk = student_f_x(degrees, h, k, rho)
  let x_kh = student_f_x(degrees, k, h, rho)
  let divisor_h = 1.0 + h * h / degrees
  let divisor_k = 1.0 + k * k / degrees
  let sign_hk = sign(h - rho * k)
  let sign_kh = sign(k - rho * h)

  if n % 2U == 0U {
    let mut result = student_arctan(uncorrelated.sqrt(), -rho) / @base.M_TWOPI

    let mut dg_multiplier = 2.0 * (1.0 - x_hk)
    let mut gj_multiplier = sign_hk * 2.0 / @base.M_PI
    let mut f_j = (@base.M_PI / divisor_k).sqrt()
    let mut g_j = 1.0 +
      gj_multiplier * student_arctan(x_hk.sqrt(), (1.0 - x_hk).sqrt())
    let mut sum = f_j * g_j
    if n >= 4U {
      f_j *= 0.5 / divisor_k
      let mut dg_j = gj_multiplier * (x_hk * (1.0 - x_hk)).sqrt()
      g_j += dg_j
      sum += f_j * g_j
      for j = 3U; j <= n / 2U; j = j + 1U {
        let j_real = j.to_double()
        f_j *= (j_real - 1.5) / (j_real - 1.0) / divisor_k
        dg_j *= (j_real - 2.0) / (2.0 * j_real - 3.0) * dg_multiplier
        g_j += dg_j
        sum += f_j * g_j
      }
    }
    result += k / divisor * sum

    dg_multiplier = 2.0 * (1.0 - x_kh)
    gj_multiplier = sign_kh * 2.0 / @base.M_PI
    f_j = (@base.M_PI / divisor_h).sqrt()
    g_j = 1.0 + gj_multiplier * student_arctan(x_kh.sqrt(), (1.0 - x_kh).sqrt())
    sum = f_j * g_j
    if n >= 4U {
      f_j *= 0.5 / divisor_h
      let mut dg_j = gj_multiplier * (x_kh * (1.0 - x_kh)).sqrt()
      g_j += dg_j
      sum += f_j * g_j
      for j = 3U; j <= n / 2U; j = j + 1U {
        let j_real = j.to_double()
        f_j *= (j_real - 1.5) / (j_real - 1.0) / divisor_h
        dg_j *= (j_real - 2.0) / (2.0 * j_real - 3.0) * dg_multiplier
        g_j += dg_j
        sum += f_j * g_j
      }
    }
    result += h / divisor * sum
    result
  } else {
    let hk = h * k
    let hkcn = hk + rho * degrees
    let sqrt_expression = (h * h -
    2.0 * rho * hk +
    k * k +
    degrees * uncorrelated).sqrt()
    let mut result = student_arctan(
        degrees.sqrt() * (-(h + k) * hkcn - (hk - degrees) * sqrt_expression),
        (hk - degrees) * hkcn - degrees * (h + k) * sqrt_expression,
      ) /
      @base.M_TWOPI

    if n > 1U {
      let mut multiplier = (1.0 - x_hk) / 2.0
      let mut f_j = 2.0 / @base.M_PI.sqrt() / divisor_k
      let mut dg_j = sign_hk * x_hk.sqrt()
      let mut g_j = 1.0 + dg_j
      let mut sum = f_j * g_j
      for j = 2U; j <= (n - 1U) / 2U; j = j + 1U {
        let j_real = j.to_double()
        f_j *= (j_real - 1.0) / (j_real - 0.5) / divisor_k
        dg_j *= (2.0 * j_real - 3.0) / (j_real - 1.0) * multiplier
        g_j += dg_j
        sum += f_j * g_j
      }
      result += k / divisor * sum

      multiplier = (1.0 - x_kh) / 2.0
      f_j = 2.0 / @base.M_PI.sqrt() / divisor_h
      dg_j = sign_kh * x_kh.sqrt()
      g_j = 1.0 + dg_j
      sum = f_j * g_j
      for j = 2U; j <= (n - 1U) / 2U; j = j + 1U {
        let j_real = j.to_double()
        f_j *= (j_real - 1.0) / (j_real - 0.5) / divisor_h
        dg_j *= (2.0 * j_real - 3.0) / (j_real - 1.0) * multiplier
        g_j += dg_j
        sum += f_j * g_j
      }
      result += h / divisor * sum
    }
    result
  }
}

///|
pub fn BivariateCumulativeStudentDistribution::new(
  n : @base.Natural,
  rho : Double,
) -> BivariateCumulativeStudentDistribution raise @base.QlError {
  @base.ql_require(n > 0U, "degrees of freedom must be positive")
  @base.ql_require(
    rho >= -1.0 && rho <= 1.0,
    "rho must be in [-1, 1] (\{rho} not allowed)",
  )
  { n, rho, }
}

///|
/// Evaluate the bivariate Student t cumulative distribution at (x, y).
pub fn BivariateCumulativeStudentDistribution::evaluate(
  self : BivariateCumulativeStudentDistribution,
  x : Double,
  y : Double,
) -> Double {
  student_p_n(x, y, self.n, self.rho)
}
