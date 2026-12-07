// Ported from QuantLib v1.44 ql/pricingengines/blackdeltacalculator.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/blackdeltacalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Dimitri Reiswich

///|
/// Black delta calculator for the FX spot, forward, and premium-adjusted conventions.
pub struct BlackDeltaCalculator {
  priv mut delta_type : @quotes.DeltaType
  priv foreign_discount : Double
  priv std_dev : Double
  priv spot : Double
  priv forward : Double
  priv mut phi : Double
  priv forward_exp_pos : Double
  priv forward_exp_neg : Double
}

///|
/// Construct a calculator from spot, domestic and foreign discount factors, and
/// standard deviation (volatility times the square root of time to maturity).
pub fn BlackDeltaCalculator::new(
  option_type : @valuation.OptionType,
  delta_type : @quotes.DeltaType,
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  std_dev : Double,
) -> BlackDeltaCalculator raise @base.QlError {
  let forward = spot * foreign_discount / domestic_discount
  @base.ql_require(
    spot > 0.0,
    "positive spot value required: \{spot} not allowed",
  )
  @base.ql_require(
    domestic_discount > 0.0,
    "positive domestic discount factor required: \{domestic_discount} not allowed",
  )
  @base.ql_require(
    foreign_discount > 0.0,
    "positive foreign discount factor required: \{foreign_discount} not allowed",
  )
  @base.ql_require(
    std_dev >= 0.0,
    "non-negative standard deviation required: \{std_dev} not allowed",
  )
  {
    delta_type,
    foreign_discount,
    std_dev,
    spot,
    forward,
    phi: option_type_sign(option_type),
    forward_exp_pos: forward * @math.exp(0.5 * std_dev * std_dev),
    forward_exp_neg: forward * @math.exp(-0.5 * std_dev * std_dev),
  }
}

///|
fn option_type_sign(option_type : @valuation.OptionType) -> Double {
  match option_type {
    Call => 1.0
    Put => -1.0
  }
}

///|
/// Compute the option delta for a strike under this calculator's delta convention.
pub fn BlackDeltaCalculator::delta_from_strike(
  self : BlackDeltaCalculator,
  strike : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    strike >= 0.0,
    "positive strike value required: \{strike} not allowed",
  )
  match self.delta_type {
    @quotes.Spot => self.phi * self.foreign_discount * self.cum_d1(strike)
    @quotes.Fwd => self.phi * self.cum_d1(strike)
    @quotes.PaSpot =>
      self.phi *
      self.foreign_discount *
      self.cum_d2(strike) *
      strike /
      self.forward
    @quotes.PaFwd => self.phi * self.cum_d2(strike) * strike / self.forward
  }
}

///|
/// Compute the strike corresponding to a delta under this calculator's convention.
pub fn BlackDeltaCalculator::strike_from_delta(
  self : BlackDeltaCalculator,
  delta : Double,
) -> Double raise {
  self.strike_from_delta_for_type(delta, self.delta_type)
}

///|
fn BlackDeltaCalculator::strike_from_delta_for_type(
  self : BlackDeltaCalculator,
  delta : Double,
  delta_type : @quotes.DeltaType,
) -> Double raise {
  @base.ql_require(
    delta * self.phi >= 0.0,
    "Option type and delta are incoherent.",
  )
  match delta_type {
    @quotes.Spot => {
      @base.ql_require(
        delta.abs() <= self.foreign_discount,
        "Spot delta out of range.",
      )
      let inverse = @distributions.InverseCumulativeNormal::new()
      let arg = -self.phi *
        inverse.evaluate(self.phi * delta / self.foreign_discount) *
        self.std_dev +
        0.5 * self.std_dev * self.std_dev
      self.forward * @math.exp(arg)
    }
    @quotes.Fwd => {
      @base.ql_require(delta.abs() <= 1.0, "Forward delta out of range.")
      let inverse = @distributions.InverseCumulativeNormal::new()
      let arg = -self.phi * inverse.evaluate(self.phi * delta) * self.std_dev +
        0.5 * self.std_dev * self.std_dev
      self.forward * @math.exp(arg)
    }
    @quotes.PaSpot | @quotes.PaFwd => {
      // Calls can have two roots. The market convention selects the strike
      // to the right of the maximum of premium-adjusted delta.
      let solver = @solvers1d.Brent::new()
      solver.set_max_evaluations(1000)
      let accuracy = 1.0e-10
      let unadjusted_type = if delta_type == @quotes.PaSpot {
        @quotes.Spot
      } else {
        @quotes.Fwd
      }
      let right_limit = self.strike_from_delta_for_type(delta, unadjusted_type)
      let delta_equation = BlackDeltaPremiumAdjustedSolverClass::new(
        self, delta,
      )
      if self.phi < 0.0 {
        solver.solve_with_bracket(
          delta_equation,
          accuracy,
          right_limit,
          0.0,
          self.spot * 100.0,
        )
      } else {
        let maximum_equation = BlackDeltaPremiumAdjustedMaxStrikeClass::new(
          self,
        )
        let left_limit = solver.solve_with_bracket(
          maximum_equation,
          accuracy,
          right_limit * 0.5,
          0.0,
          right_limit,
        )
        let guess = left_limit + (right_limit - left_limit) * 0.5
        solver.solve_with_bracket(
          delta_equation, accuracy, guess, left_limit, right_limit,
        )
      }
    }
  }
}

