// Ported from QuantLib v1.44 ql/experimental/finitedifferences/vanillavppoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/vanillavppoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
priv struct IdenticalPayoff {}

///|
impl @valuation.Payoff for IdenticalPayoff with fn name(_) {
  "IdenticalPayoff"
}

///|
impl @valuation.Payoff for IdenticalPayoff with fn description(self) {
  @valuation.Payoff::name(self)
}

///|
impl @valuation.Payoff for IdenticalPayoff with fn evaluate(_, price) {
  price
}

///|
pub struct VanillaVPPOption {
  priv option_ : @instruments.MultiAssetOption
  heat_rate_ : Double
  p_min_ : Double
  p_max_ : Double
  t_min_up_ : Int32
  t_min_down_ : Int32
  start_up_fuel_ : Double
  start_up_fix_cost_ : Double
  n_starts_ : Int32
  n_running_hours_ : Int32
}

///|
pub fn VanillaVPPOption::new(
  heat_rate : Double,
  p_min : Double,
  p_max : Double,
  t_min_up : Int32,
  t_min_down : Int32,
  start_up_fuel : Double,
  start_up_fix_cost : Double,
  exercise : @options.SwingExercise,
  n_starts~ : Int32 = @base.null(),
  n_running_hours~ : Int32 = @base.null(),
) -> VanillaVPPOption raise @base.QlError {
  let payoff : &@valuation.Payoff = @options.AverageBasketPayoff::new(
    IdenticalPayoff::{ },
    @linear_algebra.QlArray::from_iter([1.0, -heat_rate].iter()),
  )
  let option = @instruments.MultiAssetOption::new(payoff, exercise)
  {
    option_: option,
    heat_rate_: heat_rate,
    p_min_: p_min,
    p_max_: p_max,
    t_min_up_: t_min_up,
    t_min_down_: t_min_down,
    start_up_fuel_: start_up_fuel,
    start_up_fix_cost_: start_up_fix_cost,
    n_starts_: n_starts,
    n_running_hours_: n_running_hours,
  }
}

///|
pub fn VanillaVPPOption::isExpired(self : VanillaVPPOption) -> Bool raise {
  @valuation.Instrument::is_expired(self.option_)
}

///|
pub impl @observe.Observable for VanillaVPPOption with fn node(self) {
  @observe.Observable::node(self.option_)
}

///|
pub impl @valuation.Instrument for VanillaVPPOption with fn base(self) {
  @valuation.Instrument::base(self.option_)
}

///|
pub impl @valuation.Instrument for VanillaVPPOption with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for VanillaVPPOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option_)
}

///|
pub impl @valuation.OptionInstrument for VanillaVPPOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option_)
}

///|
pub extend VanillaVPPOption with @valuation.Instrument::{npv}

///|
/// K0035 maps the C++ argument downcast to a statically typed engine family.
pub(open) trait VanillaVPPOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    VanillaVPPOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
}

///|
pub fn VanillaVPPOption::set_pricing_engine(
  self : VanillaVPPOption,
  engine : &VanillaVPPOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    engine.core(),
    fn(arguments) { self.setupArguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub fn VanillaVPPOption::fetch_results(
  self : VanillaVPPOption,
  results : @instruments.MultiAssetOptionResults,
) -> Unit {
  self.option_.fetch_results(results)
}

///|
pub fn VanillaVPPOption::delta(self : VanillaVPPOption) -> Double raise {
  self.option_.delta()
}

///|
pub fn VanillaVPPOption::gamma(self : VanillaVPPOption) -> Double raise {
  self.option_.gamma()
}

///|
pub fn VanillaVPPOption::theta(self : VanillaVPPOption) -> Double raise {
  self.option_.theta()
}

///|
pub fn VanillaVPPOption::vega(self : VanillaVPPOption) -> Double raise {
  self.option_.vega()
}

///|
pub fn VanillaVPPOption::rho(self : VanillaVPPOption) -> Double raise {
  self.option_.rho()
}

///|
pub fn VanillaVPPOption::dividend_rho(self : VanillaVPPOption) -> Double raise {
  self.option_.dividend_rho()
}

///|
pub fn VanillaVPPOption::setupArguments(
  self : VanillaVPPOption,
  arguments : VanillaVPPOptionArguments,
) -> Unit {
  @instruments.MultiAssetOption::setup_arguments(
    self.option_,
    arguments.base_arguments_,
  )
  arguments.heatRate = Some(self.heat_rate_)
  arguments.pMin = Some(self.p_min_)
  arguments.pMax = Some(self.p_max_)
  arguments.tMinUp = Some(self.t_min_up_)
  arguments.tMinDown = Some(self.t_min_down_)
  arguments.startUpFuel = Some(self.start_up_fuel_)
  arguments.startUpFixCost = Some(self.start_up_fix_cost_)
  arguments.nStarts = Some(self.n_starts_)
  arguments.nRunningHours = Some(self.n_running_hours_)
}

///|
pub(all) struct VanillaVPPOptionArguments {
  base_arguments_ : @valuation.OptionArguments
  mut heatRate : Double?
  mut pMin : Double?
  mut pMax : Double?
  mut tMinUp : Int32?
  mut tMinDown : Int32?
  mut startUpFuel : Double?
  mut startUpFixCost : Double?
  mut nStarts : Int32?
  mut nRunningHours : Int32?
}

///|
pub fn VanillaVPPOptionArguments::new() -> VanillaVPPOptionArguments {
  {
    base_arguments_: @valuation.OptionArguments::new(),
    heatRate: None,
    pMin: None,
    pMax: None,
    tMinUp: None,
    tMinDown: None,
    startUpFuel: None,
    startUpFixCost: None,
    nStarts: None,
    nRunningHours: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for VanillaVPPOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(
    self.base_arguments_.exercise is Some(_),
    "no exercise given",
  )
  let starts_is_null = match self.nStarts {
    Some(n) => @base.is_null(n)
    None => true
  }
  let hours_is_null = match self.nRunningHours {
    Some(n) => @base.is_null(n)
    None => true
  }
  @base.ql_require(
    starts_is_null || hours_is_null,
    "either a start limit or fuel limit is supported",
  )
}
