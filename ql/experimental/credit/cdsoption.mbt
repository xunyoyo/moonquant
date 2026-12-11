// Ported from QuantLib v1.44 ql/experimental/credit/cdsoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/cdsoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Stamm
// Copyright (C) 2009 Jose Aparicio

///|
/// CDS option arguments combine the CDS and option engine inputs.
pub(all) struct CdsOptionArguments {
  mut cds : @instruments_credit.CreditDefaultSwapArguments
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut swap : @instruments_credit.CreditDefaultSwap?
  mut knocks_out : Bool
}

///|
pub fn CdsOptionArguments::new() -> Self {
  {
    cds: @instruments_credit.CreditDefaultSwapArguments::new(),
    payoff: None,
    exercise: None,
    swap: None,
    knocks_out: true,
  }
}

///|
pub fn CdsOptionArguments::validate(self : Self) -> Unit raise @base.QlError {
  @instruments_credit.CreditDefaultSwapArguments::validate(self.cds)
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.swap is Some(_), "CDS not set")
}

///|
pub impl @valuation.PricingEngineArguments for CdsOptionArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub(all) struct CdsOptionResults {
  mut instrument_results : @valuation.InstrumentResults
  mut risky_annuity : Double?
}

///|
pub fn CdsOptionResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    risky_annuity: None,
  }
}

///|
pub fn CdsOptionResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.instrument_results)
  self.risky_annuity = None
}

///|
pub impl @valuation.PricingEngineResults for CdsOptionResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for CdsOptionResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
pub(open) trait CdsOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CdsOptionArguments,
    CdsOptionResults,
  ]
}

///|
/// CDS option instrument corresponding to QuantLib's CdsOption.
pub struct CdsOption {
  option : @valuation.OptionBase
  swap : @instruments_credit.CreditDefaultSwap
  knocks_out : Bool
  mut risky_annuity : Double?
}

///|
pub fn CdsOption::new(
  swap : @instruments_credit.CreditDefaultSwap,
  exercise : &@valuation.Exercise,
  knocks_out? : Bool,
) -> Self raise @base.QlError {
  let knocks_out = knocks_out.unwrap_or(true)
  @base.ql_require(
    @instruments_credit.CreditDefaultSwap::side(swap) is @base.Buyer ||
    knocks_out,
    "receiver CDS options must knock out",
  )
  @base.ql_require(
    @instruments_credit.CreditDefaultSwap::upfront(swap) is None,
    "underlying must be running-spread only",
  )
  let payoff = @instruments_base.NullPayoff::new()
  let option = @valuation.OptionBase::new(payoff, exercise)
  @valuation.InstrumentBase::node(option.instrument_base()).register_with(
    @observe.Observable::node(swap),
  )
  { option, swap, knocks_out, risky_annuity: None, }
}

///|
pub fn CdsOption::atmRate(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @instruments_credit.CreditDefaultSwap::fairSpread(self.swap)
  })
}

///|
pub fn CdsOption::isExpired(self : Self) -> Bool raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::is_expired(self) })
}

///|
pub fn CdsOption::riskyAnnuity(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    self.risky_annuity is Some(value) && !@base.is_null(value),
    "risky annuity not provided",
  )
  self.risky_annuity.unwrap()
}

///|
pub fn CdsOption::impliedVolatility(
  self : Self,
  target_value : Double,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  probability : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  accuracy? : Double,
  max_evaluations? : Int32,
  min_vol? : Double,
  max_vol? : Double,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    !@base.ql_wrap(fn() raise { @valuation.Instrument::is_expired(self) }),
    "instrument expired",
  )
  let accuracy = accuracy.unwrap_or(1.0e-4)
  let max_evaluations = max_evaluations.unwrap_or(100)
  let min_vol = min_vol.unwrap_or(1.0e-7)
  let max_vol = max_vol.unwrap_or(4.0)
  let helper = CdsOptionImpliedVolatility::{
    option: self,
    term_structure,
    probability,
    recovery_rate,
    target_value,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_evaluations)
  @base.ql_wrap(fn() raise {
    solver.solve_with_bracket(helper, accuracy, 0.10, min_vol, max_vol)
  })
}

///|
struct CdsOptionImpliedVolatility {
  option : CdsOption
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  probability : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure]
  recovery_rate : Double
  target_value : Double
}

///|
impl @solvers1d.SolverFunction for CdsOptionImpliedVolatility with fn value(
  self,
  volatility,
) raise {
  let engine = BlackCdsOptionEngine::new(
    self.probability,
    self.recovery_rate,
    self.term_structure,
    @quotes.make_quote_handle(volatility),
  )
  let args = CdsOptionEngine::core(engine).get_arguments()
  self.option.setupArguments(args)
  @valuation.AbstractPricingEngine::calculate(engine)
  let results = CdsOptionEngine::core(engine).get_results()
  results.instrument_results.value.unwrap_or(0.0) - self.target_value
}

///|
impl @solvers1d.SolverFunction for CdsOptionImpliedVolatility with fn derivative(
  _,
  _,
) {
  None
}

///|
pub fn CdsOption::underlyingSwap(
  self : Self,
) -> @instruments_credit.CreditDefaultSwap {
  self.swap
}

///|
pub fn CdsOption::setupArguments(
  self : Self,
  arguments : CdsOptionArguments,
) -> Unit {
  @instruments_credit.CreditDefaultSwap::setupArguments(
    self.swap,
    arguments.cds,
  )
  arguments.payoff = Some(self.option.payoff())
  arguments.exercise = Some(self.option.exercise())
  arguments.swap = Some(self.swap)
  arguments.knocks_out = self.knocks_out
}

///|
pub impl @valuation.OptionInstrument for CdsOption with fn option_base(self) {
  self.option
}

///|
pub impl @observe.Observable for CdsOption with fn node(self) {
  @valuation.InstrumentBase::node(self.option.instrument_base())
}

///|
pub impl @valuation.Instrument for CdsOption with fn base(self) {
  self.option.instrument_base()
}

///|
pub impl @valuation.Instrument for CdsOption with fn is_expired(self) raise {
  let dates = @valuation.Exercise::dates(
    @valuation.OptionBase::exercise(self.option),
  )
  @base.ql_require(dates.length() > 0, "exercise dates not set")
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(dates[dates.length() - 1]),
  )
}

///|
pub impl @valuation.Instrument for CdsOption with fn setup_expired(self) {
  // Initialize the Instrument results directly to avoid redispatch (K0068).
  self.option
  .instrument_base()
  .set_results(@valuation.InstrumentResults::new(value=0.0, error_estimate=0.0))
  self.risky_annuity = Some(0.0)
}

///|
pub fn CdsOption::set_pricing_engine(
  self : Self,
  engine : &CdsOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CdsOptionEngine::core(engine),
    arguments => self.setupArguments(arguments),
    results => {
      self.risky_annuity = results.risky_annuity
      @valuation.InstrumentBase::set_results(
        self.option.instrument_base(),
        results.instrument_results,
      )
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
