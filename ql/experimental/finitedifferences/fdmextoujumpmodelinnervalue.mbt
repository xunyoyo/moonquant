// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextoujumpmodelinnervalue.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
pub struct FdmExtOUJumpModelInnerValue {
  payoff_ : &@valuation.Payoff
  mesher_ : &@grid.FdmMesher
  priv shape_ : Shape?
}

///|
pub fn FdmExtOUJumpModelInnerValue::new(
  payoff : &@valuation.Payoff,
  mesher : &@grid.FdmMesher,
  shape? : Shape,
) -> FdmExtOUJumpModelInnerValue {
  { payoff_: payoff, mesher_: mesher, shape_: shape, }
}

///|
pub fn FdmExtOUJumpModelInnerValue::innerValue(
  self : FdmExtOUJumpModelInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  let x = @grid.FdmMesher::location(self.mesher_, iter, 0)
  let y = @grid.FdmMesher::location(self.mesher_, iter, 1)
  @valuation.Payoff::evaluate(
    self.payoff_,
    @core_math.exp(shape_value(self.shape_, t) + x + y),
  )
}

///|
pub fn FdmExtOUJumpModelInnerValue::avgInnerValue(
  self : FdmExtOUJumpModelInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &@models.FdmInnerValueCalculator = self,
) -> Double raise {
  @models.FdmInnerValueCalculator::innerValue(receiver, iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmExtOUJumpModelInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmExtOUJumpModelInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}
