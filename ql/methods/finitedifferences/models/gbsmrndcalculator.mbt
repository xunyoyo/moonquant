// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/gbsmrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/gbsmrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 Klaus Spanderen

///|
/// Risk-neutral terminal distribution with strike-dependent Black volatility.
pub struct GBSMRNDCalculator {
  priv process : &FdmBlackScholesProcess
}

///|
pub fn GBSMRNDCalculator::new(process : &FdmBlackScholesProcess) -> Self {
  { process, }
}

///|
/// Evaluates the density at price `strike`.
/// Derived calculators pass themselves as the receiver to dispatch their CDF.
pub fn GBSMRNDCalculator::pdf(
  self : GBSMRNDCalculator,
  strike : Double,
  t : Double,
  receiver~ : &@densities.RiskNeutralDensityCalculator = self,
) -> Double raise {
  let dk = 1.0e-3 * strike
  (
    @densities.RiskNeutralDensityCalculator::cdf(receiver, strike + dk, t) -
    @densities.RiskNeutralDensityCalculator::cdf(receiver, strike - dk, t)
  ) /
  (2.0 * dk)
}

///|
/// Evaluates the cumulative probability at price `strike`.
pub fn GBSMRNDCalculator::cdf(
  self : GBSMRNDCalculator,
  strike : Double,
  t : Double,
) -> Double raise {
  let process = self.process
  let vol_ts = process.black_volatility().get()
  let dk = 1.0e-3 * strike
  let dvol_dk = (
      vol_ts.black_vol_time(t, strike + dk) -
      vol_ts.black_vol_time(t, strike - dk)
    ) /
    (2.0 * dk)
  let risk_free_discount = process
    .risk_free_rate()
    .get()
    .discount_time(t, extrapolate=true)
  let dividend_discount = process
    .dividend_yield()
    .get()
    .discount_time(t, extrapolate=true)
  let spot = FdmBlackScholesProcess::x0(process)
  let forward = spot * dividend_discount / risk_free_discount
  let std_dev = vol_ts.black_variance_time(t, strike, extrapolate=true).sqrt()
  if forward <= strike {
    let calc = @formulas.BlackCalculator::new(
      Call,
      strike,
      forward,
      std_dev,
      discount=risk_free_discount,
    )
    1.0 +
    (calc.strike_sensitivity() + calc.vega(t) * dvol_dk) / risk_free_discount
  } else {
    let calc = @formulas.BlackCalculator::new(
      Put,
      strike,
      forward,
      std_dev,
      discount=risk_free_discount,
    )
    (calc.strike_sensitivity() + calc.vega(t) * dvol_dk) / risk_free_discount
  }
}

///|
/// Returns the price quantile for probability `q`.
/// Derived calculators pass themselves as the receiver to dispatch their CDF.
pub fn GBSMRNDCalculator::invcdf(
  self : GBSMRNDCalculator,
  q : Double,
  t : Double,
  receiver~ : &@densities.RiskNeutralDensityCalculator = self,
) -> Double raise {
  let process = self.process
  let fwd = FdmBlackScholesProcess::x0(process) /
    process.risk_free_rate().get().discount_time(t, extrapolate=true) *
    process.dividend_yield().get().discount_time(t, extrapolate=true)
  let atm_std_dev = process
    .black_volatility()
    .get()
    .black_variance_time(t, fwd, extrapolate=true)
    .sqrt()
  let atm_x = @distributions.InverseCumulativeNormal::standard_value(q)
  let guess = fwd * @math.exp(atm_std_dev * atm_x)

  let mut lower = guess
  while guess / lower < 65535.0 &&
        @densities.RiskNeutralDensityCalculator::cdf(receiver, lower, t) > q {
    lower *= 0.5
  }
  let mut upper = guess
  while upper / guess < 65535.0 &&
        @densities.RiskNeutralDensityCalculator::cdf(receiver, upper, t) < q {
    upper *= 2.0
  }
  if !(guess / lower < 65535.0 && upper / guess < 65535.0) {
    let lower_cdf = @densities.RiskNeutralDensityCalculator::cdf(
      receiver, lower, t,
    )
    let upper_cdf = @densities.RiskNeutralDensityCalculator::cdf(
      receiver, upper, t,
    )
    @base.ql_require(
      false,
      "Could not find an start interval with (\{lower}, \{upper}) -> (\{lower_cdf}, \{upper_cdf})",
    )
  }

  let equation = GbsmInverseCdfEquation::{ calculator: receiver, q, t, }
  @solvers1d.Brent::new().solve_with_bracket(
    equation,
    1.0e-10,
    0.5 * (lower + upper),
    lower,
    upper,
  )
}

///|
priv struct GbsmInverseCdfEquation {
  calculator : &@densities.RiskNeutralDensityCalculator
  q : Double
  t : Double
}

///|
impl @solvers1d.SolverFunction for GbsmInverseCdfEquation with fn value(
  self,
  strike,
) raise {
  @densities.RiskNeutralDensityCalculator::cdf(self.calculator, strike, self.t) -
  self.q
}

///|
impl @solvers1d.SolverFunction for GbsmInverseCdfEquation with fn derivative(
  _self,
  _strike,
) {
  None
}

///|
pub impl @densities.RiskNeutralDensityCalculator for GBSMRNDCalculator with fn pdf(
  self,
  strike,
  t,
) raise {
  self.pdf(strike, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for GBSMRNDCalculator with fn cdf(
  self,
  strike,
  t,
) raise {
  self.cdf(strike, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for GBSMRNDCalculator with fn invcdf(
  self,
  q,
  t,
) raise {
  self.invcdf(q, t)
}
