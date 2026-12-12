// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/cmsmarket.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/cmsmarket.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2006, 2007 Giorgio Facchinetti

///|
/// State corresponding to the protected members and calculations of C++ CmsMarket.
priv struct CmsMarketBase {
  lazy_base : @observe.LazyObjectBase
  swap_lengths : Array[@time.Period]
  swap_indexes : Array[&@coupons_swaps.SwapIndex]
  bid_ask_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]]
  pricers : Array[&@coupons_swaps.CmsCouponPricer]
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  n_exercise : Int32
  n_swap_indexes : Int32
  swap_tenors : Array[@time.Period]
  spot_float_leg_npv : @linear_algebra.Matrix
  spot_float_leg_bps : @linear_algebra.Matrix
  market_bid_spreads : @linear_algebra.Matrix
  market_ask_spreads : @linear_algebra.Matrix
  market_spreads : @linear_algebra.Matrix
  model_spreads : @linear_algebra.Matrix
  spread_errors : @linear_algebra.Matrix
  market_spot_cms_leg_npv : @linear_algebra.Matrix
  model_spot_cms_leg_npv : @linear_algebra.Matrix
  spot_npv_errors : @linear_algebra.Matrix
  market_fwd_cms_leg_npv : @linear_algebra.Matrix
  model_fwd_cms_leg_npv : @linear_algebra.Matrix
  fwd_npv_errors : @linear_algebra.Matrix
  spot_swaps : Array[Array[&@swapbase.Swap]]
  fwd_swaps : Array[Array[&@swapbase.Swap]]
}

///|
pub struct CmsMarket {
  priv base : CmsMarketBase
}

///|
pub fn CmsMarket::new(
  swap_lengths : Array[@time.Period],
  swap_indexes : Array[&@coupons_swaps.SwapIndex],
  ibor_index : @indexes.IborIndex,
  bid_ask_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  pricers : Array[&@coupons_swaps.CmsCouponPricer],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let n_exercise = swap_lengths.length()
  let n_swap_indexes = swap_indexes.length()
  @base.ql_require(n_exercise > 0, "bidAskSpreads must not be empty")
  @base.ql_require(
    bid_ask_spreads.length() == n_exercise,
    "nExercise_ ({n_exercise}) != bidAskSpreads rows() ({bid_ask_spreads.length()})",
  )
  for i, row in bid_ask_spreads {
    @base.ql_require(
      row.length() == 2 * n_swap_indexes,
      "2*nSwapIndexes_ ({2 * n_swap_indexes}) != bidAskSpreads columns() ({row.length()}) at row {i}",
    )
  }
  @base.ql_require(
    pricers.length() == n_swap_indexes,
    "nSwapIndexes_ ({n_swap_indexes}) != pricers ({pricers.length()})",
  )
  let swap_tenors = swap_indexes.map(index => {
    @indexes.InterestRateIndex::tenor(index).copy()
  })
  let new_matrix = () => @linear_algebra.Matrix::new(n_exercise, n_swap_indexes)
  let spot_swaps : Array[Array[&@swapbase.Swap]] = Array::makei(n_exercise, i => {
    Array::makei(n_swap_indexes, j => {
      @builders.MakeCms::new(swap_lengths[i], swap_indexes[j], ibor_index~).build()
    })
  })
  let fwd_swaps : Array[Array[&@swapbase.Swap]] = Array::makei(n_exercise, i => {
    let start = if i == 0 {
      @time.Period::new(0, @time.Years)
    } else {
      swap_lengths[i - 1]
    }
    let length = swap_lengths[i].sub_checked(start)
    Array::makei(n_swap_indexes, j => {
      @builders.MakeCms::new(length, swap_indexes[j], ibor_index~)
      .with_forward_start(start)
      .with_cms_coupon_pricer(Some(pricers[j]))
      .with_discounting_term_structure(discount_curve)
      .build()
    })
  })
  let base = {
    lazy_base: @observe.LazyObjectBase::new(),
    swap_lengths: swap_lengths.map(period => period.copy()),
    swap_indexes,
    bid_ask_spreads,
    pricers,
    discount_curve,
    n_exercise,
    n_swap_indexes,
    swap_tenors,
    spot_float_leg_npv: new_matrix(),
    spot_float_leg_bps: new_matrix(),
    market_bid_spreads: new_matrix(),
    market_ask_spreads: new_matrix(),
    market_spreads: new_matrix(),
    model_spreads: new_matrix(),
    spread_errors: new_matrix(),
    market_spot_cms_leg_npv: new_matrix(),
    model_spot_cms_leg_npv: new_matrix(),
    spot_npv_errors: new_matrix(),
    market_fwd_cms_leg_npv: new_matrix(),
    model_fwd_cms_leg_npv: new_matrix(),
    fwd_npv_errors: new_matrix(),
    spot_swaps,
    fwd_swaps,
  }
  let market = { base, }
  @observe.Node::register_with(
    @observe.LazyObjectBase::node(base.lazy_base),
    @observe.Observable::node(discount_curve),
  )
  for j in 0..<n_swap_indexes {
    @observe.Node::register_with(
      @observe.LazyObjectBase::node(base.lazy_base),
      @observe.Observable::node(pricers[j]),
    )
    for i in 0..<n_exercise {
      @observe.Node::register_with(
        @observe.LazyObjectBase::node(base.lazy_base),
        @observe.Observable::node(bid_ask_spreads[i][2 * j]),
      )
      @observe.Node::register_with(
        @observe.LazyObjectBase::node(base.lazy_base),
        @observe.Observable::node(bid_ask_spreads[i][2 * j + 1]),
      )
    }
  }
  CmsMarket::perform_calculations(market)
  @observe.LazyObjectBase::set_calculated(base.lazy_base, true)
  market
}

