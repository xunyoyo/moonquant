// Ported from QuantLib v1.44 ql/quotes/forwardswapquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/forwardswapquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
struct ForwardSwapQuoteState {
  evaluation_date : @time.Date
  value_date : @time.Date
  start_date : @time.Date
  fixing_date : @time.Date
  swap : &@swapbase.Swap
}

///|
pub struct ForwardSwapQuote {
  priv lazy_value : @observe.LazyObject[Double]
  priv swap_index : &@coupons_swaps.SwapIndex
  priv spread : @observe.Handle[&@quotes.Quote]
  priv fwd_start : @time.Period
  priv state : Ref[ForwardSwapQuoteState]
}

///|
fn current_evaluation_date() -> @time.Date raise @base.QlError {
  @observe.Settings::current()
  .evaluation_date()
  .unwrap_or(@time.Date::todays_date())
}

///|
fn initialize_forward_swap_dates(
  swap_index : &@coupons_swaps.SwapIndex,
  fwd_start : @time.Period,
  evaluation_date : @time.Date,
) -> ForwardSwapQuoteState raise @base.QlError {
  let interest_rate_index : &@indexes.InterestRateIndex = swap_index
  let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(
    interest_rate_index,
  )
  let value_date = fixing_calendar.advance(
    evaluation_date,
    @indexes.InterestRateIndex::fixing_days(interest_rate_index),
    @time.Days,
    convention=@time.Following,
  )
  let start_date = fixing_calendar.advance_period(
    value_date,
    fwd_start,
    convention=@time.Following,
  )
  let fixing_date = @indexes.InterestRateIndex::fixing_date(
    interest_rate_index, start_date,
  )
  let swap = @coupons_swaps.SwapIndex::underlyingSwap(swap_index, fixing_date)
  { evaluation_date, value_date, start_date, fixing_date, swap, }
}

///|
fn synchronize_forward_swap_dates(
  state : Ref[ForwardSwapQuoteState],
  swap_index : &@coupons_swaps.SwapIndex,
  fwd_start : @time.Period,
) -> Unit raise @base.QlError {
  let evaluation_date = current_evaluation_date()
  if state.val.evaluation_date != evaluation_date {
    state.val = initialize_forward_swap_dates(
      swap_index, fwd_start, evaluation_date,
    )
  }
}

///|
fn calculate_forward_swap_quote(
  state : Ref[ForwardSwapQuoteState],
  swap_index : &@coupons_swaps.SwapIndex,
  spread_quote : @observe.Handle[&@quotes.Quote],
  fwd_start : @time.Period,
) -> Double raise @base.QlError {
  synchronize_forward_swap_dates(state, swap_index, fwd_start)
  let swap = state.val.swap
  @base.ql_wrap(fn() raise { @valuation.Instrument::recalculate(swap) })
  let floating_leg_npv = @base.ql_wrap(fn() raise {
    @swapbase.Swap::leg_npv(swap, 1)
  })
  let spread = if spread_quote.empty() {
    0.0
  } else {
    @quotes.Quote::value(spread_quote.get())
  }
  let floating_leg_bps = @base.ql_wrap(fn() raise {
    @swapbase.Swap::leg_bps(swap, 1)
  })
  let fixed_leg_bps = @base.ql_wrap(fn() raise {
    @swapbase.Swap::leg_bps(swap, 0)
  })
  let spread_npv = floating_leg_bps / 1.0e-4 * spread
  let total_npv = -(floating_leg_npv + spread_npv)
  total_npv / (fixed_leg_bps / 1.0e-4)
}

///|
fn recalculate_forward_swap(swap : &@swapbase.Swap) -> Bool raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::recalculate(swap) })
  true
}

///|
pub fn ForwardSwapQuote::new(
  swap_index : &@coupons_swaps.SwapIndex,
  spread : @observe.Handle[&@quotes.Quote],
  fwd_start : @time.Period,
) -> ForwardSwapQuote raise @base.QlError {
  let fwd_start = fwd_start.copy()
  let evaluation_date = current_evaluation_date()
  let state = Ref(
    initialize_forward_swap_dates(swap_index, fwd_start, evaluation_date),
  )
  let lazy_value = @observe.LazyObject::new_with_initial(0.0, fn() raise {
    calculate_forward_swap_quote(state, swap_index, spread, fwd_start)
  })
  @observe.Observable::node(lazy_value).register_with(
    @observe.Observable::node(swap_index),
  )
  @observe.Observable::node(lazy_value).register_with(
    @observe.Observable::node(spread),
  )
  @observe.Observable::node(lazy_value).register_with(@observe.Settings::node())
  { lazy_value, swap_index, spread, fwd_start, state, }
}

///|
pub fn ForwardSwapQuote::value(self : ForwardSwapQuote) -> Double raise {
  self.lazy_value.get()
}

///|
pub fn ForwardSwapQuote::valueDate(
  self : ForwardSwapQuote,
) -> @time.Date raise @base.QlError {
  ignore(@base.ql_wrap(fn() raise { self.lazy_value.get() }))
  self.state.val.value_date
}

///|
pub fn ForwardSwapQuote::startDate(
  self : ForwardSwapQuote,
) -> @time.Date raise @base.QlError {
  ignore(@base.ql_wrap(fn() raise { self.lazy_value.get() }))
  self.state.val.start_date
}

///|
pub fn ForwardSwapQuote::fixingDate(
  self : ForwardSwapQuote,
) -> @time.Date raise @base.QlError {
  ignore(@base.ql_wrap(fn() raise { self.lazy_value.get() }))
  self.state.val.fixing_date
}

///|
pub fn ForwardSwapQuote::isValid(self : ForwardSwapQuote) -> Bool {
  let dates_result : Result[Unit, @base.QlError] = Ok(
    synchronize_forward_swap_dates(self.state, self.swap_index, self.fwd_start),
  ) catch {
    error => Err(error)
  }
  let swap_valid = match dates_result {
    Ok(_) => {
      let swap_result : Result[Bool, @base.QlError] = Ok(
        recalculate_forward_swap(self.state.val.swap),
      ) catch {
        error => Err(error)
      }
      match swap_result {
        Ok(valid) => valid
        Err(_) => false
      }
    }
    Err(_) => false
  }
  let spread_valid = if self.spread.empty() {
    true
  } else {
    let result : Result[Bool, @base.QlError] = Ok(
      @quotes.Quote::is_valid(self.spread.get()),
    ) catch {
      error => Err(error)
    }
    result.unwrap_or(false)
  }
  swap_valid && spread_valid
}

///|
pub fn ForwardSwapQuote::update(self : ForwardSwapQuote) -> Unit {
  self.lazy_value.update()
}

///|
pub impl @observe.Observable for ForwardSwapQuote with fn node(self) {
  @observe.Observable::node(self.lazy_value)
}

///|
pub impl @quotes.Quote for ForwardSwapQuote with fn value(self) {
  @base.ql_wrap(fn() raise { self.value() })
}

///|
pub impl @quotes.Quote for ForwardSwapQuote with fn is_valid(self) {
  self.isValid()
}
