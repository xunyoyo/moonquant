// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmexpextouinnervaluecalculator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Both extended OU calculators use the same time/value vector for Shape.
pub type Shape = Array[(Double, Double)]

///|
pub struct FdmExpExtOUInnerValueCalculator {
  direction_ : Int32
  payoff_ : &@valuation.Payoff
  mesher_ : &@grid.FdmMesher
  priv shape_ : Shape?
}

///|
pub fn FdmExpExtOUInnerValueCalculator::new(
  payoff : &@valuation.Payoff,
  mesher : &@grid.FdmMesher,
  shape? : Shape,
  direction~ : Int32 = 0,
) -> FdmExpExtOUInnerValueCalculator {
  { direction_: direction, payoff_: payoff, mesher_: mesher, shape_: shape, }
}

///|
fn shape_value(shape : Shape?, t : Double) -> Double raise @base.QlError {
  match shape {
    None => 0.0
    Some(shape) => {
      let target = t - @base.QL_EPSILON.sqrt()
      let mut low = 0
      let mut high = shape.length()
      while low < high {
        let mid = low + (high - low) / 2
        let (shape_time, value) = shape[mid]
        if shape_time < target || (shape_time == target && value < 0.0) {
          low = mid + 1
        } else {
          high = mid
        }
      }
      @base.ql_require(
        low < shape.length(),
        "shape has no value at requested time",
      )
      shape[low].1
    }
  }
}

///|
pub fn FdmExpExtOUInnerValueCalculator::innerValue(
  self : FdmExpExtOUInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  let u = @grid.FdmMesher::location(self.mesher_, iter, self.direction_)
  @valuation.Payoff::evaluate(
    self.payoff_,
    @core_math.exp(shape_value(self.shape_, t) + u),
  )
}

///|
pub fn FdmExpExtOUInnerValueCalculator::avgInnerValue(
  self : FdmExpExtOUInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &@models.FdmInnerValueCalculator = self,
) -> Double raise {
  @models.FdmInnerValueCalculator::innerValue(receiver, iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmExpExtOUInnerValueCalculator with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl @models.FdmInnerValueCalculator for FdmExpExtOUInnerValueCalculator with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}
