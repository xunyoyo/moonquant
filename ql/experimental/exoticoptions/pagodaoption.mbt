// Ported from QuantLib v1.44 ql/experimental/exoticoptions/pagodaoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/pagodaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Roofed arithmetic Asian option on a basket of assets.
pub struct PagodaOption {
  option : @instruments.MultiAssetOption
  priv fixing_dates : Array[@time.Date]
  // Protected in QuantLib.
  roof : Double
  fraction : Double
}

///|
pub fn PagodaOption::new(
  fixing_dates : Array[@time.Date],
  roof : Double,
  fraction : Double,
) -> Self raise @base.QlError {
  let maturity = match fixing_dates.last() {
    Some(date) => date
    None => @base.ql_fail("no fixingDates given")
  }
  let payoff = @instruments.NullPayoff::new()
  let exercise = @valuation.EuropeanExercise::new(maturity)
  {
    option: @instruments.MultiAssetOption::new(payoff, exercise),
    fixing_dates: fixing_dates.copy(),
    roof,
    fraction,
  }
}

///|
/// Returns the fixing dates held in the protected QuantLib member.
pub fn PagodaOption::fixing_dates(self : Self) -> Array[@time.Date] {
  self.fixing_dates.copy()
}

///|
pub(all) struct PagodaOptionArguments {
  base_arguments : @valuation.OptionArguments
  mut fixing_dates : Array[@time.Date]
  mut roof : Double?
  mut fraction : Double?
}

///|
pub fn PagodaOptionArguments::new() -> Self {
  {
    base_arguments: @valuation.OptionArguments::new(),
    fixing_dates: [],
    roof: None,
    fraction: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for PagodaOptionArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.base_arguments)
  @base.ql_require(!self.fixing_dates.is_empty(), "no fixingDates given")
  @base.ql_require(
    !@base.is_null(self.roof.unwrap_or(@base.null())),
    "no roof given",
  )
  @base.ql_require(
    !@base.is_null(self.fraction.unwrap_or(@base.null())),
    "no fraction given",
  )
}

///|
pub fn PagodaOption::setup_arguments(
  self : Self,
  arguments : PagodaOptionArguments,
) -> Unit {
  self.option.setup_arguments(arguments.base_arguments)
  arguments.fixing_dates = self.fixing_dates.copy()
  arguments.roof = Some(self.roof)
  arguments.fraction = Some(self.fraction)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait PagodaOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    PagodaOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
}

///|
pub fn PagodaOption::set_pricing_engine(
  self : Self,
  engine : &PagodaOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    PagodaOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for PagodaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for PagodaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for PagodaOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for PagodaOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for PagodaOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}
