// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/squarerootprocessrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/squarerootprocessrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Risk-neutral terminal density of a square-root process.
pub struct SquareRootProcessRNDCalculator {
  priv v0 : Double
  priv kappa : Double
  priv theta : Double
  priv d : Double
  priv df : Double
}

///|
pub fn SquareRootProcessRNDCalculator::new(
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
) -> SquareRootProcessRNDCalculator {
  let d = 4.0 * kappa / (sigma * sigma)
  { v0, kappa, theta, d, df: d * theta, }
}

///|
fn SquareRootProcessRNDCalculator::transition_parameters(
  self : SquareRootProcessRNDCalculator,
  t : Double,
) -> (Double, Double) {
  let e = @math.exp(-self.kappa * t)
  let k = self.d / (1.0 - e)
  (k, k * self.v0 * e)
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn pdf(
  self,
  v,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_pdf(self.df, ncp, v * k) * k
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn cdf(
  self,
  v,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_cdf(self.df, ncp, v * k)
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn invcdf(
  self,
  q,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_quantile(self.df, ncp, q) / k
}

///|
pub extend SquareRootProcessRNDCalculator with RiskNeutralDensityCalculator::{
  pdf,
  cdf,
  invcdf,
}

///|
// Adapted from the Boost.Math headers gamma.hpp, lanczos.hpp,
// lgamma_small.hpp, and rational.hpp.
// Copyright John Maddock 2006–2007, 2013–2020.
// Copyright Paul A. Bristow 2007, 2013–2014.
// Copyright Nikhar Agrawal 2013–2014.
// Copyright Christopher Kormanyos 2013–2014, 2020, 2024.
// Copyright Matt Borland 2024.
// Distributed under the Boost Software License, Version 1.0.

fn boost_lgamma_polynomial(
  coefficients : ArrayView[Double],
  x : Double,
  reciprocal~ : Bool,
) -> Double {
  let count = coefficients.length()
  let mut result = coefficients[if reciprocal { 0 } else { count - 1 }]
  for i in 1..<count {
    let index = if reciprocal { i } else { count - 1 - i }
    result = result * x + coefficients[index]
  }
  result
}

///|
fn boost_lgamma_rational(
  numerator : ArrayView[Double],
  denominator : ArrayView[Double],
  z : Double,
) -> Double {
  let reciprocal = z > 1.0
  let x = if reciprocal { 1.0 / z } else { z }
  boost_lgamma_polynomial(numerator, x, reciprocal~) /
  boost_lgamma_polynomial(denominator, x, reciprocal~)
}

///|
// Boost dispatches double precision to the 64-bit coefficient tables.
fn boost_lgamma_small(z : Double) -> Double {
  let mut z = z
  let mut zm1 = z - 1.0
  let mut zm2 = z - 2.0
  if zm1 == 0.0 || zm2 == 0.0 {
    return 0.0
  }
  let mut result = 0.0
  if z > 2.0 {
    while z >= 3.0 {
      z -= 1.0
      result += @math.ln(z)
    }
    zm2 = z - 2.0
    let ratio = boost_lgamma_rational(
      [
        -0.180355685678449379109e-1, 0.25126649619989678683e-1, 0.494103151567532234274e-1,
        0.172491608709613993966e-1, -0.259453563205438108893e-3, -0.541009869215204396339e-3,
        -0.324588649825948492091e-4,
      ],
      [
        0.1e1, 0.196202987197795200688e1, 0.148019669424231326694e1, 0.541391432071720958364e0,
        0.988504251128010129477e-1, 0.82130967464889339326e-2, 0.224936291922115757597e-3,
        -0.223352763208617092964e-6,
      ],
      zm2,
    )
    let prefix = zm2 * (z + 1.0)
    return result + (prefix * 0.158963680267333984375 + prefix * ratio)
  }
  if z < 1.0 {
    result = -@math.ln(z)
    zm2 = zm1
    zm1 = z
    z += 1.0
  }
  let prefix = zm1 * zm2
  if z <= 1.5 {
    let ratio = boost_lgamma_rational(
      [
        0.490622454069039543534e-1, -0.969117530159521214579e-1, -0.414983358359495381969e0,
        -0.406567124211938417342e0, -0.158413586390692192217e0, -0.240149820648571559892e-1,
        -0.100346687696279557415e-2,
      ],
      [
        0.1e1, 0.302349829846463038743e1, 0.348739585360723852576e1, 0.191415588274426679201e1,
        0.507137738614363510846e0, 0.577039722690451849648e-1, 0.195768102601107189171e-2,
      ],
      zm1,
    )
    result + (prefix * 0.52815341949462890625 + prefix * ratio)
  } else {
    let ratio = boost_lgamma_rational(
      [
        -0.292329721830270012337e-1, 0.144216267757192309184e0, -0.142440390738631274135e0,
        0.542809694055053558157e-1, -0.850535976868336437746e-2, 0.431171342679297331241e-3,
      ],
      [
        0.1e1, -0.150169356054485044494e1, 0.846973248876495016101e0, -0.220095151814995745555e0,
        0.25582797155975869989e-1, -0.100666795539143372762e-2, -0.827193521891290553639e-6,
      ],
      -zm2,
    )
    result + (prefix * 0.452017307281494140625 + prefix * ratio)
  }
}

///|
fn boost_lgamma_lanczos_sum(z : Double, scaled~ : Bool) -> Double {
  let numerator : ArrayView[Double] = if scaled {
    [
      56906521.91347156388090791033559122686859, 103794043.1163445451906271053616070238554,
      86363131.28813859145546927288977868422342, 43338889.32467613834773723740590533316085,
      14605578.08768506808414169982791359218571, 3481712.15498064590882071018964774556468,
      601859.6171681098786670226533699352302507, 75999.29304014542649875303443598909137092,
      6955.999602515376140356310115515198987526, 449.9445569063168119446858607650988409623,
      19.51992788247617482847860966235652136208, 0.5098416655656676188125178644804694509993,
      0.006061842346248906525783753964555936883222,
    ]
  } else {
    [
      23531376880.41075968857200767445163675473, 42919803642.64909876895789904700198885093,
      35711959237.35566804944018545154716670596, 17921034426.03720969991975575445893111267,
      6039542586.35202800506429164430729792107, 1439720407.311721673663223072794912393972,
      248874557.8620541565114603864132294232163, 31426415.58540019438061423162831820536287,
      2876370.628935372441225409051620849613599, 186056.2653952234950402949897160456992822,
      8071.672002365816210638002902272250613822, 210.8242777515793458725097339207133627117,
      2.506628274631000270164908177133837338626,
    ]
  }
  boost_lgamma_rational(
    numerator,
    [
      0.0, 39916800.0, 120543840.0, 150917976.0, 105258076.0, 45995730.0, 13339535.0,
      2637558.0, 357423.0, 32670.0, 1925.0, 66.0, 1.0,
    ],
    z,
  )
}

///|
fn boost_lgamma(z : Double) -> Double raise @base.QlError {
  @base.ql_require(z > 0.0, "positive argument required")
  if z < @base.QL_EPSILON.sqrt() {
    return if 4.0 * z < @base.QL_EPSILON {
      -@math.ln(z)
    } else {
      @math.ln(1.0 / z - 0.577215664901532860606512090082402431)
    }
  }
  if z < 0.5 {
    // Reflection for positive arguments below one half.
    let angle = @base.M_PI * z
    return -@math.ln(z) -
      @math.ln(@math.sin(angle) / angle) -
      boost_lgamma(1.0 - z)
  }
  if z < 15.0 {
    return boost_lgamma_small(z)
  }
  let shifted = z + 6.024680040776729583740234375 - 0.5
  if z < 100.0 {
    // Boost takes the logarithm of gamma in this range.
    if z == z.floor() {
      let mut factorial = 1.0
      for i in 2..<z.to_int() {
        factorial *= i.to_double()
      }
      return @math.ln(factorial)
    }
    let sum = boost_lgamma_lanczos_sum(z, scaled=false)
    return @math.ln(sum * (@math.pow(shifted, z - 0.5) / @math.exp(shifted)))
  }
  let result = (@math.ln(shifted) - 1.0) * (z - 0.5)
  if result * @base.QL_EPSILON < 20.0 {
    result + @math.ln(boost_lgamma_lanczos_sum(z, scaled=true))
  } else {
    result
  }
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_pdf(
  self : SquareRootProcessRNDCalculator,
  v : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @math.pow(beta, alpha) *
  @math.pow(v, alpha - 1.0) *
  @math.exp(-beta * v - boost_lgamma(alpha))
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_cdf(
  self : SquareRootProcessRNDCalculator,
  v : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @distributions.incomplete_gamma_function(alpha, beta * v)
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_invcdf(
  self : SquareRootProcessRNDCalculator,
  q : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @distributions.gamma_p_inv(alpha, q) / beta
}
