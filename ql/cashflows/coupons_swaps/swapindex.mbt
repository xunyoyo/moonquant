// Ported from QuantLib v1.44 ql/indexes/swapindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/swapindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2009 Ferdinando Ametrano
// Copyright (C) 2006, 2007, 2009 StatPro Italia srl

///|
let swap_index_slot : Ref[&SwapIndex?] = Ref(None)

///|
pub fn publish_swap_index(index : &SwapIndex) -> Unit {
  swap_index_slot.val = Some(index)
}

///|
pub fn as_swap_index(index : &@indexes.InterestRateIndex) -> &SwapIndex? {
  swap_index_slot.val = None
  @indexes.InterestRateIndex::publish_self(index)
  let result = swap_index_slot.val
  swap_index_slot.val = None
  result
}

///|
pub(open) trait SwapIndex: @indexes.InterestRateIndex {
  fn fixedLegTenor(Self) -> @time.Period
  fn fixedLegConvention(Self) -> @time.BusinessDayConvention
  fn exogenousDiscount(Self) -> Bool
  fn discountingTermStructure(Self) -> @observe.Handle[
    &@yield.YieldTermStructure,
  ]
  fn forwardingTermStructure(Self) -> @observe.Handle[
    &@yield.YieldTermStructure,
  ]
  fn iborIndex(Self) -> @indexes.IborIndex?
  fn overnightIndex(Self) -> @indexes.OvernightIndex?
  fn as_overnight_indexed_swap_index(Self) -> OvernightIndexedSwapIndex? = _
  fn underlyingSwap(Self, @time.Date) -> &@swapbase.Swap raise @base.QlError
  fn underlying_vanilla_swap(Self, @time.Date) -> VanillaSwap raise @base.QlError = _
  fn clone(Self, @observe.Handle[&@yield.YieldTermStructure]) -> &SwapIndex raise @base.QlError
  fn clone_with_tenor(Self, @time.Period) -> &SwapIndex raise @base.QlError = _
}

///|
impl SwapIndex with fn clone_with_tenor(self, tenor) raise {
  let ibor = match SwapIndex::iborIndex(self) {
    Some(index) => index
    None => @base.ql_fail("SwapIndex: Ibor index required for vanilla swap")
  }
  let discounting = if SwapIndex::exogenousDiscount(self) {
    Some(SwapIndex::discountingTermStructure(self))
  } else {
    None
  }
  SwapIndexBase::new(
    @indexes.InterestRateIndex::family_name(self),
    tenor,
    @indexes.InterestRateIndex::fixing_days(self),
    @indexes.InterestRateIndex::currency(self),
    @indexes.InterestRateIndex::fixing_calendar(self),
    SwapIndex::fixedLegTenor(self),
    SwapIndex::fixedLegConvention(self),
    @indexes.InterestRateIndex::day_counter(self),
    ibor,
    discounting?,
  )
}

///|
impl SwapIndex with fn as_overnight_indexed_swap_index(_) {
  None
}

///|
fn build_underlying_vanilla_swap(
  index : &SwapIndex,
  fixing : @time.Date,
) -> VanillaSwap raise @base.QlError {
  @base.ql_require(!@base.is_null(fixing), "null fixing date")
  let ibor = match SwapIndex::iborIndex(index) {
    Some(value) => value
    None => @base.ql_fail("SwapIndex: Ibor index required for vanilla swap")
  }
  let builder = MakeVanillaSwap::new(
      @indexes.InterestRateIndex::tenor(index),
      ibor,
      fixed_rate=0.0,
    )
    .with_effective_date(@indexes.InterestRateIndex::value_date(index, fixing))
    .with_fixed_leg_calendar(@indexes.InterestRateIndex::fixing_calendar(index))
    .with_fixed_leg_day_count(@indexes.InterestRateIndex::day_counter(index))
    .with_fixed_leg_tenor(SwapIndex::fixedLegTenor(index))
    .with_fixed_leg_convention(SwapIndex::fixedLegConvention(index))
    .with_fixed_leg_termination_date_convention(
      SwapIndex::fixedLegConvention(index),
    )
  if SwapIndex::exogenousDiscount(index) {
    ignore(
      builder.with_discounting_term_structure(
        SwapIndex::discountingTermStructure(index),
      ),
    )
  }
  @base.ql_wrap(() => builder.build())
}

