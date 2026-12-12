// Ported from QuantLib v1.44 ql/quotes/futuresconvadjustmentquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/futuresconvadjustmentquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006 Giorgio Facchinetti

///|
/// Futures convexity adjustment quote for an Ibor index.
pub struct FuturesConvAdjustmentQuote {
  priv node : @observe.Node
  priv day_counter : @time.DayCounter
  priv futures_date : @time.Date
  priv index_maturity_date : @time.Date
  priv futures_quote : @observe.Handle[&@quotes.Quote]
  priv volatility_quote : @observe.Handle[&@quotes.Quote]
  priv mean_reversion_quote : @observe.Handle[&@quotes.Quote]
  priv mut rate : Double
}

///|
pub fn FuturesConvAdjustmentQuote::new(
  index : @indexes.IborIndex,
  futures_date : @time.Date,
  futures_quote : @observe.Handle[&@quotes.Quote],
  volatility : @observe.Handle[&@quotes.Quote],
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> FuturesConvAdjustmentQuote raise @base.QlError {
  let index_trait : &@indexes.InterestRateIndex = index
  let day_counter = @indexes.InterestRateIndex::day_counter(index_trait)
  let index_maturity_date = index.maturity_date(futures_date)
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(futures_quote))
  node.register_with(@observe.Observable::node(volatility))
  node.register_with(@observe.Observable::node(mean_reversion))
  node.register_with(@observe.Settings::node())
  {
    node,
    day_counter,
    futures_date,
    index_maturity_date,
    futures_quote,
    volatility_quote: volatility,
    mean_reversion_quote: mean_reversion,
    rate: @base.null(),
  }
}

///|
pub fn FuturesConvAdjustmentQuote::from_imm_code(
  index : @indexes.IborIndex,
  imm_code : String,
  futures_quote : @observe.Handle[&@quotes.Quote],
  volatility : @observe.Handle[&@quotes.Quote],
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> FuturesConvAdjustmentQuote raise @base.QlError {
  FuturesConvAdjustmentQuote::new(
    index,
    @futures_codes.IMM::date(imm_code),
    futures_quote,
    volatility,
    mean_reversion,
  )
}

///|
pub fn FuturesConvAdjustmentQuote::futures_value(
  self : FuturesConvAdjustmentQuote,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.futures_quote.get())
}

///|
pub fn FuturesConvAdjustmentQuote::volatility(
  self : FuturesConvAdjustmentQuote,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.volatility_quote.get())
}

///|
pub fn FuturesConvAdjustmentQuote::mean_reversion(
  self : FuturesConvAdjustmentQuote,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.mean_reversion_quote.get())
}

///|
pub fn FuturesConvAdjustmentQuote::imm_date(
  self : FuturesConvAdjustmentQuote,
) -> @time.Date {
  self.futures_date
}

///|
pub fn FuturesConvAdjustmentQuote::value(
  self : FuturesConvAdjustmentQuote,
) -> Double raise @base.QlError {
  ignore(self.node.verify())
  if @base.is_null(self.rate) {
    let evaluation_date = @observe.Settings::current()
      .evaluation_date()
      .unwrap_or(@time.Date::todays_date())
    let start_time = self.day_counter.year_fraction(
      evaluation_date,
      self.futures_date,
    )
    let maturity_time = self.day_counter.year_fraction(
      evaluation_date,
      self.index_maturity_date,
    )
    self.rate = @onefactormodels.HullWhite::convexity_bias(
      self.futures_value(),
      start_time,
      maturity_time,
      self.volatility(),
      self.mean_reversion(),
    )
  }
  self.rate
}

///|
pub fn FuturesConvAdjustmentQuote::is_valid(
  self : FuturesConvAdjustmentQuote,
) -> Bool {
  !self.futures_quote.empty() &&
  !self.volatility_quote.empty() &&
  !self.mean_reversion_quote.empty() &&
  (@quotes.Quote::is_valid(self.futures_quote.get()) catch { _ => false }) &&
  (@quotes.Quote::is_valid(self.volatility_quote.get()) catch { _ => false }) &&
  (@quotes.Quote::is_valid(self.mean_reversion_quote.get()) catch {
    _ => false
  })
}

///|
pub fn FuturesConvAdjustmentQuote::update(
  self : FuturesConvAdjustmentQuote,
) -> Unit {
  self.rate = @base.null()
  self.node.touch()
}

///|
pub impl @observe.Observable for FuturesConvAdjustmentQuote with fn node(self) {
  self.node
}

///|
pub impl @quotes.Quote for FuturesConvAdjustmentQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl @quotes.Quote for FuturesConvAdjustmentQuote with fn value(self) {
  @base.ql_wrap(fn() raise { self.value() })
}
