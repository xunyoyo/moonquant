// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdminnervaluecalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdminnervaluecalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Calculates the value of a payoff on a finite-difference grid.
pub(open) trait FdmInnerValueCalculator {
  fn innerValue(Self, @grid.FdmLinearOpIterator, Double) -> Double raise
  fn avgInnerValue(Self, @grid.FdmLinearOpIterator, Double) -> Double raise
}

///|
/// A payoff calculator that averages over each finite-difference cell.
pub struct FdmCellAveragingInnerValue {
  priv payoff : &@valuation.Payoff
  priv mesher : &@grid.FdmMesher
  priv direction : Int32
  priv grid_mapping : (Double) -> Double raise
  priv mut average_values : Array[Double]
}

///|
pub fn FdmCellAveragingInnerValue::new(
  payoff : &@valuation.Payoff,
  mesher : &@grid.FdmMesher,
  direction : Int32,
  grid_mapping~ : (Double) -> Double raise = fn(x) { x },
) -> FdmCellAveragingInnerValue {
  { payoff, mesher, direction, grid_mapping, average_values: [], }
}

///|
/// Calculates one cell average using the supplied calculator for virtual calls.
fn FdmCellAveragingInnerValue::avgInnerValueCalc(
  self : FdmCellAveragingInnerValue,
  calculator : &FdmInnerValueCalculator,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  let dimensions = @grid.FdmMesher::layout(self.mesher).dim()
  let dimension = dimensions[self.direction]
  let coordinate = @grid.FdmLinearOpIterator::coordinates(iter)[self.direction]
  if coordinate == 0 || coordinate == dimension - 1 {
    return FdmInnerValueCalculator::innerValue(calculator, iter, t)
  }
  let location = @grid.FdmMesher::location(self.mesher, iter, self.direction)
  let a = location -
    @grid.FdmMesher::dminus(self.mesher, iter, self.direction) / 2.0
  let b = location +
    @grid.FdmMesher::dplus(self.mesher, iter, self.direction) / 2.0
  let mapped_value = fn(x) raise {
    @valuation.Payoff::evaluate(self.payoff, (self.grid_mapping)(x))
  }
  try {
    let accuracy = if mapped_value(a) != 0.0 || mapped_value(b) != 0.0 {
      (mapped_value(a) + mapped_value(b)) * 5.0e-5
    } else {
      1.0e-4
    }
    let integral = @integrals.SimpsonIntegral::new(accuracy, 8)
    @integrals.Integrator::call(integral, mapped_value, a, b) / (b - a)
  } catch {
    @base.QlError::Requirement(_)
    | @base.QlError::Failure(_)
    | @base.QlError::Postcondition(_)
    | @base.QlError::Assertion(_) =>
      FdmInnerValueCalculator::innerValue(calculator, iter, t)
    error => raise error
  }
}

///|
/// Derived calculators pass themselves as receiver when delegating here so
/// boundary values and the integration-error fallback use their innerValue.
pub fn FdmCellAveragingInnerValue::avgInnerValue(
  self : FdmCellAveragingInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &FdmInnerValueCalculator = self,
) -> Double raise {
  if self.average_values.is_empty() {
    let layout = @grid.FdmMesher::layout(self.mesher)
    let dimensions = @grid.FdmLinearOpLayout::dim(layout)
    let dimension = dimensions[self.direction]
    // A throwing payoff leaves the already visited cells in the cache.
    self.average_values = Array::make(dimension, 0.0)
    let initialized = Array::make(dimension, false)
    let current = layout.begin()
    let size = @grid.FdmLinearOpLayout::size(layout)
    for _ in 0..<size {
      let coordinate = @grid.FdmLinearOpIterator::coordinates(current)[self.direction]
      if !initialized[coordinate] {
        initialized[coordinate] = true
        self.average_values[coordinate] = self.avgInnerValueCalc(
          receiver, current, t,
        )
      }
      @grid.FdmLinearOpIterator::next(current)
    }
  }
  let coordinate = @grid.FdmLinearOpIterator::coordinates(iter)[self.direction]
  self.average_values[coordinate]
}

