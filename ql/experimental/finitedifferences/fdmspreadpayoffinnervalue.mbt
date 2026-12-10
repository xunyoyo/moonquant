// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmspreadpayoffinnervalue.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
pub struct FdmSpreadPayoffInnerValue {
  payoff_ : &@options.BasketPayoff
  calc1_ : &@models.FdmInnerValueCalculator
  calc2_ : &@models.FdmInnerValueCalculator
}

///|
pub fn FdmSpreadPayoffInnerValue::new(
  payoff : &@options.BasketPayoff,
  calc1 : &@models.FdmInnerValueCalculator,
  calc2 : &@models.FdmInnerValueCalculator,
) -> FdmSpreadPayoffInnerValue {
  { payoff_: payoff, calc1_: calc1, calc2_: calc2, }
}

///|
pub fn FdmSpreadPayoffInnerValue::innerValue(
  self : FdmSpreadPayoffInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  let values = @linear_algebra.QlArray::new(2)
  values[0] = @models.FdmInnerValueCalculator::innerValue(self.calc1_, iter, t)
  values[1] = @models.FdmInnerValueCalculator::innerValue(self.calc2_, iter, t)
  @options.BasketPayoff::evaluate_basket(self.payoff_, values)
}

///|
pub fn FdmSpreadPayoffInnerValue::avgInnerValue(
  self : FdmSpreadPayoffInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &@models.FdmInnerValueCalculator = self,
) -> Double raise {
  @models.FdmInnerValueCalculator::innerValue(receiver, iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmSpreadPayoffInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmSpreadPayoffInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}