///|
fn CmsMarket::perform_calculations(
  self : CmsMarket,
) -> Unit raise @base.QlError {
  let base = self.base
  for j in 0..<base.n_swap_indexes {
    let mut market_previous = 0.0
    let mut model_previous = 0.0
    for i in 0..<base.n_exercise {
      let bid = base.bid_ask_spreads[i][2 * j].get().value()
      let ask = base.bid_ask_spreads[i][2 * j + 1].get().value()
      base.market_bid_spreads.set((i, j), bid)
      base.market_ask_spreads.set((i, j), ask)
      let market_spread = (bid + ask) / 2.0
      base.market_spreads.set((i, j), market_spread)
      let spot_float_leg = @base.ql_wrap(fn() -> @core.Leg raise {
        @swapbase.Swap::leg(base.spot_swaps[i][j], 1)
      })
      let discount_curve = base.discount_curve.get()
      let reference_date = @curvebase.TermStructure::reference_date(
        discount_curve,
      )
      let npv = @core.CashFlows::npv(
        spot_float_leg,
        discount_curve,
        include_settlement_date_flows=Some(false),
        settlement_date=reference_date,
      )
      let bps = @core.CashFlows::bps(
        spot_float_leg,
        discount_curve,
        include_settlement_date_flows=Some(false),
        settlement_date=reference_date,
      )
      base.spot_float_leg_npv.set((i, j), npv)
      base.spot_float_leg_bps.set((i, j), bps)
      let market_spot_npv = -(npv + bps * market_spread / 1.0e-4)
      base.market_spot_cms_leg_npv.set((i, j), market_spot_npv)
      let market_fwd_npv = market_spot_npv - market_previous
      base.market_fwd_cms_leg_npv.set((i, j), market_fwd_npv)
      market_previous = market_spot_npv
      let model_fwd_npv = @base.ql_wrap(fn() -> Double raise {
        @swapbase.Swap::leg_npv(base.fwd_swaps[i][j], 0)
      })
      base.model_fwd_cms_leg_npv.set((i, j), model_fwd_npv)
      base.fwd_npv_errors.set((i, j), model_fwd_npv - market_fwd_npv)
      let model_spot_npv = model_previous + model_fwd_npv
      model_previous = model_spot_npv
      base.model_spot_cms_leg_npv.set((i, j), model_spot_npv)
      base.spot_npv_errors.set((i, j), model_spot_npv - market_spot_npv)
      let model_spread = -(npv + model_spot_npv) / bps * 1.0e-4
      base.model_spreads.set((i, j), model_spread)
      base.spread_errors.set((i, j), model_spread - market_spread)
    }
  }
}

///|
pub impl @observe.Observable for CmsMarket with fn node(self) {
  @observe.LazyObjectBase::node(self.base.lazy_base)
}