///|
/// Return the strike for an ATM convention.
pub fn BlackDeltaCalculator::atm_strike(
  self : BlackDeltaCalculator,
  atm_type : @quotes.AtmType,
) -> Double raise @base.QlError {
  match atm_type {
    @quotes.AtmSpot => self.spot
    @quotes.AtmDeltaNeutral =>
      if self.delta_type == @quotes.Spot || self.delta_type == @quotes.Fwd {
        self.forward_exp_pos
      } else {
        self.forward_exp_neg
      }
    @quotes.AtmFwd => self.forward
    @quotes.AtmGammaMax | @quotes.AtmVegaMax => self.forward_exp_pos
    @quotes.AtmPutCall50 => {
      @base.ql_require(
        self.delta_type == @quotes.Fwd,
        "|PutDelta|=CallDelta=0.50 only possible for forward delta.",
      )
      self.forward_exp_pos
    }
    @quotes.AtmNull => @base.ql_fail("invalid atm type")
  }
}

///|
/// Return the cumulative probability for the option-signed d1 value.
/// QuantLib deprecated this internal method in version 1.40.
pub fn BlackDeltaCalculator::cum_d1(
  self : BlackDeltaCalculator,
  strike : Double,
) -> Double raise @base.QlError {
  let mut positive = 1.0
  let mut negative = 0.0
  if self.std_dev >= @base.QL_EPSILON {
    if strike > 0.0 {
      let d1 = @math.ln(self.forward / strike) / self.std_dev +
        0.5 * self.std_dev
      return @distributions.CumulativeNormalDistribution::new().evaluate(
        self.phi * d1,
      )
    }
  } else if self.forward < strike {
    positive = 0.0
    negative = 1.0
  } else if self.forward == strike {
    let d1 = 0.5 * self.std_dev
    return @distributions.CumulativeNormalDistribution::new().evaluate(
      self.phi * d1,
    )
  }
  if self.phi > 0.0 {
    positive
  } else {
    negative
  }
}

///|
/// Return the standard normal density at d1.
/// QuantLib deprecated this internal method in version 1.40.
pub fn BlackDeltaCalculator::n_d1(
  self : BlackDeltaCalculator,
  strike : Double,
) -> Double raise @base.QlError {
  if self.std_dev >= @base.QL_EPSILON && strike > 0.0 {
    let d1 = @math.ln(self.forward / strike) / self.std_dev + 0.5 * self.std_dev
    @distributions.CumulativeNormalDistribution::new().derivative(d1)
  } else {
    0.0
  }
}

///|
/// Return the cumulative probability for the option-signed d2 value.
/// QuantLib deprecated this internal method in version 1.40.
pub fn BlackDeltaCalculator::cum_d2(
  self : BlackDeltaCalculator,
  strike : Double,
) -> Double raise @base.QlError {
  let mut positive = 1.0
  let mut negative = 0.0
  if self.std_dev >= @base.QL_EPSILON {
    if strike > 0.0 {
      let d2 = @math.ln(self.forward / strike) / self.std_dev -
        0.5 * self.std_dev
      return @distributions.CumulativeNormalDistribution::new().evaluate(
        self.phi * d2,
      )
    }
  } else if self.forward < strike {
    positive = 0.0
    negative = 1.0
  } else if self.forward == strike {
    let d2 = -0.5 * self.std_dev
    return @distributions.CumulativeNormalDistribution::new().evaluate(
      self.phi * d2,
    )
  }
  if self.phi > 0.0 {
    positive
  } else {
    negative
  }
}

