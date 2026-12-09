// Ported from QuantLib v1.44 ql/pricingengines/basket/singlefactorbsmbasketengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/singlefactorbsmbasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// The root-finding methods supported by SumExponentialsRootSolver.
pub(all) enum Strategy {
  Ridder
  Newton
  Brent
  Halley
}

///|
pub struct SumExponentialsRootSolver {
  priv coefficients : @linear_algebra.QlArray
  priv exponents : @linear_algebra.QlArray
  priv strike : Double
  priv mut f_count : Int32
  priv mut derivative_count : Int32
  priv mut second_derivative_count : Int32
}

///|
pub fn SumExponentialsRootSolver::new(
  coefficients : @linear_algebra.QlArray,
  exponents : @linear_algebra.QlArray,
  strike : Double,
) -> Self raise @base.QlError {
  @base.ql_require(
    coefficients.length() == exponents.length(),
    "Arrays must have the same size",
  )
  {
    coefficients: coefficients.copy(),
    exponents: exponents.copy(),
    strike,
    f_count: 0,
    derivative_count: 0,
    second_derivative_count: 0,
  }
}

///|
pub fn SumExponentialsRootSolver::call(self : Self, x : Double) -> Double {
  self.f_count += 1
  let mut sum = 0.0
  for i in 0..<self.coefficients.length() {
    sum += self.coefficients[i] * @math.exp(self.exponents[i] * x)
  }
  sum - self.strike
}

///|
pub fn SumExponentialsRootSolver::derivative(self : Self, x : Double) -> Double {
  self.derivative_count += 1
  let mut sum = 0.0
  for i in 0..<self.coefficients.length() {
    let exponent = self.exponents[i]
    sum += self.coefficients[i] * exponent * @math.exp(exponent * x)
  }
  sum
}

///|
pub fn SumExponentialsRootSolver::second_derivative(
  self : Self,
  x : Double,
) -> Double {
  self.second_derivative_count += 1
  let mut sum = 0.0
  for i in 0..<self.coefficients.length() {
    let exponent = self.exponents[i]
    sum += self.coefficients[i] *
      @ql_math.squared(exponent) *
      @math.exp(exponent * x)
  }
  sum
}

///|
pub fn SumExponentialsRootSolver::get_f_ctr(self : Self) -> Int32 {
  self.f_count
}

///|
pub fn SumExponentialsRootSolver::get_derivative_ctr(self : Self) -> Int32 {
  self.derivative_count
}

///|
pub fn SumExponentialsRootSolver::get_second_derivative_ctr(
  self : Self,
) -> Int32 {
  self.second_derivative_count
}

///|
impl @solvers1d.SolverFunction for SumExponentialsRootSolver with fn value(
  self,
  x,
) raise {
  self.call(x)
}

///|
impl @solvers1d.SolverFunction for SumExponentialsRootSolver with fn derivative(
  self,
  x,
) raise {
  Some(self.derivative(x))
}

///|
impl @solvers1d.HalleyFunction for SumExponentialsRootSolver with fn second_derivative(
  self,
  x,
) raise {
  self.second_derivative(x)
}

///|
pub fn SumExponentialsRootSolver::get_root(
  self : Self,
  x_tol~ : Double = 1.0e6 * @base.QL_EPSILON,
  strategy~ : Strategy = Brent,
) -> Double raise {
  let products = self.coefficients.mul_checked(self.exponents)
  @base.ql_require(
    products.iter().all(product => product >= 0.0),
    "a*sig should not be negative",
  )
  let all_positive = self.coefficients
    .iter()
    .all(coefficient => coefficient > 0.0)
  @base.ql_require(
    self.strike > 0.0 || !all_positive,
    "non-positive strikes only allowed for spread options",
  )
  let denominator = products
    .iter()
    .fold(init=0.0, (sum, product) => sum + product)
  let guess = if denominator.abs() > 1000.0 * @base.QL_EPSILON {
    let sum = self.coefficients
      .iter()
      .fold(init=0.0, (sum, coefficient) => sum + coefficient)
    10.0.min((-10.0).max((self.strike - sum) / denominator))
  } else {
    0.0
  }
  match strategy {
    Brent => @solvers1d.Brent::new().solve_with_step(self, x_tol, guess, 1.0)
    Newton => @solvers1d.Newton::new().solve_with_step(self, x_tol, guess, 1.0)
    Ridder => @solvers1d.Ridder::new().solve_with_step(self, x_tol, guess, 1.0)
    Halley => @solvers1d.Halley::new().solve_with_step(self, x_tol, guess, 1.0)
  }
}

