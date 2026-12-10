// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/blackkarasinski.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/blackkarasinski.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb

///|
pub struct BlackKarasinski {
  priv model_base : @models.CalibratedModelBase
  priv term_structure_base : @models.TermStructureConsistentModelBase
  priv fitting_parameter : @models.Parameter
  priv fitting_impl : @models.NumericalImpl
}

///|
pub fn BlackKarasinski::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a~ : Double = 0.1,
  sigma~ : Double = 0.1,
) -> BlackKarasinski raise {
  let positive = @optimization.PositiveConstraint::new()
  let fitting_impl = @models.NumericalImpl::new(term_structure)
  let fitting_parameter = @models.TermStructureFittingParameter::with_implementation(
    fitting_impl,
  )
  let alpha_parameter = @models.ConstantParameter::with_value(a, positive)
  let sigma_parameter = @models.ConstantParameter::with_value(sigma, positive)
  let alpha_parameter = @models.ParameterLike::parameter(alpha_parameter)
  let sigma_parameter = @models.ParameterLike::parameter(sigma_parameter)
  let fitting_parameter = @models.ParameterLike::parameter(fitting_parameter)
  let model_base = @models.CalibratedModelBase::new(2)
  model_base.set_arguments([alpha_parameter, sigma_parameter])
  model_base.node().register_with(@observe.Observable::node(term_structure))
  {
    model_base,
    term_structure_base: @models.TermStructureConsistentModelBase::new(
      term_structure,
    ),
    fitting_parameter,
    fitting_impl,
  }
}

///|
priv struct BlackKarasinskiDynamics {
  base : @shortrate.ShortRateDynamicsBase
  fitting_parameter : @models.Parameter
}

///|
fn black_karasinski_dynamics(
  fitting_parameter : @models.Parameter,
  alpha : Double,
  sigma : Double,
) -> BlackKarasinskiDynamics raise @base.QlError {
  let process : &@processes.StochasticProcess1D = @core.OrnsteinUhlenbeckProcess::new(
    alpha, sigma,
  )
  { base: @shortrate.ShortRateDynamicsBase::new(process), fitting_parameter, }
}

///|
impl @shortrate.ShortRateDynamics for BlackKarasinskiDynamics with fn base(self) {
  self.base
}

///|
impl @shortrate.ShortRateDynamics for BlackKarasinskiDynamics with fn variable(
  self,
  time,
  rate,
) raise {
  @math.ln(rate) - @models.ParameterLike::value(self.fitting_parameter, time)
}

///|
impl @shortrate.ShortRateDynamics for BlackKarasinskiDynamics with fn short_rate(
  self,
  time,
  state,
) raise {
  @math.exp(state + @models.ParameterLike::value(self.fitting_parameter, time))
}

///|
priv struct BlackKarasinskiFittingFunction {
  state_prices : @linear_algebra.QlArray
  size : Int32
  dt : Double
  x_min : Double
  dx : Double
  discount_bond_price : Double
}

///|
impl @solvers1d.SolverFunction for BlackKarasinskiFittingFunction with fn value(
  self,
  theta,
) {
  let mut value = self.discount_bond_price
  let mut x = self.x_min
  for node in 0..<self.size {
    let discount = @math.exp(-@math.exp(theta + x) * self.dt)
    value -= self.state_prices[node] * discount
    x += self.dx
  }
  value
}

///|
impl @solvers1d.SolverFunction for BlackKarasinskiFittingFunction with fn derivative(
  _self,
  _theta,
) {
  None
}

///|
pub impl @observe.Observable for BlackKarasinski with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for BlackKarasinski with fn calibrated_model_base(
  self,
) {
  self.model_base
}

///|
pub impl @models.TermStructureConsistentModel for BlackKarasinski with fn term_structure_base(
  self,
) {
  self.term_structure_base
}

///|
pub impl @models.TermStructureConsistentModel for BlackKarasinski with fn node(
  self,
) {
  self.model_base.node()
}

///|
pub impl @models.ShortRateModel for BlackKarasinski with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.ShortRateModel for BlackKarasinski with fn tree(self, grid) raise {
  let dynamics = black_karasinski_dynamics(
    self.fitting_parameter,
    self.model_base.arguments()[0].value(0.0),
    self.model_base.arguments()[1].value(0.0),
  )
  let trinomial = @lattices.TrinomialTree::new(
    @shortrate.ShortRateDynamics::process(dynamics),
    grid,
  )
  let short_tree = @shortrate.ShortRateTree::new(trinomial, dynamics, grid)
  self.fitting_impl.reset()
  let mut value = 1.0
  let lower_bound = -50.0
  let upper_bound = 50.0
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  )
  for index in 0..<(grid.size() - 1) {
    let discount_bond_price = term_structure
      .get()
      .discount_time(grid.get(index + 1))
    let x_min = trinomial.underlying(index, 0)
    let dx = trinomial.dx(index)
    let state_prices = @lattices.TreeLattice::state_prices(short_tree, index)
    let helper = BlackKarasinskiFittingFunction::{
      state_prices,
      size: short_tree.size(index),
      dt: grid.dt(index),
      x_min,
      dx,
      discount_bond_price,
    }
    let solver = @solvers1d.Brent::new()
    solver.set_max_evaluations(1000)
    value = solver.solve_with_bracket(
      helper, 1.0e-7, value, lower_bound, upper_bound,
    )
    self.fitting_impl.set(grid.get(index), value)
  }
  short_tree
}

///|
pub impl @shortrate.OneFactorModel for BlackKarasinski with fn dynamics(self) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  ).get()
  let grid = @lattice.TimeGrid::new(
    @curvebase.TermStructure::max_time(term_structure),
    50,
  )
  let _ = @models.ShortRateModel::tree(self, grid)
  black_karasinski_dynamics(
    self.fitting_parameter,
    self.model_base.arguments()[0].value(0.0),
    self.model_base.arguments()[1].value(0.0),
  )
}
