// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmblackscholesmultistrikemesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmblackscholesmultistrikemesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Log-price mesher spanning the distribution of a Black-Scholes process.
pub struct FdmBlackScholesMultiStrikeMesher {
  priv base_ : @grid.Fdm1dMesherBase
}

///|
/// Black-Scholes process inputs used by the multi-strike mesher.
pub(open) trait FdmBlackScholesProcess {
  fn x0(Self) -> Double raise @base.QlError
  fn dividend_yield(Self) -> @observe.Handle[&@yield.YieldTermStructure]
  fn risk_free_rate(Self) -> @observe.Handle[&@yield.YieldTermStructure]
  fn black_volatility(Self) -> @observe.Handle[&@equityfx.BlackVolTermStructure]
}

///|
pub impl FdmBlackScholesProcess for @equity.GeneralizedBlackScholesProcess with fn x0(
  self,
) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self)
}

///|
pub impl FdmBlackScholesProcess for @equity.GeneralizedBlackScholesProcess with fn dividend_yield(
  self,
) {
  self.dividend_yield()
}

///|
pub impl FdmBlackScholesProcess for @equity.GeneralizedBlackScholesProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl FdmBlackScholesProcess for @equity.GeneralizedBlackScholesProcess with fn black_volatility(
  self,
) {
  self.black_volatility()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesMertonProcess with fn x0(
  self,
) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self)
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesMertonProcess with fn dividend_yield(
  self,
) {
  self.dividend_yield()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesMertonProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesMertonProcess with fn black_volatility(
  self,
) {
  self.black_volatility()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesProcess with fn x0(self) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self)
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesProcess with fn dividend_yield(
  self,
) {
  self.dividend_yield()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackScholesProcess with fn black_volatility(
  self,
) {
  self.black_volatility()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackProcess with fn x0(self) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self)
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackProcess with fn dividend_yield(
  self,
) {
  self.dividend_yield()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl FdmBlackScholesProcess for @equity.BlackProcess with fn black_volatility(
  self,
) {
  self.black_volatility()
}

///|
pub impl FdmBlackScholesProcess for @equity.GarmanKohlagenProcess with fn x0(
  self,
) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self)
}

///|
pub impl FdmBlackScholesProcess for @equity.GarmanKohlagenProcess with fn dividend_yield(
  self,
) {
  self.dividend_yield()
}

///|
pub impl FdmBlackScholesProcess for @equity.GarmanKohlagenProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl FdmBlackScholesProcess for @equity.GarmanKohlagenProcess with fn black_volatility(
  self,
) {
  self.black_volatility()
}

///|
/// Creates a log-price grid covering the supplied strike range.
pub fn[P : FdmBlackScholesProcess] FdmBlackScholesMultiStrikeMesher::new(
  size : Int32,
  process : P,
  maturity : Double,
  strikes : Array[Double],
  eps~ : Double = 0.0001,
  scale_factor~ : Double = 1.5,
  c_point~ : (Double, Double) = (@base.null(), @base.null()),
) -> FdmBlackScholesMultiStrikeMesher raise {
  let spot = FdmBlackScholesProcess::x0(process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")

  let dividend_discount = @yield.YieldTermStructure::discount_time(
    FdmBlackScholesProcess::dividend_yield(process).get(),
    maturity,
  )
  let risk_free_discount = @yield.YieldTermStructure::discount_time(
    FdmBlackScholesProcess::risk_free_rate(process).get(),
    maturity,
  )
  let discount_ratio = dividend_discount / risk_free_discount

  let mut min_strike = strikes[0]
  let mut max_strike = strikes[0]
  for i in 1..<strikes.length() {
    if strikes[i] < min_strike {
      min_strike = strikes[i]
    }
    if strikes[i] > max_strike {
      max_strike = strikes[i]
    }
  }

  let forward_min = spot * spot / max_strike * discount_ratio
  let forward_max = spot * spot / min_strike * discount_ratio
  @base.ql_require(forward_min > 0.0, "negative forward given")

  let inverse_epsilon = @distributions.InverseCumulativeNormal::standard_value(
    1.0 - eps,
  )
  let sigma_sqrt_t_min = @equityfx.BlackVolTermStructure::black_vol_time(
      FdmBlackScholesProcess::black_volatility(process).get(),
      maturity,
      min_strike,
    ) *
    maturity.sqrt()
  let sigma_sqrt_t_max = @equityfx.BlackVolTermStructure::black_vol_time(
      FdmBlackScholesProcess::black_volatility(process).get(),
      maturity,
      max_strike,
    ) *
    maturity.sqrt()

  let x_min_candidate = 0.8 * @math.ln(0.8 * spot * spot / max_strike)
  let x_min_probability = @math.ln(forward_min) -
    sigma_sqrt_t_min * inverse_epsilon * scale_factor -
    sigma_sqrt_t_min * sigma_sqrt_t_min / 2.0
  let x_min = if x_min_candidate < x_min_probability {
    x_min_candidate
  } else {
    x_min_probability
  }
  let x_max_candidate = 1.2 * @math.ln(0.8 * spot * spot / min_strike)
  let x_max_probability = @math.ln(forward_max) +
    sigma_sqrt_t_max * inverse_epsilon * scale_factor -
    sigma_sqrt_t_max * sigma_sqrt_t_max / 2.0
  let x_max = if x_max_candidate > x_max_probability {
    x_max_candidate
  } else {
    x_max_probability
  }

  let base = @grid.Fdm1dMesherBase::new(size)
  if !@base.is_null(c_point.0) &&
    @math.ln(c_point.0) >= x_min &&
    @math.ln(c_point.0) <= x_max {
    let helper = @grid.Concentrating1dMesher::new(
      x_min,
      x_max,
      size,
      c_point=@math.ln(c_point.0),
      density=c_point.1,
    )
    for i in 0..<size {
      base.set_location(i, @grid.Fdm1dMesher::location(helper, i))
      base.set_dplus(i, @grid.Fdm1dMesher::dplus(helper, i))
      base.set_dminus(i, @grid.Fdm1dMesher::dminus(helper, i))
    }
  } else {
    let helper = @grid.Uniform1dMesher::new(x_min, x_max, size)
    for i in 0..<size {
      base.set_location(i, @grid.Fdm1dMesher::location(helper, i))
      base.set_dplus(i, @grid.Fdm1dMesher::dplus(helper, i))
      base.set_dminus(i, @grid.Fdm1dMesher::dminus(helper, i))
    }
  }
  { base_: base, }
}

///|
pub impl @grid.Fdm1dMesher for FdmBlackScholesMultiStrikeMesher with fn base(
  self,
) {
  self.base_
}

///|
pub extend FdmBlackScholesMultiStrikeMesher with @grid.Fdm1dMesher::{
  size,
  dplus,
  dminus,
  location,
  locations,
}
