// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/hullwhite.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/hullwhite.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2007 StatPro Italia srl

///|
/// Hull-White extends Vasicek with a deterministic fitting parameter.
pub struct HullWhite {
  priv model_base : @models.CalibratedModelBase
  priv term_structure_base : @models.TermStructureConsistentModelBase
}

///|
pub fn HullWhite::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a~ : Double = 0.1,
  sigma~ : Double = 0.01,
) -> HullWhite raise {
  let _ = term_structure
    .get()
    .zero_rate(0.0, @curvebase.Continuous, frequency=@time.NoFrequency)
  let positive = @optimization.PositiveConstraint::new()
  let a_parameter = @models.ConstantParameter::with_value(a, positive)
  let b_parameter = @models.NullParameter::new()
  let sigma_parameter = @models.ConstantParameter::with_value(sigma, positive)
  let lambda_parameter = @models.NullParameter::new()
  let a_parameter = @models.ParameterLike::parameter(a_parameter)
  let b_parameter = @models.ParameterLike::parameter(b_parameter)
  let sigma_parameter = @models.ParameterLike::parameter(sigma_parameter)
  let lambda_parameter = @models.ParameterLike::parameter(lambda_parameter)
  let model_base = @models.CalibratedModelBase::new(4)
  model_base.set_arguments([
    a_parameter, b_parameter, sigma_parameter, lambda_parameter,
  ])
  model_base.node().register_with(@observe.Observable::node(term_structure))
  {
    model_base,
    term_structure_base: @models.TermStructureConsistentModelBase::new(
      term_structure,
    ),
  }
}

///|
pub fn HullWhite::a(self : HullWhite) -> Double raise {
  self.model_base.arguments()[0].value(0.0)
}

///|
pub fn HullWhite::b(_self : HullWhite) -> Double {
  0.0
}

///|
pub fn HullWhite::lambda(_self : HullWhite) -> Double {
  0.0
}

///|
pub fn HullWhite::sigma(self : HullWhite) -> Double raise {
  self.model_base.arguments()[2].value(0.0)
}

///|
pub fn HullWhite::r0(self : HullWhite) -> Double raise @base.QlError {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  )
  @yield.YieldTermStructure::zero_rate(
    term_structure.get(),
    0.0,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
}

///|
pub fn HullWhite::fixed_reversion() -> Array[Bool] {
  [true, false]
}

///|
priv struct HullWhiteFittingParameterImpl {
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  a : Double
  sigma : Double
}