///|
pub impl @observe.LazyObjectBehavior for CmsMarket with fn base(self) {
  self.base.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CmsMarket with fn perform_calculations(
  self,
) raise {
  CmsMarket::perform_calculations(self)
}

///|
pub fn CmsMarket::update(self : Self) -> Unit {
  @observe.LazyObjectBase::update(self.base.lazy_base)
}

///|
pub fn CmsMarket::reprice(
  self : Self,
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  mean_reversion : Double,
) -> Unit raise @base.QlError {
  let mean_reversion_quote = @quotes.quote_handle(
    @quotes.SimpleQuote::new(Some(mean_reversion)),
  )
  for j in 0..<self.base.n_swap_indexes {
    let pricer = self.base.pricers[j]
    @coupons_swaps.CmsCouponPricer::setSwaptionVolatility(pricer, volatility)
    if !@base.is_null(mean_reversion) {
      let mean_reverting_pricer = match
        @coupons_swaps.FloatingRateCouponPricer::as_mean_reverting_pricer(
          pricer,
        ) {
        Some(value) => value
        None => @base.ql_fail("mean reverting pricer required at index {j}")
      }
      @coupons_swaps.MeanRevertingPricer::setMeanReversion(
        mean_reverting_pricer, mean_reversion_quote,
      )
    }
  }
  CmsMarket::perform_calculations(self)
}

///|
pub fn CmsMarket::swapTenors(self : Self) -> Array[@time.Period] {
  self.base.swap_tenors.map(period => period.copy())
}

///|
pub fn CmsMarket::swapLengths(self : Self) -> Array[@time.Period] {
  self.base.swap_lengths.map(period => period.copy())
}

///|
pub fn CmsMarket::impliedCmsSpreads(self : Self) -> @linear_algebra.Matrix {
  /// C++ returns a const Matrix reference. Return a copy, following K0033.
  self.base.model_spreads.copy()
}

///|
pub fn CmsMarket::spreadErrors(self : Self) -> @linear_algebra.Matrix {
  /// C++ returns a const Matrix reference. Return a copy, following K0033.
  self.base.spread_errors.copy()
}

///|
pub fn CmsMarket::weightedSpreadError(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> Double raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMean(self.base, self.base.spread_errors, weights)
}

///|
pub fn CmsMarket::weightedSpotNpvError(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> Double raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMean(self.base, self.base.spot_npv_errors, weights)
}

///|
pub fn CmsMarket::weightedFwdNpvError(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> Double raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMean(self.base, self.base.fwd_npv_errors, weights)
}

///|
pub fn CmsMarket::weightedSpreadErrors(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> @linear_algebra.QlArray raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMeans(self.base, self.base.spread_errors, weights)
}

///|
pub fn CmsMarket::weightedSpotNpvErrors(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> @linear_algebra.QlArray raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMeans(self.base, self.base.spot_npv_errors, weights)
}

///|
pub fn CmsMarket::weightedFwdNpvErrors(
  self : Self,
  weights : @linear_algebra.Matrix,
) -> @linear_algebra.QlArray raise @base.QlError {
  CmsMarket::perform_calculations(self)
  CmsMarket::weightedMeans(self.base, self.base.fwd_npv_errors, weights)
}

///|
pub fn CmsMarket::browse(
  self : Self,
) -> @linear_algebra.Matrix raise @base.QlError {
  @base.ql_wrap(fn() -> Unit raise {
    @observe.LazyObjectBehavior::calculate(self)
  })
  let result = @linear_algebra.Matrix::new(
    self.base.n_exercise * self.base.n_swap_indexes,
    14,
  )
  for j in 0..<self.base.n_swap_indexes {
    for i in 0..<self.base.n_exercise {
      let row = j * self.base.n_exercise + i
      result.set((row, 0), self.base.swap_tenors[j].length().to_double())
      result.set((row, 1), self.base.swap_lengths[i].length().to_double())
      let bid = self.base.market_bid_spreads.get_checked(i, j)
      let ask = self.base.market_ask_spreads.get_checked(i, j)
      let market_spread = self.base.market_spreads.get_checked(i, j)
      let model_spread = self.base.model_spreads.get_checked(i, j)
      result.set((row, 2), bid * 10000.0)
      result.set((row, 3), ask * 10000.0)
      result.set((row, 4), market_spread * 10000.0)
      result.set((row, 5), model_spread * 10000.0)
      result.set((row, 6), self.base.spread_errors.get_checked(i, j) * 10000.0)
      let outside_market = if model_spread > ask {
        (model_spread - ask) * 10000.0
      } else if model_spread < bid {
        (bid - model_spread) * 10000.0
      } else {
        0.0
      }
      result.set((row, 7), outside_market)
      result.set((row, 8), self.base.market_spot_cms_leg_npv.get_checked(i, j))
      result.set((row, 9), self.base.model_spot_cms_leg_npv.get_checked(i, j))
      result.set((row, 10), self.base.spot_npv_errors.get_checked(i, j))
      result.set((row, 11), self.base.market_fwd_cms_leg_npv.get_checked(i, j))
      result.set((row, 12), self.base.model_fwd_cms_leg_npv.get_checked(i, j))
      result.set((row, 13), self.base.fwd_npv_errors.get_checked(i, j))
    }
  }
  result
}

///|
fn CmsMarket::weightedMean(
  base : CmsMarketBase,
  values : @linear_algebra.Matrix,
  weights : @linear_algebra.Matrix,
) -> Double raise @base.QlError {
  let mut mean = 0.0
  for i in 0..<base.n_exercise {
    for j in 0..<base.n_swap_indexes {
      let value = values.get_checked(i, j)
      mean = mean + weights.get_checked(i, j) * value * value
    }
  }
  (mean / (base.n_exercise * base.n_swap_indexes).to_double()).sqrt()
}

///|
fn CmsMarket::weightedMeans(
  base : CmsMarketBase,
  values : @linear_algebra.Matrix,
  weights : @linear_algebra.Matrix,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(
    base.n_exercise * base.n_swap_indexes,
  )
  for i in 0..<base.n_exercise {
    for j in 0..<base.n_swap_indexes {
      let index = i * base.n_swap_indexes + j
      result.set(
        index,
        weights.get_checked(i, j).sqrt() * values.get_checked(i, j),
      )
    }
  }
  result
}