///|
impl SwapIndex with fn underlying_vanilla_swap(self, fixing) raise {
  build_underlying_vanilla_swap(self, fixing)
}

///|
pub struct SwapIndexBase {
  priv rate_index : @indexes.InterestRateIndexBase
  priv ibor : @indexes.IborIndex
  priv fixed_tenor : @time.Period
  priv fixed_convention : @time.BusinessDayConvention
  priv discount : @observe.Handle[&@yield.YieldTermStructure]
  priv exogenous_discount : Bool
  priv mut last_swap : (@time.Date, VanillaSwap)?
}

///|
pub fn SwapIndexBase::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  fixed_leg_tenor : @time.Period,
  fixed_leg_convention : @time.BusinessDayConvention,
  fixed_leg_day_counter : @time.DayCounter,
  ibor_index : @indexes.IborIndex,
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let rate_index = @indexes.InterestRateIndexBase::new(
    family_name, tenor, settlement_days, currency, fixing_calendar, fixed_leg_day_counter,
  )
  rate_index.node.register_with(@observe.Observable::node(ibor_index))
  let discount = match discounting {
    Some(curve) => {
      rate_index.node.register_with(@observe.Observable::node(curve))
      curve
    }
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  {
    rate_index,
    ibor: ibor_index,
    fixed_tenor: fixed_leg_tenor.copy(),
    fixed_convention: fixed_leg_convention,
    discount,
    exogenous_discount: discounting is Some(_),
    last_swap: None,
  }
}

///|
pub fn SwapIndexBase::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> VanillaSwap raise {
  @base.ql_require(!@base.is_null(fixing), "null fixing date")
  if self.last_swap is Some((cached_date, swap)) && cached_date == fixing {
    return swap
  }
  let swap = build_underlying_vanilla_swap(self, fixing)
  self.last_swap = Some((fixing, swap))
  swap
}

///|
pub fn SwapIndexBase::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  self.clone_config(
    self.rate_index.tenor_,
    self.ibor.clone(forwarding),
    Some(discounting),
  )
}

///|
pub fn SwapIndexBase::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> Self raise @base.QlError {
  self.clone_config(tenor, self.ibor, self.explicit_discount())
}

///|
fn SwapIndexBase::explicit_discount(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure]? {
  if self.exogenous_discount {
    Some(self.discount)
  } else {
    None
  }
}

///|
fn SwapIndexBase::clone_config(
  self : Self,
  tenor : @time.Period,
  ibor : @indexes.IborIndex,
  discounting : @observe.Handle[&@yield.YieldTermStructure]?,
) -> Self raise @base.QlError {
  let index = self.rate_index
  SwapIndexBase::new(
    index.family_name_,
    tenor,
    index.fixing_days_,
    index.currency_,
    index.fixing_calendar_,
    self.fixed_tenor,
    self.fixed_convention,
    index.day_counter_,
    ibor,
    discounting?,
  )
}

///|
pub impl SwapIndex for SwapIndexBase with fn fixedLegTenor(self) {
  self.fixed_tenor.copy()
}

///|
pub impl SwapIndex for SwapIndexBase with fn fixedLegConvention(self) {
  self.fixed_convention
}

///|
pub impl SwapIndex for SwapIndexBase with fn exogenousDiscount(self) {
  self.exogenous_discount
}

///|
pub impl SwapIndex for SwapIndexBase with fn discountingTermStructure(self) {
  self.discount
}

///|
pub impl SwapIndex for SwapIndexBase with fn forwardingTermStructure(self) {
  self.ibor.ibor_base().term_structure_
}