///|
/// Prices European weighted baskets whose underlyings share one stochastic factor.
pub struct SingleFactorBsmBasketEngine {
  priv core : BasketEngineCore
  priv processes : Array[@equity.GeneralizedBlackScholesProcess]
  priv x_tol : Double
}

///|
pub fn SingleFactorBsmBasketEngine::new(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
  x_tol~ : Double = 1.0e4 * @base.QL_EPSILON,
) -> Self raise @base.QlError {
  let core = basket_engine_core()
  for process in processes {
    core.node.register_with(@observe.Observable::node(process))
  }
  { core, processes: processes.copy(), x_tol, }
}

///|
pub impl @observe.Observable for SingleFactorBsmBasketEngine with fn node(self) {
  self.core.node
}

///|
pub impl @options.BasketOptionEngine for SingleFactorBsmBasketEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @valuation.AbstractPricingEngine for SingleFactorBsmBasketEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for SingleFactorBsmBasketEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub fn SingleFactorBsmBasketEngine::calculate(self : Self) -> Unit raise {
  let args = self.core.get_arguments()
  let average = match args.payoff {
    Some(basket) => @options.as_average_basket_payoff(basket)
    None => None
  }
  @base.ql_require(average is Some(_), "average basket payoff expected")
  let average = average.unwrap()
  let payoff = @instruments.as_plain_vanilla_payoff(average.payoff)
  @base.ql_require(payoff is Some(_), "non-plain vanilla payoff given")
  let payoff = payoff.unwrap()
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let weights = average.weights()
  @base.ql_require(
    self.processes.length() == weights.length(),
    "wrong number of weights arguments in payoff",
  )
  let exercise = match args.exercise {
    Some(exercise) => exercise.as_european_exercise()
    None => None
  }
  @base.ql_require(exercise is Some(_), "not an European exercise")
  let maturity = @valuation.Exercise::last_date(exercise.unwrap())
  let extractor = VectorBsmProcessExtractor::new(self.processes)
  let spots = extractor.getSpot()
  let dividends = extractor.getDividendYieldDf(maturity)
  let discount = extractor.getInterestRateDf(maturity)
  let std_devs = extractor.getBlackStdDev(maturity)
  let variances = std_devs * std_devs
  let forwards = (weights * spots * dividends).div_scalar(discount)
  let results = self.core.get_results().instrument_results

  if std_devs.iter().all(value => @ql_math.close_enough(value, 0.0)) {
    let underlying = forwards
      .iter()
      .fold(init=0.0, (sum, forward) => sum + forward)
    let value = discount * @valuation.Payoff::evaluate(payoff, underlying)
    results.set_values(value~)
  } else {
    let coefficients = forwards * variances.scalar_mul(-0.5).exp()
    let d = -SumExponentialsRootSolver::new(coefficients, std_devs, strike).get_root(
      x_tol=self.x_tol,
    )
    let normal = @distributions.CumulativeNormalDistribution::new()
    let cp = if @instruments.TypePayoff::option_type(payoff) == @valuation.Call {
      1.0
    } else {
      -1.0
    }
    let mut sum = -strike * normal.evaluate(cp * d)
    for i in 0..<forwards.length() {
      sum += forwards[i] * normal.evaluate(cp * (d + std_devs[i]))
    }
    results.set_values(value=cp * discount * sum)
    results.additional_results["d"] = @valuation.AdditionalResult::Real(d)
  }
}
