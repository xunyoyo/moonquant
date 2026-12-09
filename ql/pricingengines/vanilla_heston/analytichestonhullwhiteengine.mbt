// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonhullwhiteengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonhullwhiteengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
/// Analytic Heston engine with stochastic interest rates.
pub struct AnalyticHestonHullWhiteEngine {
  base : AnalyticHestonEngine
  heston_model : @equity.HestonModel
  hull_white_model : @onefactormodels.HullWhite
  priv add_on : HullWhiteAddOn
  mut m : Double
  mut a : Double
  mut sigma : Double
}

///|
pub struct HullWhiteAddOn {
  mut m : Double
}

///|
pub impl HestonAddOn for HullWhiteAddOn with fn add_on_term(
  self : HullWhiteAddOn,
  u : Double,
  _t : Double,
  j : Int32,
) raise {
  @complex.Complex::new(
    -self.m * u * u,
    imag=u * (self.m - 2.0 * self.m * (j - 1).to_double()),
  )
}

///|
pub fn AnalyticHestonHullWhiteEngine::new(
  heston_model : @equity.HestonModel,
  hull_white_model : @onefactormodels.HullWhite,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let add_on = HullWhiteAddOn::{ m: 0.0, }
  let base = AnalyticHestonEngine::with_integration(
    heston_model,
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(hull_white_model),
  )
  let parameters = @models.CalibratedModel::params(hull_white_model)
  {
    base,
    heston_model,
    hull_white_model,
    add_on,
    m: 0.0,
    a: parameters[0],
    sigma: parameters[1],
  }
}

///|
pub fn AnalyticHestonHullWhiteEngine::with_tolerance(
  heston_model : @equity.HestonModel,
  hull_white_model : @onefactormodels.HullWhite,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  let add_on = HullWhiteAddOn::{ m: 0.0, }
  let base = AnalyticHestonEngine::with_integration(
    heston_model,
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(hull_white_model),
  )
  let parameters = @models.CalibratedModel::params(hull_white_model)
  {
    base,
    heston_model,
    hull_white_model,
    add_on,
    m: 0.0,
    a: parameters[0],
    sigma: parameters[1],
  }
}

///|
pub fn AnalyticHestonHullWhiteEngine::update(self : Self) -> Unit {
  self.refresh_hull_white_parameters()
  @instruments.OneAssetOptionEngine::core(self.base).update()
}

///|
fn AnalyticHestonHullWhiteEngine::refresh_hull_white_parameters(
  self : Self,
) -> Unit {
  let parameters = @models.CalibratedModel::params(self.hull_white_model)
  self.a = parameters[0]
  self.sigma = parameters[1]
  self.add_on.m = self.m
}

///|
pub fn AnalyticHestonHullWhiteEngine::calculate(self : Self) -> Unit raise {
  self.refresh_hull_white_parameters()
  let arguments = @instruments.OneAssetOptionEngine::core(self.base).get_arguments()
  let exercise = arguments.exercise.unwrap()
  let process = self.heston_model.process()
  let t = @processes.StochasticProcess::time(
    process,
    @valuation.Exercise::last_date(exercise),
  )
  self.m = if self.a * t > @core_math.pow(@base.QL_EPSILON, 0.25) {
    self.sigma *
    self.sigma /
    (2.0 * self.a * self.a) *
    (
      t +
      2.0 / self.a * @core_math.exp(-self.a * t) -
      1.0 / (2.0 * self.a) * @core_math.exp(-2.0 * self.a * t) -
      3.0 / (2.0 * self.a)
    )
  } else {
    0.5 *
    self.sigma *
    self.sigma *
    t *
    t *
    t *
    (1.0 / 3.0 - 0.25 * self.a * t + 7.0 / 60.0 * self.a * self.a * t * t)
  }
  self.add_on.m = self.m
  self.base.calculate()
}

///|
pub impl @observe.Observable for AnalyticHestonHullWhiteEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonHullWhiteEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonHullWhiteEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonHullWhiteEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticHestonHullWhiteEngine with fn core(
  self,
) {
  @instruments.OneAssetOptionEngine::core(self.base)
}
