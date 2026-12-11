// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/riskneutraldensitycalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/riskneutraldensitycalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Interface for calculating a single-asset risk-neutral terminal density.
pub(open) trait RiskNeutralDensityCalculator {
  fn pdf(Self, Double, Double) -> Double raise
  fn cdf(Self, Double, Double) -> Double raise
  fn invcdf(Self, Double, Double) -> Double raise
}

///|
/// Helper for inverse-CDF calculations. This type is protected in QuantLib
/// and is public here so implementations in downstream packages can reuse it.
pub struct InvCDFHelper {
  priv calculator : &RiskNeutralDensityCalculator
  priv guess : Double
  priv accuracy : Double
  priv max_evaluations : Int32
  priv step_size : Double
}

///|
/// Creates an inverse-CDF helper with a default step size of 0.01.
pub fn InvCDFHelper::new(
  calculator : &RiskNeutralDensityCalculator,
  guess : Double,
  accuracy : Double,
  max_evaluations : Int32,
  step_size~ : Double = 0.01,
) -> InvCDFHelper {
  { calculator, guess, accuracy, max_evaluations, step_size, }
}

///|
/// Finds the value whose cumulative probability equals `p` at time `t`.
pub fn InvCDFHelper::inverse_cdf(
  self : InvCDFHelper,
  p : Double,
  t : Double,
) -> Double raise {
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(self.max_evaluations)
  let equation = InverseCDFEquation::{ calculator: self.calculator, p, t, }
  solver.solve_with_step(equation, self.accuracy, self.guess, self.step_size)
}

///|
priv struct InverseCDFEquation {
  calculator : &RiskNeutralDensityCalculator
  p : Double
  t : Double
}

///|
impl @solvers1d.SolverFunction for InverseCDFEquation with fn value(self, x) raise {
  RiskNeutralDensityCalculator::cdf(self.calculator, x, self.t) - self.p
}

///|
impl @solvers1d.SolverFunction for InverseCDFEquation with fn derivative(
  _self,
  _x,
) {
  None
}
