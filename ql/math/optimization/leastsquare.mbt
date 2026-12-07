// Ported from QuantLib v1.44 ql/math/optimization/leastsquare.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/leastsquare.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2005, 2007 StatPro Italia srl

///|
/// User supplied target values and fitted values for a least square problem.
pub(open) trait LeastSquareProblem {
  fn size(Self) -> Int32
  fn target_and_value(
    Self,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise
  fn target_value_and_gradient(
    Self,
    @linear_algebra.QlArray,
    @linear_algebra.Matrix,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise
}

///|
/// Adapter that computes the sum of squared residuals for an LS problem.
pub struct LeastSquareFunction {
  priv problem : &LeastSquareProblem
}

///|
pub fn LeastSquareFunction::new(
  problem : &LeastSquareProblem,
) -> LeastSquareFunction {
  { problem, }
}

///|
/// Exposes the C++ protected member `lsp_` to downstream extensions (K0016).
pub fn LeastSquareFunction::problem(
  self : LeastSquareFunction,
) -> &LeastSquareProblem {
  self.problem
}

///|
fn least_square_residuals(
  problem : &LeastSquareProblem,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  let size = problem.size()
  let target = @linear_algebra.QlArray::new(size)
  let fitted = @linear_algebra.QlArray::new(size)
  problem.target_and_value(x, target, fitted)
  target.sub_checked(fitted)
}

///|
pub impl CostFunction for LeastSquareFunction with fn value(self, x) {
  let residuals = least_square_residuals(self.problem, x)
  residuals.dot_product(residuals)
}

///|
pub impl CostFunction for LeastSquareFunction with fn values(self, x) {
  let residuals = least_square_residuals(self.problem, x)
  let result = @linear_algebra.QlArray::new(residuals.length())
  for i in 0..<residuals.length() {
    result[i] = residuals[i] * residuals[i]
  }
  result
}

///|
fn least_square_gradient(
  problem : &LeastSquareProblem,
  gradient : @linear_algebra.QlArray,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  let size = problem.size()
  let target = @linear_algebra.QlArray::new(size)
  let fitted = @linear_algebra.QlArray::new(size)
  let jacobian = @linear_algebra.Matrix::new(size, x.length())
  problem.target_value_and_gradient(x, jacobian, target, fitted)
  let residuals = target.sub_checked(fitted)
  let derivative = @linear_algebra.transpose(jacobian).mul_vector(residuals)
  for i in 0..<gradient.length() {
    gradient[i] = -2.0 * derivative[i]
  }
  gradient
}

///|
pub impl CostFunction for LeastSquareFunction with fn gradient(
  self,
  gradient,
  x,
) {
  ignore(least_square_gradient(self.problem, gradient, x))
}

///|
pub impl CostFunction for LeastSquareFunction with fn value_and_gradient(
  self,
  gradient,
  x,
) {
  let size = self.problem.size()
  let target = @linear_algebra.QlArray::new(size)
  let fitted = @linear_algebra.QlArray::new(size)
  let jacobian = @linear_algebra.Matrix::new(size, x.length())
  self.problem.target_value_and_gradient(x, jacobian, target, fitted)
  let residuals = target.sub_checked(fitted)
  let derivative = @linear_algebra.transpose(jacobian).mul_vector(residuals)
  for i in 0..<gradient.length() {
    gradient[i] = -2.0 * derivative[i]
  }
  residuals.dot_product(residuals)
}

///|
/// Solver configuration and results for non-linear least squares.
pub struct NonLinearLeastSquare {
  priv constraint : Constraint
  priv accuracy : Double
  priv max_iterations : Int32
  priv optimization_method : &OptimizationMethod?
  priv mut results : @linear_algebra.QlArray
  priv mut residual_norm : Double
  priv mut exit_flag : Int32
  priv mut best_accuracy : Double
  priv iterations_number : Int32
  priv mut initial_value : @linear_algebra.QlArray
}

///|
pub fn NonLinearLeastSquare::new(
  constraint : Constraint,
  accuracy~ : Double = 1.0e-4,
  maxiter~ : Int32 = 100,
  optimization_method? : &OptimizationMethod,
) -> NonLinearLeastSquare raise @base.QlError {
  {
    constraint,
    accuracy,
    max_iterations: maxiter,
    optimization_method,
    results: @linear_algebra.QlArray::new(0),
    residual_norm: 0.0,
    exit_flag: -1,
    best_accuracy: 0.0,
    iterations_number: 0,
    initial_value: @linear_algebra.QlArray::new(0),
  }
}

///|
fn NonLinearLeastSquare::run(
  self : NonLinearLeastSquare,
  problem : &LeastSquareProblem,
  method : &OptimizationMethod,
) -> @linear_algebra.QlArray raise {
  let cost_function = LeastSquareFunction::new(problem)
  let optimization_problem = Problem::new(
    cost_function,
    self.constraint,
    initial_value=self.initial_value,
  )
  let stationary_iterations = Int32::min(self.max_iterations / 2, 100)
  let criteria = EndCriteria::new(
    self.max_iterations,
    stationary_iterations,
    self.accuracy,
    self.accuracy,
    self.accuracy,
  )
  let exit = OptimizationMethod::minimize(
    method, optimization_problem, criteria,
  )
  self.exit_flag = match exit {
    None => 0
    MaxIterations => 1
    StationaryPoint => 2
    StationaryFunctionValue => 3
    StationaryFunctionAccuracy => 4
    ZeroGradientNorm => 5
    FunctionEpsilonTooSmall => 6
    Unknown => 7
  }
  self.results = optimization_problem.current_value()
  self.residual_norm = optimization_problem.function_value()
  self.best_accuracy = optimization_problem.function_value()
  self.results
}

///|
pub fn NonLinearLeastSquare::perform(
  self : NonLinearLeastSquare,
  problem : &LeastSquareProblem,
) -> @linear_algebra.QlArray raise {
  match self.optimization_method {
    Some(method) => self.run(problem, method)
    None => {
      let method = ConjugateGradient::new()
      self.run(problem, method)
    }
  }
}

///|
pub fn NonLinearLeastSquare::set_initial_value(
  self : NonLinearLeastSquare,
  initial_value : @linear_algebra.QlArray,
) -> Unit {
  self.initial_value = initial_value.copy()
}

///|
pub fn NonLinearLeastSquare::results(
  self : NonLinearLeastSquare,
) -> @linear_algebra.QlArray {
  self.results
}

///|
pub fn NonLinearLeastSquare::residual_norm(
  self : NonLinearLeastSquare,
) -> Double {
  self.residual_norm
}

///|
pub fn NonLinearLeastSquare::last_value(self : NonLinearLeastSquare) -> Double {
  self.best_accuracy
}

///|
pub fn NonLinearLeastSquare::exit_flag(self : NonLinearLeastSquare) -> Int32 {
  self.exit_flag
}

///|
pub fn NonLinearLeastSquare::iterations_number(
  self : NonLinearLeastSquare,
) -> Int32 {
  self.iterations_number
}