///|
pub fn FdmCellAveragingInnerValue::innerValue(
  self : FdmCellAveragingInnerValue,
  iter : @grid.FdmLinearOpIterator,
  _t : Double,
) -> Double raise {
  let location = @grid.FdmMesher::location(self.mesher, iter, self.direction)
  @valuation.Payoff::evaluate(self.payoff, (self.grid_mapping)(location))
}

///|
pub impl FdmInnerValueCalculator for FdmCellAveragingInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  FdmCellAveragingInnerValue::innerValue(self, iter, t)
}

///|
pub impl FdmInnerValueCalculator for FdmCellAveragingInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  FdmCellAveragingInnerValue::avgInnerValue(self, iter, t)
}

///|
/// Log-grid specialization of cell-averaged payoff calculation.
pub struct FdmLogInnerValue {
  priv calculator : FdmCellAveragingInnerValue
}

///|
pub fn FdmLogInnerValue::new(
  payoff : &@valuation.Payoff,
  mesher : &@grid.FdmMesher,
  direction : Int32,
) -> FdmLogInnerValue {
  {
    calculator: FdmCellAveragingInnerValue::new(payoff, mesher, direction, grid_mapping=fn(
      x,
    ) {
      @math.exp(x)
    }),
  }
}

///|
pub fn FdmLogInnerValue::innerValue(
  self : FdmLogInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  self.calculator.innerValue(iter, t)
}

///|
pub fn FdmLogInnerValue::avgInnerValue(
  self : FdmLogInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &FdmInnerValueCalculator = self,
) -> Double raise {
  self.calculator.avgInnerValue(iter, t, receiver~)
}

///|
pub impl FdmInnerValueCalculator for FdmLogInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl FdmInnerValueCalculator for FdmLogInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}

///|
/// Basket payoff calculator for a log-price grid.
pub struct FdmLogBasketInnerValue {
  priv payoff : &@options.BasketPayoff
  priv mesher : &@grid.FdmMesher
}

///|
pub fn FdmLogBasketInnerValue::new(
  payoff : &@options.BasketPayoff,
  mesher : &@grid.FdmMesher,
) -> FdmLogBasketInnerValue {
  { payoff, mesher, }
}

///|
pub fn FdmLogBasketInnerValue::innerValue(
  self : FdmLogBasketInnerValue,
  iter : @grid.FdmLinearOpIterator,
  _t : Double,
) -> Double raise {
  let dimension = @grid.FdmMesher::layout(self.mesher).dim().length()
  let prices = @linear_algebra.QlArray::new(dimension)
  for index in 0..<dimension {
    let location = @grid.FdmMesher::location(self.mesher, iter, index)
    prices[index] = @math.exp(location)
  }
  @options.BasketPayoff::evaluate_basket(self.payoff, prices)
}

///|
pub fn FdmLogBasketInnerValue::avgInnerValue(
  self : FdmLogBasketInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
  receiver~ : &FdmInnerValueCalculator = self,
) -> Double raise {
  FdmInnerValueCalculator::innerValue(receiver, iter, t)
}

///|
pub impl FdmInnerValueCalculator for FdmLogBasketInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl FdmInnerValueCalculator for FdmLogBasketInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}

///|
/// Inner value calculator that always returns zero.
pub struct FdmZeroInnerValue {}

///|
pub fn FdmZeroInnerValue::new() -> FdmZeroInnerValue {
  FdmZeroInnerValue::{ }
}

///|
pub fn FdmZeroInnerValue::innerValue(
  _self : FdmZeroInnerValue,
  _iter : @grid.FdmLinearOpIterator,
  _t : Double,
) -> Double {
  0.0
}

///|
pub fn FdmZeroInnerValue::avgInnerValue(
  _self : FdmZeroInnerValue,
  _iter : @grid.FdmLinearOpIterator,
  _t : Double,
) -> Double {
  0.0
}

///|
pub impl FdmInnerValueCalculator for FdmZeroInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
pub impl FdmInnerValueCalculator for FdmZeroInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}
