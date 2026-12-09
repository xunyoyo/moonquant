// Ported from QuantLib v1.44 ql/pricingengines/swap/discountingconstnotionalcrosscurrencyswapengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swap/discountingconstnotionalcrosscurrencyswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Quaternion Risk Management Ltd

///|
/// Discounting engine for swaps with legs in domestic and foreign currencies.
pub struct DiscountingConstNotionalCrossCurrencySwapEngine {
  priv engine : @valuation.GenericEngine[
    @swaps.CrossCurrencySwapArguments,
    @swaps.CrossCurrencySwapResults,
  ]
  priv domestic_ccy : @currency.Currency
  priv domestic_ccy_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv foreign_ccy : @currency.Currency
  priv foreign_ccy_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv spot_fx : @observe.Handle[&@quotes.Quote]
  priv include_settlement_date_flows : Bool?
  priv settlement_date : @time.Date
  priv npv_date : @time.Date
  priv spot_fx_settle_date : @time.Date
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::new(
  domestic_currency : @currency.Currency,
  domestic_ccy_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  foreign_currency : @currency.Currency,
  foreign_ccy_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  spot_fx : @observe.Handle[&@quotes.Quote],
  include_settlement_date_flows? : Bool,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  spot_fx_settle_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @swaps.CrossCurrencySwapArguments::new(),
    @swaps.CrossCurrencySwapResults::new(),
  )
  let node = @observe.Observable::node(engine)
  node.register_with(@observe.Observable::node(domestic_ccy_discount_curve))
  node.register_with(@observe.Observable::node(foreign_ccy_discount_curve))
  node.register_with(@observe.Observable::node(spot_fx))
  {
    engine,
    domestic_ccy: domestic_currency,
    domestic_ccy_discount_curve,
    foreign_ccy: foreign_currency,
    foreign_ccy_discount_curve,
    spot_fx,
    include_settlement_date_flows,
    settlement_date,
    npv_date,
    spot_fx_settle_date,
  }
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::domestic_ccy_discount_curve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.domestic_ccy_discount_curve
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::foreign_ccy_discount_curve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.foreign_ccy_discount_curve
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::domestic_currency(
  self : Self,
) -> @currency.Currency {
  self.domestic_ccy
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::foreign_currency(
  self : Self,
) -> @currency.Currency {
  self.foreign_ccy
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::spot_fx(
  self : Self,
) -> @observe.Handle[&@quotes.Quote] {
  self.spot_fx
}

///|
pub impl @observe.Observable for DiscountingConstNotionalCrossCurrencySwapEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @swaps.CrossCurrencySwapEngine for DiscountingConstNotionalCrossCurrencySwapEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @swaps.ConstNotionalCrossCurrencySwapEngine for DiscountingConstNotionalCrossCurrencySwapEngine

///|
pub impl @valuation.AbstractPricingEngine for DiscountingConstNotionalCrossCurrencySwapEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingConstNotionalCrossCurrencySwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub fn DiscountingConstNotionalCrossCurrencySwapEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !@observe.Handle::empty(self.domestic_ccy_discount_curve) &&
    !@observe.Handle::empty(self.foreign_ccy_discount_curve),
    "Discounting term structure handle is empty.",
  )
  @base.ql_require(
    !@observe.Handle::empty(self.spot_fx),
    "FX spot quote handle is empty.",
  )
  let domestic_curve = self.domestic_ccy_discount_curve.get()
  let foreign_curve = self.foreign_ccy_discount_curve.get()
  let spot_quote = self.spot_fx.get()
  let reference_date = @curvebase.TermStructure::reference_date(domestic_curve)
  @base.ql_require(
    reference_date == @curvebase.TermStructure::reference_date(foreign_curve),
    "Term structures should have the same reference date.",
  )
  let settlement_date = if @base.is_null(self.settlement_date) {
    reference_date
  } else {
    @base.ql_require(
      self.settlement_date >= reference_date,
      "Settlement date (\{self.settlement_date}) cannot be before discount curve reference date (\{reference_date})",
    )
    self.settlement_date
  }
  let valuation_date = if @base.is_null(self.npv_date) {
    reference_date
  } else {
    @base.ql_require(
      self.npv_date >= reference_date,
      "NPV date (\{self.npv_date}) cannot be before discount curve reference date (\{reference_date})",
    )
    self.npv_date
  }
  let spot_fx_settle_date = if @base.is_null(self.spot_fx_settle_date) {
    reference_date
  } else {
    @base.ql_require(
      self.spot_fx_settle_date >= reference_date,
      "FX settlement date (\{self.spot_fx_settle_date}) cannot be before discount curve reference date (\{reference_date})",
    )
    self.spot_fx_settle_date
  }
  let args = self.engine.get_arguments()
  let results = self.engine.get_results()
  let num_legs = args.legs.length()
  let swap_results = results.swap_results
  swap_results.instrument_results.set_values(value=0.0, valuation_date~)
  swap_results.leg_npv = Array::make(num_legs, 0.0)
  swap_results.leg_bps = Array::make(num_legs, 0.0)
  swap_results.start_discounts = Array::make(num_legs, @base.null())
  swap_results.end_discounts = Array::make(num_legs, @base.null())
  results.in_ccy_leg_npv = Array::make(num_legs, 0.0)
  results.in_ccy_leg_bps = Array::make(num_legs, 0.0)
  results.npv_date_discounts = Array::make(num_legs, 0.0)
  let include_reference_date_flows = self.include_settlement_date_flows.unwrap_or(
    @observe.Settings::current().include_reference_date_events(),
  )
  let mut value = 0.0
  for leg_no in 0..<num_legs {
    try {
      let leg_currency = args.currencies[leg_no]
      let leg_curve = if leg_currency == self.domestic_ccy {
        domestic_curve
      } else {
        @base.ql_require(
          leg_currency == self.foreign_ccy,
          "leg ccy (\{leg_currency}) must be domesticCcy (\{self.domestic_ccy}) or foreignCcy (\{self.foreign_ccy})",
        )
        foreign_curve
      }
      results.npv_date_discounts[leg_no] = @yield.YieldTermStructure::discount(
        leg_curve, valuation_date,
      )
      let (leg_npv, leg_bps) = @cashflows.CashFlows::npvbps(
        args.legs[leg_no],
        leg_curve,
        include_settlement_date_flows=Some(include_reference_date_flows),
        settlement_date~,
        npv_date=valuation_date,
      )
      let payer = args.payer[leg_no]
      results.in_ccy_leg_npv[leg_no] = leg_npv * payer
      results.in_ccy_leg_bps[leg_no] = leg_bps * payer
      swap_results.leg_npv[leg_no] = results.in_ccy_leg_npv[leg_no]
      swap_results.leg_bps[leg_no] = results.in_ccy_leg_bps[leg_no]
      if leg_currency != self.domestic_ccy {
        let mut spot_fx_rate = @quotes.Quote::value(spot_quote)
        if spot_fx_settle_date != reference_date {
          let domestic_discount = @yield.YieldTermStructure::discount(
            domestic_curve, spot_fx_settle_date,
          )
          let foreign_discount = @yield.YieldTermStructure::discount(
            foreign_curve, spot_fx_settle_date,
          )
          @base.ql_require(
            foreign_discount != 0.0,
            "Discount Factor associated with currency \{self.foreign_ccy} at maturity \{spot_fx_settle_date} cannot be zero",
          )
          spot_fx_rate *= domestic_discount / foreign_discount
        }
        swap_results.leg_npv[leg_no] *= spot_fx_rate
        swap_results.leg_bps[leg_no] *= spot_fx_rate
      }
      let start_date = @cashflows.CashFlows::startDate(args.legs[leg_no])
      if start_date >= reference_date {
        swap_results.start_discounts[leg_no] = @yield.YieldTermStructure::discount(
          leg_curve, start_date,
        )
      }
      let maturity_date = @cashflows.CashFlows::maturityDate(args.legs[leg_no])
      if maturity_date >= reference_date {
        swap_results.end_discounts[leg_no] = @yield.YieldTermStructure::discount(
          leg_curve, maturity_date,
        )
      }
    } catch {
      error =>
        @base.ql_fail("\{@base.ordinal(leg_no + 1)} leg: \{error.message()}")
    }
    value += swap_results.leg_npv[leg_no]
    swap_results.instrument_results.set_values(value~, valuation_date~)
  }
}
