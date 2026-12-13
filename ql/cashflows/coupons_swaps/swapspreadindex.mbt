// Ported from QuantLib v1.44 ql/experimental/coupons/swapspreadindex.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/swapspreadindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
let swap_spread_index_slot : Ref[SwapSpreadIndex?] = Ref(None)

///|
pub fn publish_swap_spread_index(index : SwapSpreadIndex) -> Unit {
  swap_spread_index_slot.val = Some(index)
}

///|
pub fn as_swap_spread_index(
  index : &@indexes.InterestRateIndex,
) -> SwapSpreadIndex? {
  swap_spread_index_slot.val = None
  @indexes.InterestRateIndex::publish_self(index)
  let result = swap_spread_index_slot.val
  swap_spread_index_slot.val = None
  result
}

///|
pub struct SwapSpreadIndex {
  base : @indexes.InterestRateIndexBase
  name : String
  swap_index1 : &SwapIndex
  swap_index2 : &SwapIndex
  gearing1 : Double
  gearing2 : Double
}

///|
pub fn SwapSpreadIndex::new(
  family_name : String,
  swap_index1 : &SwapIndex,
  swap_index2 : &SwapIndex,
  gearing1~ : Double = 1.0,
  gearing2~ : Double = -1.0,
) -> SwapSpreadIndex raise @base.QlError {
  let first = @indexes.InterestRateIndex::base(swap_index1)
  let second = @indexes.InterestRateIndex::base(swap_index2)
  @base.ql_require(
    first.fixing_days_ == second.fixing_days_,
    "index1 fixing days must be equal to index2 fixing days",
  )
  @base.ql_require(
    first.fixing_calendar_.equal(second.fixing_calendar_),
    "index1 fixing calendar must be equal to index2 fixing calendar",
  )
  @base.ql_require(
    first.currency_ == second.currency_,
    "index1 currency must be equal to index2 currency",
  )
  @base.ql_require(
    first.day_counter_.equal(second.day_counter_),
    "index1 day counter must be equal to index2 day counter",
  )
  @base.ql_require(
    @time.Period::equal_checked(
      SwapIndex::fixedLegTenor(swap_index1),
      SwapIndex::fixedLegTenor(swap_index2),
    ),
    "index1 fixed leg tenor must be equal to index2 fixed leg tenor",
  )
  @base.ql_require(
    SwapIndex::fixedLegConvention(swap_index1) ==
    SwapIndex::fixedLegConvention(swap_index2),
    "index1 fixed leg convention must be equal to index2 fixed leg convention",
  )
  let base = @indexes.InterestRateIndexBase::new(
    family_name,
    first.tenor_,
    first.fixing_days_,
    first.currency_,
    first.fixing_calendar_,
    first.day_counter_,
  )
  base.node.register_with_observables(@observe.Observable::node(swap_index1))
  base.node.register_with_observables(@observe.Observable::node(swap_index2))
  let name = @indexes.InterestRateIndex::name(swap_index1) +
    "(" +
    gearing1.to_string() +
    ") + " +
    @indexes.InterestRateIndex::name(swap_index2) +
    "(" +
    gearing2.to_string() +
    ")"
  { base, name, swap_index1, swap_index2, gearing1, gearing2, }
}

///|
pub fn SwapSpreadIndex::swapIndex1(self : SwapSpreadIndex) -> &SwapIndex {
  self.swap_index1
}

///|
pub fn SwapSpreadIndex::swapIndex2(self : SwapSpreadIndex) -> &SwapIndex {
  self.swap_index2
}

///|
pub fn SwapSpreadIndex::gearing1(self : SwapSpreadIndex) -> Double {
  self.gearing1
}

///|
pub fn SwapSpreadIndex::gearing2(self : SwapSpreadIndex) -> Double {
  self.gearing2
}

///|
pub impl @indexes.InterestRateIndex for SwapSpreadIndex with fn publish_self(
  self,
) {
  publish_swap_spread_index(self)
}

///|
pub impl @indexes.InterestRateIndex for SwapSpreadIndex with fn base(self) {
  self.base
}

///|
pub impl @indexes.InterestRateIndex for SwapSpreadIndex with fn maturity_date(
  _self,
  _value_date,
) raise @base.QlError {
  @base.ql_fail("SwapSpreadIndex does not provide a single maturity date")
}

///|
pub impl @indexes.InterestRateIndex for SwapSpreadIndex with fn forecast_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  self.gearing1 *
  @curvebase.Index::fixing(
    self.swap_index1,
    fixing_date,
    forecast_todays_fixing=false,
  ) +
  self.gearing2 *
  @curvebase.Index::fixing(
    self.swap_index2,
    fixing_date,
    forecast_todays_fixing=false,
  )
}

///|
pub impl @observe.Observable for SwapSpreadIndex with fn node(self) {
  self.base.node
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn name(self) {
  self.name
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn fixing_calendar(self) {
  self.base.fixing_calendar_
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn is_valid_fixing_date(
  self,
  fixing_date,
) raise @base.QlError {
  self.base.fixing_calendar_.is_business_day(fixing_date)
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn allows_native_fixings(
  _self,
) {
  false
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn fixing(
  self,
  fixing_date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, fixing_date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for SwapSpreadIndex with fn past_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  let fixing1 = @curvebase.Index::past_fixing(self.swap_index1, fixing_date)
  let fixing2 = @curvebase.Index::past_fixing(self.swap_index2, fixing_date)
  if @base.is_null(fixing1) || @base.is_null(fixing2) {
    @base.null()
  } else {
    self.gearing1 * fixing1 + self.gearing2 * fixing2
  }
}
