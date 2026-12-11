// Ported from QuantLib v1.44 ql/experimental/credit/blackcdsoptionengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/blackcdsoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Stamm
// Copyright (C) 2009 Jose Aparicio

///|
/// Black formula engine for CDS options.
pub struct BlackCdsOptionEngine {
  core : @valuation.GenericEngine[CdsOptionArguments, CdsOptionResults]
  probability : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure]
  recovery_rate : Double
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  volatility : @observe.Handle[&@quotes.Quote]
}

///|
pub fn BlackCdsOptionEngine::new(
  probability : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    CdsOptionArguments::new(),
    CdsOptionResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(probability))
  node.register_with(@observe.Observable::node(term_structure))
  node.register_with(@observe.Observable::node(volatility))
  { core, probability, recovery_rate, term_structure, volatility, }
}

///|
pub fn BlackCdsOptionEngine::termStructure(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.term_structure
}

///|
pub fn BlackCdsOptionEngine::volatility(
  self : Self,
) -> @observe.Handle[&@quotes.Quote] {
  self.volatility
}

///|
pub impl CdsOptionEngine for BlackCdsOptionEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for BlackCdsOptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCdsOptionEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCdsOptionEngine with fn calculate(
  self,
) raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  calculate_black_cds_option(
    arguments,
    results,
    self.probability,
    self.recovery_rate,
    self.term_structure,
    self.volatility,
  )
}

///|
fn calculate_black_cds_option(
  arguments : CdsOptionArguments,
  results : CdsOptionResults,
  probability : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
) -> Unit raise @base.QlError {
  arguments.validate()
  let swap = arguments.swap.unwrap()
  let exercise = arguments.exercise.unwrap()
  let maturity_date = @observe.Event::date(arguments.cds.leg[0])
  let exercise_date = @valuation.Exercise::date_at(exercise, 0)
  @base.ql_require(
    maturity_date > exercise_date,
    "Underlying CDS should start after option maturity",
  )
  let ts = term_structure.get()
  let settlement = @curvebase.TermStructure::reference_date(ts)
  let spot_forward_spread = @base.ql_wrap(fn() raise {
    @instruments_credit.CreditDefaultSwap::fairSpread(swap)
  })
  let swap_spread = @instruments_credit.CreditDefaultSwap::runningSpread(swap)
  let coupon_leg_npv = @base.ql_wrap(fn() raise {
    @instruments_credit.CreditDefaultSwap::couponLegNPV(swap)
  })
  let risky_annuity = (coupon_leg_npv / swap_spread).abs()
  results.risky_annuity = Some(risky_annuity)
  let time = @time.DayCounter::year_fraction(
    @curvebase.TermStructure::day_counter(ts),
    settlement,
    exercise_date,
  )
  let std_dev = @quotes.Quote::value(volatility.get()) * time.sqrt()
  let side = arguments.cds.side.unwrap()
  let call_put = if side is @base.Buyer {
    @valuation.Call
  } else {
    @valuation.Put
  }
  let value = @formulas.black_formula(
    call_put,
    swap_spread,
    spot_forward_spread,
    std_dev,
    discount=risky_annuity,
  )
  let value = if side is @base.Buyer && !arguments.knocks_out {
    let default_probability = @credit_ts.DefaultProbabilityTermStructure::default_probability(
      probability.get(),
      exercise_date,
    )
    let discount = @yield.YieldTermStructure::discount(ts, exercise_date)
    value +
    @instruments_credit.CreditDefaultSwap::notional(swap) *
    (1.0 - recovery_rate) *
    default_probability *
    discount
  } else {
    value
  }
  results.instrument_results.set_values(value~)
}