///|
/// Return the standard normal density at d2.
/// QuantLib deprecated this internal method in version 1.40.
pub fn BlackDeltaCalculator::n_d2(
  self : BlackDeltaCalculator,
  strike : Double,
) -> Double raise @base.QlError {
  if self.std_dev >= @base.QL_EPSILON && strike > 0.0 {
    let d2 = @math.ln(self.forward / strike) / self.std_dev - 0.5 * self.std_dev
    @distributions.CumulativeNormalDistribution::new().derivative(d2)
  } else {
    0.0
  }
}

///|
/// Change the delta convention used by subsequent calculations.
pub fn BlackDeltaCalculator::set_delta_type(
  self : BlackDeltaCalculator,
  delta_type : @quotes.DeltaType,
) -> Unit {
  self.delta_type = delta_type
}

///|
/// Change the option type used by subsequent calculations.
pub fn BlackDeltaCalculator::set_option_type(
  self : BlackDeltaCalculator,
  option_type : @valuation.OptionType,
) -> Unit {
  self.phi = option_type_sign(option_type)
}

///|
/// Deprecated QuantLib callback for solving a premium-adjusted delta.
pub struct BlackDeltaPremiumAdjustedSolverClass {
  priv calculator : BlackDeltaCalculator
  priv target_delta : Double
}

///|
/// Construct the premium-adjusted delta residual callback.
pub fn BlackDeltaPremiumAdjustedSolverClass::new(
  calculator : BlackDeltaCalculator,
  delta : Double,
) -> BlackDeltaPremiumAdjustedSolverClass {
  { calculator, target_delta: delta, }
}

///|
/// Construct the callback from the market parameters used by QuantLib's C++ constructor.
pub fn BlackDeltaPremiumAdjustedSolverClass::from_market_parameters(
  option_type : @valuation.OptionType,
  delta_type : @quotes.DeltaType,
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  std_dev : Double,
  delta : Double,
) -> BlackDeltaPremiumAdjustedSolverClass raise @base.QlError {
  {
    calculator: BlackDeltaCalculator::new(
      option_type, delta_type, spot, domestic_discount, foreign_discount, std_dev,
    ),
    target_delta: delta,
  }
}

///|
/// Evaluate the premium-adjusted delta residual at a strike.
pub fn BlackDeltaPremiumAdjustedSolverClass::call(
  self : BlackDeltaPremiumAdjustedSolverClass,
  strike : Double,
) -> Double raise @base.QlError {
  self.calculator.delta_from_strike(strike) - self.target_delta
}

///|
pub impl @solvers1d.SolverFunction for BlackDeltaPremiumAdjustedSolverClass with fn value(
  self,
  strike,
) raise {
  self.call(strike)
}

///|
pub impl @solvers1d.SolverFunction for BlackDeltaPremiumAdjustedSolverClass with fn derivative(
  _,
  _,
) {
  None
}

///|
/// Deprecated QuantLib callback for locating the maximum premium-adjusted delta.
pub struct BlackDeltaPremiumAdjustedMaxStrikeClass {
  priv calculator : BlackDeltaCalculator
}

///|
/// Construct the premium-adjusted call maximum equation callback.
pub fn BlackDeltaPremiumAdjustedMaxStrikeClass::new(
  calculator : BlackDeltaCalculator,
) -> BlackDeltaPremiumAdjustedMaxStrikeClass {
  { calculator, }
}

///|
/// Construct the callback from the market parameters used by QuantLib's C++ constructor.
pub fn BlackDeltaPremiumAdjustedMaxStrikeClass::from_market_parameters(
  option_type : @valuation.OptionType,
  delta_type : @quotes.DeltaType,
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  std_dev : Double,
) -> BlackDeltaPremiumAdjustedMaxStrikeClass raise @base.QlError {
  {
    calculator: BlackDeltaCalculator::new(
      option_type, delta_type, spot, domestic_discount, foreign_discount, std_dev,
    ),
  }
}

///|
/// Evaluate the premium-adjusted delta maximum equation at a strike.
pub fn BlackDeltaPremiumAdjustedMaxStrikeClass::call(
  self : BlackDeltaPremiumAdjustedMaxStrikeClass,
  strike : Double,
) -> Double raise @base.QlError {
  self.calculator.cum_d2(strike) * self.calculator.std_dev -
  self.calculator.n_d2(strike)
}

///|
pub impl @solvers1d.SolverFunction for BlackDeltaPremiumAdjustedMaxStrikeClass with fn value(
  self,
  strike,
) raise {
  self.call(strike)
}

///|
pub impl @solvers1d.SolverFunction for BlackDeltaPremiumAdjustedMaxStrikeClass with fn derivative(
  _,
  _,
) {
  None
}
