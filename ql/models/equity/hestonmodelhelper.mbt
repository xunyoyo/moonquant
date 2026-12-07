// Ported from QuantLib v1.44 ql/models/equity/hestonmodelhelper.hpp.
// Ported from QuantLib v1.44 ql/models/equity/hestonmodelhelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers

///|
/// Calibration helper for a European option under the Heston model.
pub struct HestonModelHelper {
  priv helper_base : @models.BlackCalibrationHelperBase
  priv maturity_ : @time.Period
  priv calendar_ : @time.Calendar
  priv s0_ : @observe.Handle[&@quotes.Quote]
  priv strike_price_ : Double
  priv risk_free_rate_ : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_yield_ : @observe.Handle[&@yield.YieldTermStructure]
  priv mut exercise_date_ : @time.Date?
  priv mut tau_ : Double
  priv mut option_type_ : @valuation.OptionType
  priv mut option_ : @options.VanillaOption?
}

///|
/// Creates a helper from a constant spot value.
pub fn HestonModelHelper::new(
  maturity : @time.Period,
  calendar : @time.Calendar,
  s0 : Double,
  strike_price : Double,
  volatility : @observe.Handle[&@quotes.Quote],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
) -> HestonModelHelper raise @base.QlError {
  HestonModelHelper::with_quote(
    maturity,
    calendar,
    @quotes.make_quote_handle(s0),
    strike_price,
    volatility,
    risk_free_rate,
    dividend_yield,
    error_type~,
  )
}

///|
/// Creates a helper from an observable spot quote.
pub fn HestonModelHelper::with_quote(
  maturity : @time.Period,
  calendar : @time.Calendar,
  s0 : @observe.Handle[&@quotes.Quote],
  strike_price : Double,
  volatility : @observe.Handle[&@quotes.Quote],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
) -> HestonModelHelper raise @base.QlError {
  let helper_base = @models.BlackCalibrationHelperBase::new(
    volatility,
    calibration_error_type=error_type,
  )
  let node = helper_base.lazy_base().node()
  node.register_with(@observe.Observable::node(s0))
  node.register_with(@observe.Observable::node(risk_free_rate))
  node.register_with(@observe.Observable::node(dividend_yield))
  {
    helper_base,
    maturity_: maturity,
    calendar_: calendar,
    s0_: s0,
    strike_price_: strike_price,
    risk_free_rate_: risk_free_rate,
    dividend_yield_: dividend_yield,
    exercise_date_: None,
    tau_: 0.0,
    option_type_: @valuation.Call,
    option_: None,
  }
}

///|
pub fn HestonModelHelper::maturity(self : HestonModelHelper) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.tau_
}

///|
pub fn HestonModelHelper::add_times_to(
  _self : HestonModelHelper,
  _times : Array[Double],
) -> Unit raise {
  ()
}

///|
pub fn HestonModelHelper::model_value(self : HestonModelHelper) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let engine = match self.helper_base.pricing_engine() {
    Some(engine) => engine
    None => @base.ql_fail("no pricing engine set")
  }
  let option = match self.option_ {
    Some(option) => option
    None => @base.ql_fail("option not initialized")
  }
  match @instruments.as_one_asset_option_engine(engine) {
    Some(one_asset_engine) => option.set_pricing_engine(one_asset_engine)
    None => @base.ql_fail("wrong argument type")
  }
  @valuation.Instrument::npv(option)
}

///|
pub fn HestonModelHelper::black_price(
  self : HestonModelHelper,
  volatility : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let discount = self.risk_free_rate_.get().discount_time(self.tau_)
  let dividend_discount = self.dividend_yield_.get().discount_time(self.tau_)
  let spot = self.s0_.get().value()
  @formulas.black_formula(
    self.option_type_,
    self.strike_price_ * discount,
    spot * dividend_discount,
    volatility * self.maturity().sqrt(),
  )
}

///|
pub impl @models.CalibrationHelper for HestonModelHelper with fn calibration_error(
  self,
) raise {
  @models.BlackCalibrationHelper::calibration_error(self)
}

///|
pub impl @observe.Observable for HestonModelHelper with fn node(self) {
  self.helper_base.lazy_base().node()
}

///|
pub impl @observe.LazyObjectBehavior for HestonModelHelper with fn base(self) {
  self.helper_base.lazy_base()
}

///|
pub impl @observe.LazyObjectBehavior for HestonModelHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild_option_and_market_value()
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild_option_and_market_value()
}

///|
fn HestonModelHelper::rebuild_option_and_market_value(
  self : HestonModelHelper,
) -> Unit raise {
  let risk_free = self.risk_free_rate_.get()
  let exercise_date = self.calendar_.advance_period(
    @curvebase.TermStructure::reference_date(risk_free),
    self.maturity_,
  )
  self.exercise_date_ = Some(exercise_date)
  self.tau_ = @curvebase.TermStructure::time_from_reference(
    risk_free, exercise_date,
  )
  self.option_type_ = if self.strike_price_ * risk_free.discount_time(self.tau_) >=
    self.s0_.get().value() * self.dividend_yield_.get().discount_time(self.tau_) {
    @valuation.Call
  } else {
    @valuation.Put
  }
  let payoff = @instruments.PlainVanillaPayoff::new(
    self.option_type_,
    self.strike_price_,
  )
  let exercise = @valuation.EuropeanExercise::new(exercise_date)
  self.option_ = Some(@options.VanillaOption::new(payoff, exercise))
  let volatility = self.helper_base.volatility_handle().get().value()
  self.helper_base.set_market_value(self.black_price(volatility))
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn black_helper_base(
  self,
) {
  self.helper_base
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn model_value(
  self,
) raise {
  HestonModelHelper::model_value(self)
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn add_times_to(
  self,
  times,
) raise {
  HestonModelHelper::add_times_to(self, times)
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn black_price(
  self,
  volatility,
) raise {
  HestonModelHelper::black_price(self, volatility)
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn set_pricing_engine(
  self,
  engine,
) {
  self.helper_base.set_pricing_engine(engine)
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn volatility(
  self,
) {
  self.helper_base.volatility_handle()
}

///|
pub impl @models.BlackCalibrationHelper for HestonModelHelper with fn volatility_type(
  self,
) {
  self.helper_base.volatility_kind()
}