///|
impl @models.ParameterImpl for HullWhiteFittingParameterImpl with fn value(
  self,
  _params,
  time,
) raise {
  let forward_rate = @yield.YieldTermStructure::forward_rate_times(
    self.term_structure.get(),
    time,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let temp = if self.a < @base.QL_EPSILON.sqrt() {
    self.sigma * time
  } else {
    self.sigma * (1.0 - @math.exp(-self.a * time)) / self.a
  }
  forward_rate + 0.5 * temp * temp
}

///|
fn hull_white_fitting_parameter(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a : Double,
  sigma : Double,
) -> @models.Parameter raise {
  let implementation = HullWhiteFittingParameterImpl::{
    term_structure,
    a,
    sigma,
  }
  let fitting = @models.TermStructureFittingParameter::with_implementation(
    implementation,
  )
  @models.ParameterLike::parameter(fitting)
}

///|
priv struct HullWhiteDynamics {
  base : @shortrate.ShortRateDynamicsBase
  fitting_parameter : @models.Parameter
}

///|
impl @shortrate.ShortRateDynamics for HullWhiteDynamics with fn base(self) {
  self.base
}

///|
impl @shortrate.ShortRateDynamics for HullWhiteDynamics with fn variable(
  self,
  time,
  rate,
) raise {
  rate - @models.ParameterLike::value(self.fitting_parameter, time)
}

///|
impl @shortrate.ShortRateDynamics for HullWhiteDynamics with fn short_rate(
  self,
  time,
  state,
) raise {
  state + @models.ParameterLike::value(self.fitting_parameter, time)
}

///|
fn hull_white_dynamics(
  fitting_parameter : @models.Parameter,
  a : Double,
  sigma : Double,
) -> HullWhiteDynamics raise @base.QlError {
  let process : &@processes.StochasticProcess1D = @core.OrnsteinUhlenbeckProcess::new(
    a, sigma,
  )
  { base: @shortrate.ShortRateDynamicsBase::new(process), fitting_parameter, }
}

///|
pub impl @observe.Observable for HullWhite with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for HullWhite with fn calibrated_model_base(
  self,
) {
  self.model_base
}

///|
pub impl @models.TermStructureConsistentModel for HullWhite with fn term_structure_base(
  self,
) {
  self.term_structure_base
}

///|
pub impl @models.TermStructureConsistentModel for HullWhite with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.ShortRateModel for HullWhite with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.ShortRateModel for HullWhite with fn tree(self, grid) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  )
  let fitting_impl = @models.NumericalImpl::new(term_structure)
  let fitting = @models.TermStructureFittingParameter::with_implementation(
    fitting_impl,
  )
  let fitting_parameter = @models.ParameterLike::parameter(fitting)
  let dynamics = hull_white_dynamics(fitting_parameter, self.a(), self.sigma())
  let trinomial = @lattices.TrinomialTree::new(
    @shortrate.ShortRateDynamics::process(dynamics),
    grid,
  )
  let short_tree = @shortrate.ShortRateTree::new(trinomial, dynamics, grid)
  fitting_impl.reset()
  for index in 0..<(grid.size() - 1) {
    let discount_bond = term_structure.get().discount_time(grid.get(index + 1))
    let state_prices = @lattices.TreeLattice::state_prices(short_tree, index)
    let size = short_tree.size(index)
    let dt = grid.dt(index)
    let dx = trinomial.dx(index)
    let mut x = trinomial.underlying(index, 0)
    let mut value = 0.0
    for node in 0..<size {
      value += state_prices[node] * @math.exp(-x * dt)
      x += dx
    }
    value = @math.ln(value / discount_bond) / dt
    fitting_impl.set(grid.get(index), value)
  }
  let _ = fitting_parameter
  short_tree
}

///|
pub impl @shortrate.OneFactorModel for HullWhite with fn dynamics(self) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  )
  hull_white_dynamics(
    hull_white_fitting_parameter(term_structure, self.a(), self.sigma()),
    self.a(),
    self.sigma(),
  )
}

///|
pub impl @shortrate.OneFactorAffineModel for HullWhite with fn a(
  self,
  t,
  maturity,
) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  ).get()
  let discount_t = term_structure.discount_time(t)
  let discount_maturity = term_structure.discount_time(maturity)
  let forward = @yield.YieldTermStructure::forward_rate_times(
    term_structure,
    t,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let temp = self.sigma() *
    @shortrate.OneFactorAffineModel::b(self, t, maturity)
  let value = @shortrate.OneFactorAffineModel::b(self, t, maturity) * forward -
    0.25 * temp * temp * @shortrate.OneFactorAffineModel::b(self, 0.0, 2.0 * t)
  @math.exp(value) * discount_maturity / discount_t
}

///|
pub impl @shortrate.OneFactorAffineModel for HullWhite with fn b(
  self,
  t,
  maturity,
) raise {
  let a = self.a()
  if a < @base.QL_EPSILON.sqrt() {
    maturity - t
  } else {
    (1.0 - @math.exp(-a * (maturity - t))) / a
  }
}

///|
pub impl @models.AffineModel for HullWhite with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.AffineModel for HullWhite with fn discount(self, t) raise {
  @shortrate.OneFactorAffineModel::affine_discount(self, t)
}

///|
pub impl @models.AffineModel for HullWhite with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  @shortrate.OneFactorAffineModel::affine_discount_bond(
    self, now, maturity, factors,
  )
}

