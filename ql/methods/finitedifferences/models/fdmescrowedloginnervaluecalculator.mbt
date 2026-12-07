// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmescrowedloginnervaluecalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmescrowedloginnervaluecalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
/// Calculates payoff values on an escrowed log-price grid.
pub struct FdmEscrowedLogInnerValueCalculator {
  priv adjustment : EscrowedDividendAdjustment
  priv payoff : &@valuation.Payoff
  priv mesher : &@grid.FdmMesher
  priv direction : Int32
}

///|
pub fn FdmEscrowedLogInnerValueCalculator::new(
  adjustment : EscrowedDividendAdjustment,
  payoff : &@valuation.Payoff,
  mesher : &@grid.FdmMesher,
  direction : Int32,
) -> FdmEscrowedLogInnerValueCalculator {
  { adjustment, payoff, mesher, direction, }
}

///|
pub fn FdmEscrowedLogInnerValueCalculator::innerValue(
  self : FdmEscrowedLogInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  time : Double,
) -> Double raise {
  let log_spot = @grid.FdmMesher::location(self.mesher, iter, self.direction)
  let spot = @math.exp(log_spot) - self.adjustment.dividend_adjustment(time)
  @valuation.Payoff::evaluate(self.payoff, spot)
}

///|
pub fn FdmEscrowedLogInnerValueCalculator::avgInnerValue(
  self : FdmEscrowedLogInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  time : Double,
  receiver~ : &FdmInnerValueCalculator = self,
) -> Double raise {
  FdmInnerValueCalculator::innerValue(receiver, iter, time)
}

///|
pub impl FdmInnerValueCalculator for FdmEscrowedLogInnerValueCalculator with fn innerValue(
  self,
  iter,
  time,
) {
  self.innerValue(iter, time)
}

///|
pub impl FdmInnerValueCalculator for FdmEscrowedLogInnerValueCalculator with fn avgInnerValue(
  self,
  iter,
  time,
) {
  self.avgInnerValue(iter, time, receiver=self)
}
