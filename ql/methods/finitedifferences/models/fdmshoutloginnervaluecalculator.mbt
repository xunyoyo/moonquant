// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmshoutloginnervaluecalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmshoutloginnervaluecalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
/// Calculates the value of a shout option on an escrowed log-price grid.
pub struct FdmShoutLogInnerValueCalculator {
  priv volatility : @observe.Handle[&@equityfx.BlackVolTermStructure]
  priv adjustment : EscrowedDividendAdjustment
  priv maturity : Double
  priv payoff : @instruments.PlainVanillaPayoff
  priv mesher : &@grid.FdmMesher
  priv direction : Int32
}

///|
pub fn FdmShoutLogInnerValueCalculator::new(
  volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  adjustment : EscrowedDividendAdjustment,
  maturity : Double,
  payoff : @instruments.PlainVanillaPayoff,
  mesher : &@grid.FdmMesher,
  direction : Int32,
) -> FdmShoutLogInnerValueCalculator {
  { volatility, adjustment, maturity, payoff, mesher, direction, }
}

///|
pub fn FdmShoutLogInnerValueCalculator::innerValue(
  self : FdmShoutLogInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  time : Double,
) -> Double raise {
  let spot_grid = @math.exp(
    @grid.FdmMesher::location(self.mesher, iter, self.direction),
  )
  let dividend_curve = self.adjustment.dividend_yield().get()
  let risk_free_curve = self.adjustment.risk_free_rate().get()
  let dividend_factor = dividend_curve.discount_time(self.maturity) /
    dividend_curve.discount_time(time)
  let risk_free_factor = risk_free_curve.discount_time(self.maturity) /
    risk_free_curve.discount_time(time)
  let forward = spot_grid * dividend_factor / risk_free_factor
  let standard_deviation = @equityfx.BlackVolTermStructure::black_forward_vol_time(
      self.volatility.get(),
      time,
      self.maturity,
      spot_grid,
    ) *
    (self.maturity - time).sqrt()
  let discount = risk_free_curve.discount_time(self.maturity) /
    risk_free_curve.discount_time(time)
  let npv = @formulas.black_formula(
    @instruments.TypePayoff::option_type(self.payoff),
    spot_grid,
    forward,
    standard_deviation,
    discount~,
    displacement=0.0,
  )
  let spot = spot_grid - self.adjustment.dividend_adjustment(time)
  let strike = @instruments.StrikedTypePayoff::strike(self.payoff)
  let intrinsic = match @instruments.TypePayoff::option_type(self.payoff) {
    @valuation.OptionType::Call => spot - strike
    @valuation.OptionType::Put => strike - spot
  }
  let value = npv + intrinsic * discount
  if value > 0.0 {
    value
  } else {
    0.0
  }
}

///|
pub fn FdmShoutLogInnerValueCalculator::avgInnerValue(
  self : FdmShoutLogInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  time : Double,
  receiver~ : &FdmInnerValueCalculator = self,
) -> Double raise {
  FdmInnerValueCalculator::innerValue(receiver, iter, time)
}

///|
pub impl FdmInnerValueCalculator for FdmShoutLogInnerValueCalculator with fn innerValue(
  self,
  iter,
  time,
) {
  self.innerValue(iter, time)
}

///|
pub impl FdmInnerValueCalculator for FdmShoutLogInnerValueCalculator with fn avgInnerValue(
  self,
  iter,
  time,
) {
  self.avgInnerValue(iter, time, receiver=self)
}