///|
pub impl SwapIndex for SwapIndexBase with fn iborIndex(self) {
  Some(self.ibor)
}

///|
pub impl SwapIndex for SwapIndexBase with fn overnightIndex(self) {
  @indexes.OvernightIndex::from_ibor_index(self.ibor)
}

///|
pub impl SwapIndex for SwapIndexBase with fn underlyingSwap(self, fixing) {
  @base.ql_wrap(() => self.underlying_vanilla_swap(fixing))
}

///|
pub impl SwapIndex for SwapIndexBase with fn underlying_vanilla_swap(
  self,
  fixing,
) {
  @base.ql_wrap(() => self.underlying_vanilla_swap(fixing))
}

///|
pub impl SwapIndex for SwapIndexBase with fn clone(self, forwarding) {
  self.clone_config(
    self.rate_index.tenor_,
    self.ibor.clone(forwarding),
    self.explicit_discount(),
  )
}

///|
pub impl SwapIndex for SwapIndexBase with fn clone_with_tenor(self, tenor) {
  SwapIndexBase::clone_with_tenor(self, tenor)
}

///|
pub struct OvernightIndexedSwapIndex {
  priv swap_index : SwapIndexBase
  priv overnight : @indexes.OvernightIndex
  priv telescopic_value_dates : Bool
  priv averaging_method : @core.RateAveraging
  priv mut last_swap : (@time.Date, OvernightIndexedSwap)?
}

///|
pub fn OvernightIndexedSwapIndex::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  overnight_index : @indexes.OvernightIndex,
  telescopic_value_dates~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
) -> Self raise @base.QlError {
  let index = @indexes.InterestRateIndex::base(overnight_index)
  let swap_index = SwapIndexBase::new(
    family_name,
    tenor,
    settlement_days,
    currency,
    index.fixing_calendar_,
    @time.Period::new(1, @time.Years),
    @time.ModifiedFollowing,
    index.day_counter_,
    overnight_index.as_ibor_index(),
  )
  {
    swap_index,
    overnight: overnight_index,
    telescopic_value_dates,
    averaging_method,
    last_swap: None,
  }
}

///|
pub fn OvernightIndexedSwapIndex::overnight_index(
  self : Self,
) -> @indexes.OvernightIndex {
  self.overnight
}

