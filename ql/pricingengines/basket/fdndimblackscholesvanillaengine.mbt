// Ported from QuantLib v1.44 ql/pricingengines/basket/fdndimblackscholesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/fdndimblackscholesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
priv struct FdmPcaBasketInnerValue {
  payoff : &@options.BasketPayoff
  mesher : &@grid.FdmMesher
  log_spots : @linear_algebra.QlArray
  variances : @linear_algebra.QlArray
  dividends : Array[&@yield.YieldTermStructure]
  rate : &@yield.YieldTermStructure
  eigenvectors : @linear_algebra.Matrix
}

///|
impl @models.FdmInnerValueCalculator for FdmPcaBasketInnerValue with fn innerValue(
  self,
  iter,
  time,
) raise {
  let discount = @yield.YieldTermStructure::discount_time(self.rate, time)
  let size = self.log_spots.length()
  let dividends = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    dividends[i] = @yield.YieldTermStructure::discount_time(
      self.dividends[i],
      time,
    )
  }
  let coordinates = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    coordinates[i] = @grid.FdmMesher::location(self.mesher, iter, i)
  }
  let log_prices = self.eigenvectors.mul_vector(coordinates) -
    self.variances.scalar_mul(0.5).mul_scalar(time) +
    self.log_spots
  let prices = (log_prices.exp() * dividends).div_scalar(discount)
  self.payoff.evaluate_basket(prices)
}

///|
impl @models.FdmInnerValueCalculator for FdmPcaBasketInnerValue with fn avgInnerValue(
  self,
  iter,
  time,
) raise {
  @models.FdmInnerValueCalculator::innerValue(self, iter, time)
}

///|
/// Prices basket options with a finite-difference grid in principal-component coordinates.
pub struct FdndimBlackScholesVanillaEngine {
  priv core : BasketEngineCore
  priv processes : Array[@equity.GeneralizedBlackScholesProcess]
  priv correlation : @linear_algebra.Matrix
  priv x_grids : Array[Int32]
  priv t_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
/// A one-element grid array requests automatic scaling across principal components.
pub fn FdndimBlackScholesVanillaEngine::new(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
  correlation : @linear_algebra.Matrix,
  x_grids : Array[Int32],
  t_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> Self raise @base.QlError {
  let size = processes.length()
  @base.ql_require(size > 0, "no Black-Scholes process is given.")
  @base.ql_require(
    correlation.rows() == size && correlation.columns() == size,
    "correlation matrix has the wrong size.",
  )
  @base.ql_require(
    x_grids.length() == 1 || x_grids.length() == size,
    "wrong number of xGrids is given.",
  )
  let core = basket_engine_core()
  for process in processes {
    core.node.register_with(@observe.Observable::node(process))
  }
  {
    core,
    processes: processes.copy(),
    correlation: correlation.copy(),
    x_grids: x_grids.copy(),
    t_grid,
    damping_steps,
    scheme_desc,
  }
}

///|
/// Automatically scales the grids using x_grid for the largest eigenvalue.
pub fn FdndimBlackScholesVanillaEngine::with_grid(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
  correlation : @linear_algebra.Matrix,
  x_grid : Int32,
  t_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> Self raise @base.QlError {
  FdndimBlackScholesVanillaEngine::new(
    processes,
    correlation,
    [x_grid],
    t_grid~,
    damping_steps~,
    scheme_desc~,
  )
}

///|
pub impl @observe.Observable for FdndimBlackScholesVanillaEngine with fn node(
  self,
) {
  self.core.node
}

///|
pub impl @options.BasketOptionEngine for FdndimBlackScholesVanillaEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @valuation.AbstractPricingEngine for FdndimBlackScholesVanillaEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdndimBlackScholesVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub fn FdndimBlackScholesVanillaEngine::calculate(self : Self) -> Unit raise {
  let size = self.processes.length()
  // The default PDE_MAX_SUPPORTED_DIM in QuantLib is four (K0021).
  @base.ql_require(
    size <= 4,
    "This engine does not support \{size} underlyings. Max number of underlyings is 4.",
  )
  let arguments = self.core.get_arguments()
  let exercise = basket_exercise(arguments)
  let maturity_date = exercise.last_date()
  let maturity = @processes.StochasticProcess1D::time(
    self.processes[0],
    maturity_date,
  )
  let sqrt_maturity = maturity.sqrt()
  let extractor = VectorBsmProcessExtractor::new(self.processes)
  let spots = extractor.getSpot()
  // Preserve the upstream date-based dividend curve check before building the grid.
  ignore(extractor.getDividendYieldDf(maturity_date))
  let vols = extractor
    .getBlackVariance(maturity_date)
    .sqrt()
    .div_scalar(sqrt_maturity)
  let covariance = @optimization.getCovariance(vols, self.correlation)
  let schur = @linear_algebra.SymmetricSchurDecomposition::new(covariance)
  let eigenvalues = schur.eigenvalues()
  let inverse_normal = @distributions.InverseCumulativeNormal::new()
  let epsilon = 1.0e-4
  let meshers : Array[&@grid.Fdm1dMesher] = []
  for axis in 0..<size {
    let grid_size = if self.x_grids.length() > 1 {
      self.x_grids[axis]
    } else {
      let scale = @math.pow(eigenvalues[axis] / eigenvalues[0], 0.1)
      let scaled_size = (self.x_grids[0].to_double() * scale).to_int()
      scaled_size.max(4)
    }
    @base.ql_require(grid_size >= 4, "minimum grid size is four")
    let step = (1.0 - 2.0 * epsilon) / (grid_size - 1).to_double()
    let locations = Array::new(capacity=grid_size)
    for j in 0..<grid_size {
      locations.push(
        1.3 *
        eigenvalues[axis].sqrt() *
        sqrt_maturity *
        inverse_normal.evaluate(epsilon + j.to_double() * step),
      )
    }
    meshers.push(@grid.Predefined1dMesher::new(locations))
  }
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::new(meshers)
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("basket payoff expected")
  }
  let rate = self.processes[0].risk_free_rate().get()
  let dividends = Array::new(capacity=size)
  for process in self.processes {
    dividends.push(process.dividend_yield().get())
  }
  let calculator : FdmPcaBasketInnerValue = {
    payoff,
    mesher,
    log_spots: spots.log(),
    variances: vols * vols,
    dividends,
    rate,
    eigenvectors: schur.eigenvectors(),
  }
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(rate),
    @curvebase.TermStructure::day_counter(rate),
  )
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let is_european = exercise.as_european_exercise() is Some(_)
  let op = @models.FdmWienerOp::new(
    mesher,
    if is_european {
      None
    } else {
      Some(rate)
    },
    eigenvalues,
  )
  let solver = @solvers.FdmNdimSolver::new(desc, self.scheme_desc, op)
  let price = solver.interpolateAt(Array::make(size, 0.0))
  let value = if is_european {
    price * extractor.getInterestRateDf(maturity_date)
  } else {
    price
  }
  self.core.get_results().instrument_results.set_values(value~)
}
