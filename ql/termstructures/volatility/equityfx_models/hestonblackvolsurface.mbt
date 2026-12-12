// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/hestonblackvolsurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/hestonblackvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Finds the Black volatility matching the Heston engine's option value.
priv struct HestonBlackValue {
  option_type : @valuation.OptionType
  strike : Double
  forward : Double
  maturity : Double
  discount : Double
  npv : Double
}

///|
impl @solvers1d.SolverFunction for HestonBlackValue with fn value(
  self,
  volatility,
) raise {
  let non_negative_volatility = if volatility < 0.0 { 0.0 } else { volatility }
  let std_dev = non_negative_volatility * self.maturity.sqrt()
  @formulas.black_formula(
    self.option_type,
    self.strike,
    self.forward,
    std_dev,
    discount=self.discount,
  ) -
  self.npv
}

///|
impl @solvers1d.SolverFunction for HestonBlackValue with fn derivative(_, _) raise {
  None
}

///|
/// Black volatility surface implied by a Heston model.
pub struct HestonBlackVolSurface {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv heston_model_ : @observe.Handle[@equity.HestonModel]
  priv cpx_log_formula_ : @heston_engine.ComplexLogFormula
  priv integration_ : @integrals.FourierIntegration
}

///|
/// Creates a surface using the Heston model's risk-free curve for its reference date and day counter.
pub fn HestonBlackVolSurface::new(
  heston_model : @observe.Handle[@equity.HestonModel],
  cpx_log_formula? : @heston_engine.ComplexLogFormula,
  integration? : @integrals.FourierIntegration,
) -> HestonBlackVolSurface raise @base.QlError {
  let model = heston_model.get()
  let process = model.process()
  let risk_free : &@yield.YieldTermStructure = process.risk_free_rate().get()
  let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
  let calendar = @time.Calendar::new(implementation=Some(null_calendar))
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let base_ = @equityfx.BlackVolTermStructureBase::with_reference_date(
    reference_date,
    calendar~,
    business_day_convention=@time.Following,
    day_counter=@curvebase.TermStructure::day_counter(risk_free),
  )
  let integration = match integration {
    Some(value) => value
    None => @integrals.FourierIntegration::gauss_laguerre(integration_order=160)
  }
  let surface : HestonBlackVolSurface = {
    base_,
    heston_model_: heston_model,
    cpx_log_formula_: cpx_log_formula.unwrap_or(@heston_engine.AngledContour),
    integration_: integration,
  }
  @observe.Node::register_with(
    @observe.Observable::node(surface),
    @observe.Observable::node(heston_model),
  )
  surface
}

///|
/// Day counter of the Heston model's risk-free curve.
pub fn HestonBlackVolSurface::day_counter(
  self : HestonBlackVolSurface,
) -> @time.DayCounter raise @base.QlError {
  let model = self.heston_model_.get()
  let process = model.process()
  let risk_free : &@yield.YieldTermStructure = process.risk_free_rate().get()
  @curvebase.TermStructure::day_counter(risk_free)
}

///|
/// Heston surfaces have no finite maximum date.
pub fn HestonBlackVolSurface::max_date(
  _self : HestonBlackVolSurface,
) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn HestonBlackVolSurface::min_strike(
  _self : HestonBlackVolSurface,
) -> Double {
  0.0
}

///|
pub fn HestonBlackVolSurface::max_strike(
  _self : HestonBlackVolSurface,
) -> Double {
  @base.QL_MAX_REAL
}

///|
/// Forward level implied by the Heston process at the requested time.
pub fn HestonBlackVolSurface::atm_level(
  self : HestonBlackVolSurface,
  time : Double,
) -> Double raise @base.QlError {
  let process = self.heston_model_.get().process()
  let dividend : &@yield.YieldTermStructure = process.dividend_yield().get()
  let risk_free : &@yield.YieldTermStructure = process.risk_free_rate().get()
  process.s0().get().value() *
  @yield.YieldTermStructure::discount_time(dividend, time, extrapolate=true) /
  @yield.YieldTermStructure::discount_time(risk_free, time, extrapolate=true)
}

///|
/// Implied Black variance, matching QuantLib's protected implementation hook.
pub impl @curvebase.TermStructure for HestonBlackVolSurface with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for HestonBlackVolSurface with fn max_date(
  self,
) {
  @time.Date::max_date()
}

///|
pub impl @observe.Observable for HestonBlackVolSurface with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @volatility.VolatilityTermStructure for HestonBlackVolSurface with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for HestonBlackVolSurface with fn min_strike(
  self,
) {
  0.0
}

///|
pub impl @volatility.VolatilityTermStructure for HestonBlackVolSurface with fn max_strike(
  self,
) {
  @base.QL_MAX_REAL
}

///|
pub impl @equityfx.BlackVolTermStructure for HestonBlackVolSurface with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @equityfx.BlackVolTermStructure for HestonBlackVolSurface with fn atm_level(
  self,
  time,
) raise @base.QlError {
  HestonBlackVolSurface::atm_level(self, time)
}

///|
pub impl @equityfx.BlackVolTermStructure for HestonBlackVolSurface with fn black_variance_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let volatility = HestonBlackVolSurface::black_vol_impl(self, time, strike)
  volatility * volatility * time
}

///|
fn HestonBlackVolSurface::black_vol_impl(
  self : HestonBlackVolSurface,
  time : Double,
  strike : Double,
) -> Double raise @base.QlError {
  let model = self.heston_model_.get()
  let engine = @heston_engine.AnalyticHestonEngine::with_integration(
    model,
    self.cpx_log_formula_,
    self.integration_,
  )
  let process = model.process()
  let risk_free : &@yield.YieldTermStructure = process.risk_free_rate().get()
  let dividend : &@yield.YieldTermStructure = process.dividend_yield().get()
  let discount = @yield.YieldTermStructure::discount_time(
    risk_free,
    time,
    extrapolate=true,
  )
  let forward = process.s0().get().value() *
    @yield.YieldTermStructure::discount_time(dividend, time, extrapolate=true) /
    discount
  let option_type = if forward > strike {
    @valuation.Put
  } else {
    @valuation.Call
  }
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  let npv = @base.ql_wrap(fn() raise {
    engine.price_vanilla_payoff(payoff, time)
  })
  let theta = @base.ql_wrap(fn() raise { model.theta() })
  if npv <= 0.0 {
    theta.sqrt()
  } else {
    let solver = @solvers1d.Brent::new()
    solver.set_max_evaluations(10000)
    let function : &@solvers1d.SolverFunction = HestonBlackValue::{
      option_type,
      strike,
      forward,
      maturity: time,
      discount,
      npv,
    }
    @base.ql_wrap(fn() raise {
      solver.solve_with_step(function, @base.QL_EPSILON, theta.sqrt(), 0.01)
    })
  }
}

///|
pub impl @equityfx.BlackVolTermStructure for HestonBlackVolSurface with fn black_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  HestonBlackVolSurface::black_vol_impl(self, time, strike)
}
