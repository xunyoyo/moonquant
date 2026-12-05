// Ported from QuantLib v1.44 ql/math/distributions/chisquaredistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/chisquaredistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2007 Klaus Spanderen

///|
/// Cumulative distribution for a central chi-square random variable.
pub struct CumulativeChiSquareDistribution {
  priv df : Double
}

///|
pub fn CumulativeChiSquareDistribution::new(
  df : Double,
) -> CumulativeChiSquareDistribution {
  { df, }
}

///|
pub fn CumulativeChiSquareDistribution::evaluate(
  self : CumulativeChiSquareDistribution,
  x : Double,
) -> Double raise @base.QlError {
  CumulativeGammaDistribution::new(0.5 * self.df).evaluate(0.5 * x)
}

///|
/// Cumulative distribution for a non-central chi-square random variable.
pub struct NonCentralCumulativeChiSquareDistribution {
  priv df : Double
  priv ncp : Double
}

///|
pub fn NonCentralCumulativeChiSquareDistribution::new(
  df : Double,
  ncp : Double,
) -> NonCentralCumulativeChiSquareDistribution {
  { df, ncp, }
}

///|
pub fn NonCentralCumulativeChiSquareDistribution::evaluate(
  self : NonCentralCumulativeChiSquareDistribution,
  x : Double,
) -> Double raise @base.QlError {
  if x <= 0.0 {
    return 0.0
  }

  let errmax = 1.0e-12
  let itrmax = 10000
  let lam = 0.5 * self.ncp
  let mut u = @core_math.exp(-lam)
  let mut v = u
  let x2 = 0.5 * x
  let f2 = 0.5 * self.df
  let mut f_x_2n = self.df - x
  let mut t = if f2 * @base.QL_EPSILON > 0.125 &&
    (x2 - f2).abs() < @base.QL_EPSILON.sqrt() * f2 {
    @core_math.exp((1.0 - 0.0) * (2.0 - 0.0 / (f2 + 1.0))) /
    (2.0 * @base.M_PI * (f2 + 1.0)).sqrt()
  } else {
    @core_math.exp(
      f2 * @core_math.ln(x2) - x2 - GammaFunction::new().log_value(f2 + 1.0),
    )
  }

  let mut ans = v * t
  let mut flag = false
  let mut n = 1
  let mut f_2n = self.df + 2.0
  f_x_2n += 2.0
  let mut bound = 0.0
  let mut done = false

  while !done {
    if f_x_2n > 0.0 {
      flag = true
      bound = t * x / f_x_2n
      if bound <= errmax || n > itrmax {
        done = true
      }
    }

    if !done {
      u *= lam / n.to_double()
      v += u
      t *= x / f_2n
      ans += v * t
      n += 1
      f_2n += 2.0
      f_x_2n += 2.0
      if !flag && n <= itrmax {
        continue
      }
    }

    bound = t * x / f_x_2n
    if bound <= errmax || n > itrmax {
      done = true
    }
  }

  if bound > errmax {
    @base.ql_fail("didn't converge")
  }
  ans
}

///|
/// Sankaran approximation to a non-central chi-square cumulative distribution.
pub struct NonCentralCumulativeChiSquareSankaranApprox {
  priv df : Double
  priv ncp : Double
}

///|
pub fn NonCentralCumulativeChiSquareSankaranApprox::new(
  df : Double,
  ncp : Double,
) -> NonCentralCumulativeChiSquareSankaranApprox {
  { df, ncp, }
}

///|
pub fn NonCentralCumulativeChiSquareSankaranApprox::evaluate(
  self : NonCentralCumulativeChiSquareSankaranApprox,
  x : Double,
) -> Double raise @base.QlError {
  let df_ncp = self.df + self.ncp
  let df_3ncp = self.df + 3.0 * self.ncp
  let df_2ncp = self.df + 2.0 * self.ncp
  let h = 1.0 - 2.0 * df_ncp * df_3ncp / (3.0 * df_2ncp * df_2ncp)
  let p = df_2ncp / (df_ncp * df_ncp)
  let m = (h - 1.0) * (1.0 - 3.0 * h)
  let u = (
      @core_math.pow(x / df_ncp, h) -
      (1.0 + h * p * (h - 1.0 - 0.5 * (2.0 - h) * m * p))
    ) /
    (h * (2.0 * p).sqrt() * (1.0 + 0.5 * m * p))
  CumulativeNormalDistribution::new().evaluate(u)
}

///|
/// Inverse cumulative distribution for a non-central chi-square random variable.
pub struct InverseNonCentralCumulativeChiSquareDistribution {
  priv non_central_dist : NonCentralCumulativeChiSquareDistribution
  priv guess : Double
  priv max_evaluations : Int32
  priv accuracy : Double
}

///|
pub fn InverseNonCentralCumulativeChiSquareDistribution::new(
  df : Double,
  ncp : Double,
  max_evaluations~ : Int32 = 10,
  accuracy~ : Double = 1.0e-8,
) -> InverseNonCentralCumulativeChiSquareDistribution {
  {
    non_central_dist: NonCentralCumulativeChiSquareDistribution::new(df, ncp),
    guess: df + ncp,
    max_evaluations,
    accuracy,
  }
}

///|
pub fn InverseNonCentralCumulativeChiSquareDistribution::evaluate(
  self : InverseNonCentralCumulativeChiSquareDistribution,
  x : Double,
) -> Double raise {
  let mut upper = self.guess
  let mut evaluations = self.max_evaluations
  while self.non_central_dist.evaluate(upper) < x && evaluations > 0 {
    upper *= 2.0
    evaluations -= 1
  }

  let equation = NonCentralChiSquareInverseEquation::{
    distribution: self.non_central_dist,
    probability: x,
  }
  let function : &@solvers1d.SolverFunction = equation
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(evaluations)
  solver.solve_with_bracket(
    function,
    self.accuracy,
    0.75 * upper,
    if evaluations == self.max_evaluations {
      0.0
    } else {
      0.5 * upper
    },
    upper,
  )
}

///|
priv struct NonCentralChiSquareInverseEquation {
  distribution : NonCentralCumulativeChiSquareDistribution
  probability : Double
}

///|
impl @solvers1d.SolverFunction for NonCentralChiSquareInverseEquation with fn value(
  self,
  y,
) {
  self.distribution.evaluate(y) - self.probability
}

///|
impl @solvers1d.SolverFunction for NonCentralChiSquareInverseEquation with fn derivative(
  _,
  _,
) {
  None
}
