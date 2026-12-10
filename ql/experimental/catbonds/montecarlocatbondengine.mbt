// Ported from QuantLib v1.44 ql/experimental/catbonds/montecarlocatbondengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/catbonds/montecarlocatbondengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Grzegorz Andruszkiewicz

///|
/// Monte Carlo pricing engine for catastrophe bonds.
pub struct MonteCarloCatBondEngine {
  priv core : @valuation.GenericEngine[CatBondArguments, CatBondResults]
  priv cat_risk : &CatRisk
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv include_settlement_date_flows : Bool?
}

///|
/// Read-only view of the engine's discount curve handle.
pub struct CatBondDiscountCurve {
  priv handle : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn CatBondDiscountCurve::from_handle(
  handle : @observe.Handle[&@yield.YieldTermStructure],
) -> CatBondDiscountCurve {
  { handle, }
}

///|
pub fn CatBondDiscountCurve::empty(self : CatBondDiscountCurve) -> Bool {
  self.handle.empty()
}

///|
pub fn CatBondDiscountCurve::get(
  self : CatBondDiscountCurve,
) -> &@yield.YieldTermStructure raise @base.QlError {
  self.handle.get()
}

///|
pub impl @observe.Observable for CatBondDiscountCurve with fn node(self) {
  @observe.Observable::node(self.handle)
}

///|
pub fn MonteCarloCatBondEngine::new(
  cat_risk : &CatRisk,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  include_settlement_date_flows? : Bool,
) -> MonteCarloCatBondEngine raise @base.QlError {
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None =>
      @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
        @observe.Observable::node(curve)
      })
  }
  let core = @valuation.GenericEngine::new(
    CatBondArguments::new(),
    CatBondResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(discount_curve),
  )
  { core, cat_risk, discount_curve, include_settlement_date_flows, }
}

///|
pub fn MonteCarloCatBondEngine::calculate(
  self : MonteCarloCatBondEngine,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.discount_curve.empty(),
    "discounting term structure handle is empty",
  )
  let curve = self.discount_curve.get()
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  let valuation_date = @curvebase.TermStructure::reference_date(curve)
  let include_reference_date_flows = self.include_settlement_date_flows.unwrap_or(
    @observe.Settings::current().include_reference_date_events(),
  )
  let loss_probability = @ref.Ref::new(0.0)
  let exhaustion_probability = @ref.Ref::new(0.0)
  let expected_loss = @ref.Ref::new(0.0)
  let value = self.npv(
    include_reference_date_flows, valuation_date, valuation_date, loss_probability,
    exhaustion_probability, expected_loss,
  )
  @valuation.InstrumentEngineResults::instrument_results(results.bond_results).set_values(
    value~,
    valuation_date~,
  )
  results.loss_probability = loss_probability.val
  results.exhaustion_probability = exhaustion_probability.val
  results.expected_loss = expected_loss.val
  let settlement_value = if !include_reference_date_flows &&
    valuation_date == arguments.bond_arguments.settlement_date {
    value
  } else {
    self.npv(
      include_reference_date_flows,
      arguments.bond_arguments.settlement_date,
      arguments.bond_arguments.settlement_date,
      loss_probability,
      exhaustion_probability,
      expected_loss,
    )
  }
  results.bond_results.settlement_value = Some(settlement_value)
}

///|
/// C++ protected helper used to value one cash flow along a catastrophe path.
pub fn MonteCarloCatBondEngine::cashFlowRiskyValue(
  self : MonteCarloCatBondEngine,
  cashflow : &@core.CashFlow,
  notional_path : NotionalPath,
) -> Double raise @base.QlError {
  @core.CashFlow::amount(cashflow) *
  notional_path.notionalRate(@observe.Event::date(cashflow))
}

///|
/// C++ protected helper used to discount surviving cash flows for one path.
pub fn MonteCarloCatBondEngine::pathNpv(
  self : MonteCarloCatBondEngine,
  include_settlement_date_flows : Bool,
  settlement_date : @time.Date,
  notional_path : NotionalPath,
) -> Double raise @base.QlError {
  let cashflows = self.core.get_arguments().bond_arguments.cashflows
  let mut total_npv = 0.0
  for cashflow in cashflows {
    if !@core.CashFlow::has_occurred(
        cashflow,
        ref_date=settlement_date,
        include_ref_date=Some(include_settlement_date_flows),
      ) {
      let amount = self.cashFlowRiskyValue(cashflow, notional_path)
      total_npv += amount *
        @yield.YieldTermStructure::discount(
          self.discount_curve.get(),
          @observe.Event::date(cashflow),
        )
    }
  }
  total_npv
}

///|
/// C++ protected helper that averages up to 10,000 simulated catastrophe paths.
pub fn MonteCarloCatBondEngine::npv(
  self : MonteCarloCatBondEngine,
  include_settlement_date_flows : Bool,
  settlement_date : @time.Date,
  npv_date : @time.Date,
  loss_probability : Ref[Double],
  exhaustion_probability : Ref[Double],
  expected_loss : Ref[Double],
) -> Double raise @base.QlError {
  let maximum_paths = 10000
  loss_probability.val = 0.0
  exhaustion_probability.val = 0.0
  expected_loss.val = 0.0
  let arguments = self.core.get_arguments()
  if arguments.bond_arguments.cashflows.is_empty() {
    return 0.0
  }
  let settlement_date = if @base.is_null(settlement_date) {
    match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
  } else {
    settlement_date
  }
  let npv_date = if @base.is_null(npv_date) {
    settlement_date
  } else {
    npv_date
  }
  let cashflows = arguments.bond_arguments.cashflows
  let effective_date = if arguments.start_date > settlement_date {
    arguments.start_date
  } else {
    settlement_date
  }
  let maturity_date = @observe.Event::date(cashflows[cashflows.length() - 1])
  let simulation = self.cat_risk.newSimulation(effective_date, maturity_date)
  let events_path : Array[(@time.Date, Double)] = []
  let notional_path = NotionalPath::new()
  let risk_free_npv = self.pathNpv(
    include_settlement_date_flows, settlement_date, notional_path,
  )
  let mut total_npv = 0.0
  let mut path_count = 0
  while CatSimulation::nextPath(simulation, events_path) &&
        path_count < maximum_paths {
    NotionalRisk::updatePath(
      arguments.notional_risk.unwrap(),
      events_path,
      notional_path,
    )
    let loss = notional_path.loss()
    if loss > 0.0 {
      total_npv += self.pathNpv(
        include_settlement_date_flows, settlement_date, notional_path,
      )
      loss_probability.val += 1.0
      if loss == 1.0 {
        exhaustion_probability.val += 1.0
      }
      expected_loss.val += loss
    } else {
      total_npv += risk_free_npv
    }
    path_count += 1
  }
  loss_probability.val /= path_count.to_double()
  exhaustion_probability.val /= path_count.to_double()
  expected_loss.val /= path_count.to_double()
  total_npv /
  (
    path_count.to_double() *
    @yield.YieldTermStructure::discount(self.discount_curve.get(), npv_date)
  )
}

///|
pub fn MonteCarloCatBondEngine::discountCurve(
  self : MonteCarloCatBondEngine,
) -> CatBondDiscountCurve {
  CatBondDiscountCurve::from_handle(self.discount_curve)
}

///|
pub impl CatBondEngine for MonteCarloCatBondEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for MonteCarloCatBondEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MonteCarloCatBondEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MonteCarloCatBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
