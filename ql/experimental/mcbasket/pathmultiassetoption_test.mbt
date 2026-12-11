///|
struct TestPathOption {
  base : @mcbasket.PathMultiAssetOptionBase
  dates : Array[@time.Date]
  payoff : &@mcbasket.PathPayoff
  expires_early : Bool
}

///|
impl @observe.Observable for TestPathOption with fn node(self) {
  self.base.instrument.node()
}

///|
impl @valuation.Instrument for TestPathOption with fn base(self) {
  self.base.instrument
}

///|
impl @valuation.Instrument for TestPathOption with fn is_expired(self) raise {
  self.expires_early ||
  @mcbasket.PathMultiAssetOption::is_path_option_expired(self)
}

///|
impl @valuation.Instrument for TestPathOption with fn setup_expired(self) {
  if self.expires_early {
    self.base.set_results(@valuation.InstrumentResults::new(value=2.0))
  } else {
    @mcbasket.PathMultiAssetOption::setup_expired_path_option(self)
  }
}

///|
impl @mcbasket.PathMultiAssetOption for TestPathOption with fn path_multi_asset_option_base(
  self,
) {
  self.base
}

///|
impl @mcbasket.PathMultiAssetOption for TestPathOption with fn path_payoff(self) {
  self.payoff
}

///|
impl @mcbasket.PathMultiAssetOption for TestPathOption with fn fixing_dates(
  self,
) {
  self.dates
}

///|
struct TestPathOptionEngine {
  core : @valuation.GenericEngine[
    @mcbasket.PathMultiAssetOptionArguments,
    @mcbasket.PathMultiAssetOptionResults,
  ]
  valuation_date : @time.Date
  marks : Array[Double]
}

///|
impl @observe.Observable for TestPathOptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for TestPathOptionEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestPathOptionEngine with fn calculate(
  self,
) {
  let results = self.core.get_results().instrument_results
  results.set_values(
    value=10.0,
    error_estimate=0.2,
    valuation_date=self.valuation_date,
  )
  results.additional_results.set("marks", @valuation.Vector(self.marks))
}

///|
impl @mcbasket.PathMultiAssetOptionEngine for TestPathOptionEngine with fn core(
  self,
) {
  self.core
}

///|
test "mcbasket expiry preserves the prior engine results and copies fixing dates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let fixing = today.add_days(1)
    let tomorrow = today.add_days(2)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [fixing],
      payoff,
      expires_early: false,
    }
    let arguments = @mcbasket.PathMultiAssetOptionArguments::new()
    let engine : TestPathOptionEngine = {
      core: @valuation.GenericEngine::new(
        arguments,
        @mcbasket.PathMultiAssetOptionResults::new(),
      ),
      valuation_date: today,
      marks: [1.0],
    }
    @mcbasket.set_path_multi_asset_option_engine(option, engine)
    assert_eq(@valuation.Instrument::npv(option), 10.0)
    arguments.fixing_dates[0] = tomorrow
    assert_eq(option.dates[0], fixing)
    engine.marks[0] = 9.0
    engine.core.reset()
    @observe.Settings::set(evaluation_date=Some(tomorrow))
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    assert_eq(@valuation.Instrument::error_estimate(option), 0.2)
    assert_eq(@valuation.Instrument::valuation_date(option), today)
    guard! @valuation.Instrument::result(option, "marks")
      is @valuation.Vector(marks)
    assert_eq(marks, [1.0])
  })
}

///|
test "mcbasket expiry preserves direct instrument results" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expired_date = today.add_days(2)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [today.add_days(1)],
      payoff,
      expires_early: false,
    }
    option.base.instrument.set_results(
      @valuation.InstrumentResults::new(
        value=17.0,
        error_estimate=0.4,
        valuation_date=today,
        additional_results={ "marks": @valuation.Vector([3.0, 4.0]) },
      ),
    )
    @observe.Settings::set(evaluation_date=Some(expired_date))
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    assert_eq(@valuation.Instrument::error_estimate(option), 0.4)
    assert_eq(@valuation.Instrument::valuation_date(option), today)
    guard! @valuation.Instrument::result(option, "marks")
      is @valuation.Vector(marks)
    assert_eq(marks, [3.0, 4.0])
  })
}

///|
test "mcbasket expiry preserves custom engine fetch results" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expired_date = today.add_days(2)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [today.add_days(1)],
      payoff,
      expires_early: false,
    }
    let engine : TestPathOptionEngine = {
      core: @valuation.GenericEngine::new(
        @mcbasket.PathMultiAssetOptionArguments::new(),
        @mcbasket.PathMultiAssetOptionResults::new(),
      ),
      valuation_date: today,
      marks: [6.0],
    }
    let binding = @valuation.EngineBinding::new(
      engine,
      engine.core,
      fn(arguments) {
        @mcbasket.PathMultiAssetOption::setup_arguments(option, arguments)
      },
      fn(_) {
        option.base.instrument.set_results(
          @valuation.InstrumentResults::new(
            value=13.0,
            error_estimate=0.5,
            valuation_date=today.add_days(-1),
            additional_results={ "marks": @valuation.Vector([8.0]) },
          ),
        )
      },
    )
    @valuation.Instrument::set_pricing_engine(option, Some(binding))
    assert_eq(@valuation.Instrument::npv(option), 13.0)
    @observe.Settings::set(evaluation_date=Some(expired_date))
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    assert_eq(@valuation.Instrument::error_estimate(option), 0.5)
    assert_eq(@valuation.Instrument::valuation_date(option), today.add_days(-1))
    guard! @valuation.Instrument::result(option, "marks")
      is @valuation.Vector(marks)
    assert_eq(marks, [8.0])
  })
}

///|
test "mcbasket option views use the instrument expiry overrides" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
    let option : &@mcbasket.PathMultiAssetOption = TestPathOption::{
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [today.add_days(1)],
      payoff,
      expires_early: true,
    }
    let instrument : &@valuation.Instrument = option
    assert_false(@mcbasket.PathMultiAssetOption::is_path_option_expired(option))
    assert_true(@valuation.Instrument::is_expired(option))
    assert_true(@valuation.Instrument::is_expired(instrument))
    assert_eq(@valuation.Instrument::npv(option), 2.0)
    assert_eq(@valuation.Instrument::npv(instrument), 2.0)
  })
}