///|
pub impl @models.AffineModel for HullWhite with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  let a = self.a()
  let sigma = self.sigma()
  let bond_b = @shortrate.OneFactorAffineModel::b(self, maturity, bond_maturity)
  let std_dev = if a < @base.QL_EPSILON.sqrt() {
    sigma * bond_b * maturity.sqrt()
  } else {
    sigma * bond_b * (0.5 * (1.0 - @math.exp(-2.0 * a * maturity)) / a).sqrt()
  }
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  ).get()
  let forward = term_structure.discount_time(bond_maturity)
  let strike_price = term_structure.discount_time(maturity) * strike
  @formulas.black_formula(option_type, strike_price, forward, std_dev)
}

///|
fn hull_white_discount_bond_option_with_start(
  term_structure_base : @models.TermStructureConsistentModelBase,
  a : Double,
  sigma : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : Double,
  bond_start : Double,
  bond_maturity : Double,
) -> Double raise {
  let std_dev = if a < @base.QL_EPSILON.sqrt() {
    sigma * (bond_maturity - bond_start) * maturity.sqrt()
  } else {
    let c = @math.exp(-2.0 * a * (bond_start - maturity)) -
      @math.exp(-2.0 * a * bond_start) -
      2.0 *
      (
        @math.exp(-a * (bond_start + bond_maturity - 2.0 * maturity)) -
        @math.exp(-a * (bond_start + bond_maturity))
      ) +
      @math.exp(-2.0 * a * (bond_maturity - maturity)) -
      @math.exp(-2.0 * a * bond_maturity)
    sigma / (a * (2.0 * a).sqrt()) * c.max(0.0).sqrt()
  }
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    term_structure_base,
  ).get()
  let forward = term_structure.discount_time(bond_maturity)
  let strike_price = term_structure.discount_time(bond_start) * strike
  @formulas.black_formula(option_type, strike_price, forward, std_dev)
}

///|
pub fn HullWhite::discount_bond_option_with_start(
  self : HullWhite,
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : Double,
  bond_start : Double,
  bond_maturity : Double,
) -> Double raise {
  hull_white_discount_bond_option_with_start(
    self.term_structure_base,
    self.a(),
    self.sigma(),
    option_type,
    strike,
    maturity,
    bond_start,
    bond_maturity,
  )
}

///|
pub impl @models.AffineModel for HullWhite with fn discount_bond_option_with_start(
  self,
  option_type,
  strike,
  maturity,
  bond_start,
  bond_maturity,
) raise {
  hull_white_discount_bond_option_with_start(
    self.term_structure_base,
    self.a(),
    self.sigma(),
    option_type,
    strike,
    maturity,
    bond_start,
    bond_maturity,
  )
}

///|
pub fn HullWhite::convexity_bias(
  futures_price : Double,
  t : Double,
  maturity : Double,
  sigma : Double,
  a : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    futures_price >= 0.0,
    "negative futures price ({futures_price}) not allowed",
  )
  @base.ql_require(t >= 0.0, "negative t ({t}) not allowed")
  @base.ql_require(
    maturity >= t,
    "T ({maturity}) must not be less than t ({t})",
  )
  @base.ql_require(sigma >= 0.0, "negative sigma ({sigma}) not allowed")
  @base.ql_require(a >= 0.0, "negative a ({a}) not allowed")
  let temp = fn(x) {
    if a < @base.QL_EPSILON {
      x
    } else {
      (1.0 - @math.exp(-a * x)) / a
    }
  }
  let delta_t = maturity - t
  let temp_delta_t = temp(delta_t)
  let half_sigma_square = sigma * sigma / 2.0
  let lambda = temp(2.0 * t) * temp_delta_t
  let temp_t = temp(t)
  let phi = temp_t * temp_t
  let z = half_sigma_square * (lambda + phi)
  let future_rate = (100.0 - futures_price) / 100.0
  if delta_t < @base.QL_EPSILON {
    z
  } else {
    (1.0 - @math.exp(-z * temp_delta_t)) * (future_rate + 1.0 / delta_t)
  }
}
