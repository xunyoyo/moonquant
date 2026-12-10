// Ported from QuantLib v1.44 ql/pricingengines/bond/riskybondengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/bond/riskybondengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2021 Lew Wei Hao

///|
pub struct RiskyBondEngine {
  priv core : @valuation.GenericEngine[BondArguments, BondResults]
  priv default_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure]
  priv recovery_rate_ : Double
  priv yield_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn RiskyBondEngine::new(
  default_ts : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  yield_ts : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    BondArguments::new(),
    BondResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(default_ts),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(yield_ts),
  )
  {
    core,
    default_curve: default_ts,
    recovery_rate_: recovery_rate,
    yield_curve: yield_ts,
  }
}

///|
pub fn RiskyBondEngine::defaultTS(
  self : Self,
) -> @observe.Handle[&@credit.DefaultProbabilityTermStructure] {
  self.default_curve
}

///|
pub fn RiskyBondEngine::recoveryRate(self : Self) -> Double {
  self.recovery_rate_
}

///|
pub fn RiskyBondEngine::yieldTS(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.yield_curve
}

///|
pub fn RiskyBondEngine::calculate(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.default_curve.empty(),
    "default term structure handle is empty",
  )
  @base.ql_require(
    !self.yield_curve.empty(),
    "yield term structure handle is empty",
  )
  let default_curve = self.default_curve.get()
  let yield_curve = self.yield_curve.get()
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  let npv_date = @curvebase.TermStructure::reference_date(yield_curve)
  let start_date = @core.CashFlows::startDate(arguments.cashflows)
  let mut d1 = if npv_date > start_date { npv_date } else { start_date }
  let mut npv = 0.0
  let mut settlement_value = 0.0
  for cf in arguments.cashflows {
    let d2 = @observe.Event::date(cf)
    if d2 > npv_date {
      let weighted_amount = @core.CashFlow::amount(cf) *
        @credit.DefaultProbabilityTermStructure::survival_probability(
          default_curve, d2,
        )
      let discounted_amount = weighted_amount *
        @yield.YieldTermStructure::discount(yield_curve, d2)
      npv = npv + discounted_amount
      if d2 > arguments.settlement_date {
        settlement_value = settlement_value + discounted_amount
      }
      match @core.CashFlow::as_coupon(cf) {
        Some(coupon) => {
          let default_date = d1.add_days(d2.days_since(d1) / 2)
          let weighted_recovery = @core.Coupon::nominal(coupon) *
            self.recovery_rate_ *
            (
              @credit.DefaultProbabilityTermStructure::survival_probability(
                default_curve, d1,
              ) -
              @credit.DefaultProbabilityTermStructure::survival_probability(
                default_curve, d2,
              )
            )
          let discounted_recovery = weighted_recovery *
            @yield.YieldTermStructure::discount(yield_curve, default_date)
          npv = npv + discounted_recovery
          if d2 > arguments.settlement_date {
            settlement_value = settlement_value + discounted_recovery
          }
          d1 = d2
        }
        None => ()
      }
    }
  }
  results.instrument_results.set_values(value=npv, valuation_date=npv_date)
  results.settlement_value = Some(
    settlement_value /
    @yield.YieldTermStructure::discount(yield_curve, arguments.settlement_date),
  )
}

///|
pub impl BondEngine for RiskyBondEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for RiskyBondEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for RiskyBondEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for RiskyBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