///|
pub fn OvernightIndexedSwapIndex::underlying_overnight_swap(
  self : Self,
  fixing : @time.Date,
) -> OvernightIndexedSwap raise {
  @base.ql_require(!@base.is_null(fixing), "null fixing date")
  if self.last_swap is Some((cached_date, swap)) && cached_date == fixing {
    return swap
  }
  let index = self.swap_index.rate_index
  let swap = MakeOIS::new(index.tenor_, self.overnight)
    .with_fixed_rate(0.0)
    .with_effective_date(@indexes.InterestRateIndex::value_date(self, fixing))
    .with_fixed_leg_day_count(index.day_counter_)
    .with_telescopic_value_dates(self.telescopic_value_dates)
    .with_averaging_method(self.averaging_method)
    .build()
  self.last_swap = Some((fixing, swap))
  swap
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn fixedLegTenor(self) {
  SwapIndex::fixedLegTenor(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn fixedLegConvention(
  self,
) {
  SwapIndex::fixedLegConvention(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn exogenousDiscount(self) {
  SwapIndex::exogenousDiscount(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn discountingTermStructure(
  self,
) {
  SwapIndex::discountingTermStructure(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn forwardingTermStructure(
  self,
) {
  SwapIndex::forwardingTermStructure(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn iborIndex(self) {
  SwapIndex::iborIndex(self.swap_index)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn overnightIndex(self) {
  Some(self.overnight)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn as_overnight_indexed_swap_index(
  self,
) {
  Some(self)
}

///|
// QuantLib's typed overnight accessor hides the base VanillaSwap accessor.
pub impl SwapIndex for OvernightIndexedSwapIndex with fn underlyingSwap(
  self,
  fixing,
) {
  SwapIndex::underlyingSwap(self.swap_index, fixing)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn underlying_vanilla_swap(
  self,
  fixing,
) {
  SwapIndex::underlying_vanilla_swap(self.swap_index, fixing)
}

///|
pub impl SwapIndex for OvernightIndexedSwapIndex with fn clone(self, forwarding) {
  SwapIndex::clone(self.swap_index, forwarding)
}

///|
// QuantLib's OvernightIndexedSwapIndex inherits SwapIndex::clone(tenor).
pub impl SwapIndex for OvernightIndexedSwapIndex with fn clone_with_tenor(
  self,
  tenor,
) {
  SwapIndexBase::clone_with_tenor(self.swap_index, tenor)
}

///|
pub impl @indexes.InterestRateIndex for SwapIndexBase with fn publish_self(self) {
  publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for SwapIndexBase with fn base(self) {
  self.rate_index
}

///|
pub impl @indexes.InterestRateIndex for SwapIndexBase with fn maturity_date(
  self,
  value_date,
) {
  let fixing = @indexes.InterestRateIndex::fixing_date(self, value_date)
  let swap = SwapIndex::underlyingSwap(self, fixing)
  @base.ql_wrap(() => @swapbase.Swap::maturity_date(swap))
}

///|
pub impl @indexes.InterestRateIndex for SwapIndexBase with fn forecast_fixing(
  self,
  fixing,
) {
  @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::fair_rate(
      self.underlying_vanilla_swap(fixing),
    )
  })
}

///|
pub impl @observe.Observable for SwapIndexBase with fn node(self) {
  self.rate_index.node
}

///|
pub impl @curvebase.Index for SwapIndexBase with fn name(self) {
  self.rate_index.name_
}

///|
pub impl @curvebase.Index for SwapIndexBase with fn fixing_calendar(self) {
  self.rate_index.fixing_calendar_
}

///|
pub impl @curvebase.Index for SwapIndexBase with fn is_valid_fixing_date(
  self,
  fixing,
) {
  self.rate_index.fixing_calendar_.is_business_day(fixing)
}

///|
pub impl @curvebase.Index for SwapIndexBase with fn fixing(
  self,
  fixing,
  forecast_todays_fixing~ = false,
) {
  @indexes.InterestRateIndex::fixing(self, fixing, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for OvernightIndexedSwapIndex with fn publish_self(
  self,
) {
  publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for OvernightIndexedSwapIndex with fn base(
  self,
) {
  self.swap_index.rate_index
}

///|
pub impl @indexes.InterestRateIndex for OvernightIndexedSwapIndex with fn maturity_date(
  self,
  value_date,
) {
  let fixing = @indexes.InterestRateIndex::fixing_date(self, value_date)
  let swap = SwapIndex::underlyingSwap(self, fixing)
  @base.ql_wrap(() => @swapbase.Swap::maturity_date(swap))
}

///|
pub impl @indexes.InterestRateIndex for OvernightIndexedSwapIndex with fn forecast_fixing(
  self,
  fixing,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.swap_index, fixing)
}

///|
pub impl @observe.Observable for OvernightIndexedSwapIndex with fn node(self) {
  self.swap_index.rate_index.node
}

///|
pub impl @curvebase.Index for OvernightIndexedSwapIndex with fn name(self) {
  self.swap_index.rate_index.name_
}

///|
pub impl @curvebase.Index for OvernightIndexedSwapIndex with fn fixing_calendar(
  self,
) {
  self.swap_index.rate_index.fixing_calendar_
}

///|
pub impl @curvebase.Index for OvernightIndexedSwapIndex with fn is_valid_fixing_date(
  self,
  fixing,
) {
  self.swap_index.rate_index.fixing_calendar_.is_business_day(fixing)
}

///|
pub impl @curvebase.Index for OvernightIndexedSwapIndex with fn fixing(
  self,
  fixing,
  forecast_todays_fixing~ = false,
) {
  @indexes.InterestRateIndex::fixing(self, fixing, forecast_todays_fixing~)
}
