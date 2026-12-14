// Ported from QuantLib v1.44 ql/experimental/fx/discountingmtmcrosscurrencybasisswapengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/fx/discountingmtmcrosscurrencybasisswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Read-only view of a shared market data link (K0033).
/// Observers subscribe to the shared link, including while it is empty.
pub struct MtMMarketDataHandle[T] {
  priv handle : @observe.Handle[T]
}

///|
pub fn[T] MtMMarketDataHandle::empty(self : MtMMarketDataHandle[T]) -> Bool {
  self.handle.empty()
}

///|
pub fn[T] MtMMarketDataHandle::get(
  self : MtMMarketDataHandle[T],
) -> T raise @base.QlError {
  self.handle.get()
}

///|
pub fn[T] MtMMarketDataHandle::register_observer(
  self : MtMMarketDataHandle[T],
  observer : @observe.Node,
) -> Unit raise @base.QlError {
  observer.register_with(@observe.Observable::node(self.handle))
}

///|
pub fn[T] MtMMarketDataHandle::unregister_observer(
  self : MtMMarketDataHandle[T],
  observer : @observe.Node,
) -> Int32 {
  observer.unregister_with(@observe.Observable::node(self.handle))
}

///|
/// Discounts each leg on its own currency curve and reports NPV in domestic currency.
pub struct DiscountingMtMCrossCurrencyBasisSwapEngine {
  priv engine : @valuation.GenericEngine[
    MtMCrossCurrencyBasisSwapArguments,
    MtMCrossCurrencyBasisSwapResults,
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
/// The FX quote is domestic currency per unit of foreign currency, for settlement
/// on `spot_fx_settle_date`. An omitted FX date comes from the reset convention
/// and evaluation date if the swap has a fixing calendar, or the curves' common
/// reference date otherwise. The settlement and NPV dates default to that
/// reference date.
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::new(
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
    MtMCrossCurrencyBasisSwapArguments::new(),
    MtMCrossCurrencyBasisSwapResults::new(),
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
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::domestic_ccy_discount_curve(
  self : Self,
) -> MtMMarketDataHandle[&@yield.YieldTermStructure] {
  { handle: self.domestic_ccy_discount_curve, }
}

///|
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::foreign_ccy_discount_curve(
  self : Self,
) -> MtMMarketDataHandle[&@yield.YieldTermStructure] {
  { handle: self.foreign_ccy_discount_curve, }
}

///|
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::domestic_currency(
  self : Self,
) -> @currency.Currency {
  self.domestic_ccy
}

///|
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::foreign_currency(
  self : Self,
) -> @currency.Currency {
  self.foreign_ccy
}

///|
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::spot_fx(
  self : Self,
) -> MtMMarketDataHandle[&@quotes.Quote] {
  { handle: self.spot_fx, }
}

///|
pub impl @observe.Observable for DiscountingMtMCrossCurrencyBasisSwapEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl MtMCrossCurrencyBasisSwapEngine for DiscountingMtMCrossCurrencyBasisSwapEngine with fn mtm_core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingMtMCrossCurrencyBasisSwapEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingMtMCrossCurrencyBasisSwapEngine with fn calculate(
  self,
) raise {
  DiscountingMtMCrossCurrencyBasisSwapEngine::calculate(self)
}

///|
pub impl FxResetPricer for DiscountingFxResetPricer with fn fxRate(self, reset) raise @base.QlError {
  DiscountingFxResetPricer::fxRate(self, reset)
}

///|
fn copy_with_fx_reset_pricer(
  leg : @core.Leg,
  pricer : &FxResetPricer,
) -> @core.Leg raise @base.QlError {
  let result : @core.Leg = Array(capacity=leg.length())
  for cashflow in leg {
    match as_fx_reset_coupon(cashflow) {
      Some(coupon) =>
        result.push(
          FxResetCoupon::new(
            coupon.underlying(),
            coupon.constantLegNotional(),
            coupon.fxReset(),
          ),
        )
      None =>
        match as_fx_reset_notional_exchange(cashflow) {
          Some(exchange) =>
            result.push(
              FxResetNotionalExchange::new(
                exchange.date(),
                exchange.constantLegNotional(),
                exchange.previousReset(),
                exchange.currentReset(),
              ),
            )
          None => result.push(cashflow)
        }
    }
  }
  setFxResetPricer(result, Some(pricer))
  result
}

///|
pub fn DiscountingMtMCrossCurrencyBasisSwapEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.domestic_ccy_discount_curve.empty() &&
    !self.foreign_ccy_discount_curve.empty(),
    "Discounting term structure handle is empty.",
  )
  @base.ql_require(!self.spot_fx.empty(), "FX spot quote handle is empty.")
  let domestic_curve = self.domestic_ccy_discount_curve.get()
  let foreign_curve = self.foreign_ccy_discount_curve.get()
  @base.ql_require(
    @curvebase.TermStructure::reference_date(domestic_curve) ==
    @curvebase.TermStructure::reference_date(foreign_curve),
    "Term structures should have the same reference date.",
  )
  let reference_date = @curvebase.TermStructure::reference_date(domestic_curve)
  let settlement_date = if @base.is_null(self.settlement_date) {
    reference_date
  } else {
    self.settlement_date
  }
  @base.ql_require(
    settlement_date >= reference_date,
    "Settlement date (\{settlement_date}) cannot be before discount curve reference date (\{reference_date})",
  )
  let valuation_date = if @base.is_null(self.npv_date) {
    reference_date
  } else {
    self.npv_date
  }
  @base.ql_require(
    valuation_date >= reference_date,
    "NPV date (\{valuation_date}) cannot be before discount curve reference date (\{reference_date})",
  )

  let mtm_args = self.engine.get_arguments()
  let args = mtm_args.swap_arguments
  let spot_fx_settle_date = if !@base.is_null(self.spot_fx_settle_date) {
    self.spot_fx_settle_date
  } else if mtm_args.fx_reset_fixing_calendar.empty() {
    reference_date
  } else {
    let evaluation_date = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
    FxResetConvention::new(
      fixing_days=mtm_args.fx_reset_fixing_days,
      fixing_calendar=mtm_args.fx_reset_fixing_calendar,
    ).valueDate(evaluation_date)
  }
  @base.ql_require(
    spot_fx_settle_date >= reference_date,
    "FX settlement date (\{spot_fx_settle_date}) cannot be before discount curve reference date (\{reference_date})",
  )

  let domestic_fx_settlement_discount = domestic_curve.discount(
    spot_fx_settle_date,
  )
  let foreign_fx_settlement_discount = foreign_curve.discount(
    spot_fx_settle_date,
  )
  @base.ql_require(
    foreign_fx_settlement_discount != 0.0,
    "Discount factor for currency \{self.foreign_ccy} at \{spot_fx_settle_date} cannot be zero",
  )
  let reference_date_fx = @quotes.Quote::value(self.spot_fx.get()) *
    domestic_fx_settlement_discount /
    foreign_fx_settlement_discount
  let domestic_valuation_discount = domestic_curve.discount(valuation_date)
  let foreign_valuation_discount = foreign_curve.discount(valuation_date)
  @base.ql_require(
    domestic_valuation_discount != 0.0,
    "Discount factor for currency \{self.domestic_ccy} at \{valuation_date} cannot be zero",
  )
  let valuation_date_fx = reference_date_fx *
    foreign_valuation_discount /
    domestic_valuation_discount
  let num_legs = args.legs.length()
  let include_ref_date = Some(
    match self.include_settlement_date_flows {
      Some(included) => included
      None => @observe.Settings::current().include_reference_date_events()
    },
  )

  let mtm_results = self.engine.get_results()
  let results = mtm_results.swap_results
  let swap_results = results.swap_results
  swap_results.instrument_results.set_values(value=0.0, valuation_date~)
  swap_results.npv_date_discount = Some(domestic_valuation_discount)
  swap_results.leg_npv.resize(num_legs, 0.0)
  swap_results.leg_bps.resize(num_legs, 0.0)
  swap_results.start_discounts.resize(num_legs, 0.0)
  swap_results.end_discounts.resize(num_legs, 0.0)
  results.in_ccy_leg_npv.resize(num_legs, 0.0)
  results.in_ccy_leg_bps.resize(num_legs, 0.0)
  results.npv_date_discounts.resize(num_legs, 0.0)
  mtm_results.fx_reset_rates.clear()
  mtm_results.fx_reset_notionals.clear()

  let mut value = 0.0
  for leg_no, leg in args.legs {
    try {
      // Checked reads map malformed direct-call arguments to leg errors (D0317, D0361).
      let leg_currency = match args.currencies.get(leg_no) {
        Some(currency) => currency
        None => @base.ql_fail("leg currency index out of range")
      }
      let is_domestic = leg_currency == self.domestic_ccy
      let (leg_curve, leg_handle, other_handle) = if is_domestic {
        (
          domestic_curve,
          self.domestic_ccy_discount_curve,
          self.foreign_ccy_discount_curve,
        )
      } else {
        @base.ql_require(
          leg_currency == self.foreign_ccy,
          "leg ccy (\{leg_currency}) must be domesticCcy (\{self.domestic_ccy}) or foreignCcy (\{self.foreign_ccy})",
        )
        (
          foreign_curve,
          self.foreign_ccy_discount_curve,
          self.domestic_ccy_discount_curve,
        )
      }
      results.npv_date_discounts[leg_no] = leg_curve.discount(valuation_date)

      let pricing_leg = if leg_no == mtm_args.resetting_leg_index {
        let constant_currency = match
          args.currencies.get(mtm_args.constant_leg_index) {
          Some(currency) => currency
          None => @base.ql_fail("constant leg currency index out of range")
        }
        let pricer : &FxResetPricer = DiscountingFxResetPricer::new(
          constant_currency,
          leg_currency,
          other_handle,
          leg_handle,
          self.spot_fx,
          is_domestic,
          spot_fx_settle_date~,
        )
        let local_leg = copy_with_fx_reset_pricer(leg, pricer)
        for cashflow in local_leg {
          if as_fx_reset_coupon(cashflow) is Some(coupon) &&
            !@core.CashFlow::has_occurred(
              coupon,
              ref_date=settlement_date,
              include_ref_date~,
            ) {
            let rate = pricer.fxRate(coupon.fxReset())
            mtm_results.fx_reset_rates.push(rate)
            mtm_results.fx_reset_notionals.push(
              coupon.constantLegNotional() * rate,
            )
          }
        }
        local_leg
      } else {
        leg
      }

      let (leg_npv, leg_bps) = @core.CashFlows::npvbps(
        pricing_leg,
        leg_curve,
        include_settlement_date_flows=include_ref_date,
        settlement_date~,
        npv_date=valuation_date,
      )
      let payer = match args.payer.get(leg_no) {
        Some(payer) => payer
        None => @base.ql_fail("leg payer index out of range")
      }
      results.in_ccy_leg_npv[leg_no] = leg_npv * payer
      results.in_ccy_leg_bps[leg_no] = leg_bps * payer
      swap_results.leg_npv[leg_no] = results.in_ccy_leg_npv[leg_no]
      swap_results.leg_bps[leg_no] = results.in_ccy_leg_bps[leg_no]
      if !is_domestic {
        swap_results.leg_npv[leg_no] *= valuation_date_fx
        swap_results.leg_bps[leg_no] *= valuation_date_fx
      }

      let start_date = @core.CashFlows::startDate(leg)
      swap_results.start_discounts[leg_no] = if start_date >= reference_date {
        leg_curve.discount(start_date)
      } else {
        @base.null()
      }
      let maturity_date = @core.CashFlows::maturityDate(leg)
      swap_results.end_discounts[leg_no] = if maturity_date >= reference_date {
        leg_curve.discount(maturity_date)
      } else {
        @base.null()
      }
      value += swap_results.leg_npv[leg_no]
      swap_results.instrument_results.set_values(value~, valuation_date~)
    } catch {
      error =>
        @base.ql_fail("\{@base.ordinal(leg_no + 1)} leg: \{error.message()}")
    }
  }
}
