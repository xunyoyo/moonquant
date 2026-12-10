// Ported from QuantLib v1.44 ql/cashflows/stubiborcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/stubiborcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
pub(all) enum StubIndexConvention {
  ClosestIndex
  Interpolated
}

///|
pub struct StubIndexSelection {
  priv convention : StubIndexConvention
  priv indices : Array[@indexes.IborIndex]
}

///|
pub fn StubIndexSelection::new(
  convention : StubIndexConvention,
  indices : ArrayView[@indexes.IborIndex?],
) -> Self raise @base.QlError {
  @base.ql_require(
    !indices.is_empty(),
    "no candidate indices provided for stub index selection",
  )
  let candidates = []
  for candidate in indices {
    @base.ql_require(
      candidate is Some(_),
      "null candidate index for stub index selection",
    )
    match candidate {
      Some(index) => candidates.push(index)
      None => ()
    }
  }
  { convention, indices: candidates, }
}

///|
pub fn StubIndexSelection::default_selection() -> Self {
  { convention: ClosestIndex, indices: [], }
}

///|
pub fn StubIndexSelection::empty(self : Self) -> Bool {
  self.indices.is_empty()
}

///|
pub fn StubIndexSelection::convention(self : Self) -> StubIndexConvention {
  self.convention
}

///|
pub fn StubIndexSelection::indices(self : Self) -> Array[@indexes.IborIndex] {
  self.indices.copy()
}

///|
pub(all) struct WeightedIndexComponent {
  index : @indexes.IborIndex
  weight : Double
}

///|
pub struct WeightedIndex {
  priv base : @indexes.InterestRateIndexBase
  priv name : String
  priv components : Array[WeightedIndexComponent]
}

///|
pub fn WeightedIndex::new(
  components : ArrayView[WeightedIndexComponent],
) -> Self raise @base.QlError {
  @base.ql_require(
    !components.is_empty(),
    "no components given for weighted index",
  )
  let first = @indexes.InterestRateIndex::base(components[0].index)
  let mut longest = first.tenor_
  for component in components {
    let index = @indexes.InterestRateIndex::base(component.index)
    @base.ql_require(
      index.fixing_days_ == first.fixing_days_,
      "component fixing days do not match",
    )
    @base.ql_require(
      index.fixing_calendar_.equal(first.fixing_calendar_),
      "component fixing calendar does not match",
    )
    @base.ql_require(
      index.day_counter_.equal(first.day_counter_),
      "component day counter does not match",
    )
    @base.ql_require(
      index.currency_ == first.currency_,
      "component currency does not match",
    )
    if index.tenor_.greater_than(longest) {
      longest = index.tenor_
    }
  }
  let base = @indexes.InterestRateIndexBase::new(
    "Weighted",
    longest,
    first.fixing_days_,
    first.currency_,
    first.fixing_calendar_,
    first.day_counter_,
  )
  let mut name = ""
  let copied = []
  for i, component in components {
    base.node.register_with(@observe.Observable::node(component.index))
    if i > 0 {
      name += " + "
    }
    name += @curvebase.Index::name(component.index) +
      "(" +
      component.weight.to_string() +
      ")"
    copied.push(component)
  }
  base.node.register_with(@curvebase.IndexManager::instance().notifier(name))
  { base, name, components: copied, }
}

///|
pub fn WeightedIndex::components(self : Self) -> Array[WeightedIndexComponent] {
  self.components.copy()
}

///|
pub fn WeightedIndex::clone(
  _self : Self,
  _forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  @base.ql_fail(
    "StubIborCoupon::WeightedIndex cannot be relinked to a single forwarding curve; relink its components instead",
  )
}

///|
pub impl @indexes.InterestRateIndex for WeightedIndex with fn base(self) {
  self.base
}

///|
pub impl @indexes.InterestRateIndex for WeightedIndex with fn maturity_date(
  self,
  value_date,
) raise @base.QlError {
  let mut maturity = @time.Date::min_date()
  for component in self.components {
    let end = component.index.maturity_date(value_date)
    if end > maturity {
      maturity = end
    }
  }
  maturity
}

///|
pub impl @indexes.InterestRateIndex for WeightedIndex with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  let mut result = 0.0
  for component in self.components {
    result += component.weight * @curvebase.Index::fixing(component.index, date)
  }
  result
}

///|
pub impl @observe.Observable for WeightedIndex with fn node(self) {
  self.base.node
}

///|
pub impl @curvebase.Index for WeightedIndex with fn name(self) {
  self.name
}

///|
pub impl @curvebase.Index for WeightedIndex with fn fixing_calendar(self) {
  self.base.fixing_calendar_
}

///|
pub impl @curvebase.Index for WeightedIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  self.base.fixing_calendar_.is_business_day(date)
}

///|
pub impl @curvebase.Index for WeightedIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for WeightedIndex with fn past_fixing(self, date) raise @base.QlError {
  let mut result = 0.0
  for component in self.components {
    let fixing = @curvebase.Index::past_fixing(component.index, date)
    if @base.is_null(fixing) {
      return @base.null()
    }
    result += component.weight * fixing
  }
  result
}

///|
pub impl @curvebase.Index for WeightedIndex with fn allows_native_fixings(_self) {
  false
}

///|
fn StubIndexSelection::weighted_index(
  self : Self,
  fixing_date : @time.Date,
  start : @time.Date,
  end : @time.Date,
) -> WeightedIndex raise @base.QlError {
  let candidates = []
  for index in self.indices {
    let value_date = @indexes.InterestRateIndex::value_date(index, fixing_date)
    @base.ql_require(
      value_date == start,
      "candidate index value date does not match accrual start date",
    )
    candidates.push((index.maturity_date(value_date), index))
  }
  candidates.sort_by((left, right) => Compare::compare(left.0, right.0))
  for i = 1; i < candidates.length(); i = i + 1 {
    @base.ql_require(
      candidates[i - 1].0 < candidates[i].0,
      "duplicate candidate index maturity",
    )
  }
  match self.convention {
    ClosestIndex => {
      let mut closest = candidates[0]
      for candidate in candidates {
        if candidate.0.days_since(end).abs() < closest.0.days_since(end).abs() {
          closest = candidate
        }
      }
      WeightedIndex::new([{ index: closest.1, weight: 1.0, }])
    }
    Interpolated => {
      let mut upper = 0
      while upper < candidates.length() && candidates[upper].0 < end {
        upper += 1
      }
      @base.ql_require(
        upper < candidates.length(),
        "index maturities do not bracket irregular coupon end date",
      )
      let (upper_date, upper_index) = candidates[upper]
      if upper_date == end {
        return WeightedIndex::new([{ index: upper_index, weight: 1.0, }])
      }
      @base.ql_require(
        upper > 0,
        "index maturities do not bracket irregular coupon end date",
      )
      let (lower_date, lower_index) = candidates[upper - 1]
      let weight = end.days_since(lower_date).to_double() /
        upper_date.days_since(lower_date).to_double()
      WeightedIndex::new([
        { index: lower_index, weight: 1.0 - weight, },
        { index: upper_index, weight, },
      ])
    }
  }
}

///|
pub struct StubIborCoupon {
  priv ibor : IborCouponBase
  priv selection : StubIndexSelection
}

///|
pub fn StubIborCoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  fixing_days : Int32,
  selection : StubIndexSelection,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  is_in_arrears~ : Bool = false,
  ex_coupon_date~ : @time.Date = @base.null(),
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> Self raise @base.QlError {
  @base.ql_require(
    !selection.empty(),
    "StubIborCoupon requires a non-empty stub index selection",
  )
  @base.ql_require(
    !is_in_arrears,
    "stub index selection is not supported for in-arrears coupons",
  )
  let first = @indexes.InterestRateIndex::base(selection.indices[0])
  let fixing_date = first.fixing_calendar_.advance(
    start_date,
    -fixing_days,
    @time.Days,
    convention=fixing_convention,
  )
  let weighted = selection.weighted_index(fixing_date, start_date, end_date)
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    fixing_days,
    weighted,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
    day_counter~,
    is_in_arrears~,
    ex_coupon_date~,
    fixing_convention~,
  )
  for component in weighted.components {
    @base.ql_require(
      @indexes.InterestRateIndex::value_date(
        component.index,
        FloatingRateCoupon::fixingDate(floating),
      ) ==
      start_date,
      "component value date for the coupon fixing date does not match accrual start date",
    )
  }
  let ibor = {
    floating,
    ibor_index: weighted.components[weighted.components.length() - 1].index,
    fixing_date,
    weighted_index: Some(weighted),
    cached_data_initialized: false,
    fixing_value_date: @base.null(),
    fixing_end_date: @base.null(),
    fixing_maturity_date: @base.null(),
    spanning_time: @base.null(),
    spanning_time_index_maturity: @base.null(),
  }
  { ibor, selection, }
}

///|
pub fn StubIborCoupon::stub_index_selection(self : Self) -> StubIndexSelection {
  self.selection
}

///|
pub fn StubIborCoupon::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
let stub_coupon_slot : Ref[StubIborCoupon?] = Ref(None)

///|
pub fn as_stub_ibor_coupon(cashflow : &@core.CashFlow) -> StubIborCoupon? {
  stub_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let coupon = stub_coupon_slot.val
  stub_coupon_slot.val = None
  coupon
}

///|
pub impl IborCoupon for StubIborCoupon with fn ibor_coupon_base(self) {
  self.ibor
}

///|
pub impl FloatingRateCoupon for StubIborCoupon with fn floating_rate_base(self) {
  self.ibor.floating
}

///|
pub impl FloatingRateCoupon for StubIborCoupon with fn fixingDate(self) raise @base.QlError {
  self.ibor.fixing_date
}

///|
pub impl FloatingRateCoupon for StubIborCoupon with fn indexFixing(self) raise @base.QlError {
  IborCoupon::indexFixing(self)
}

///|
pub impl FloatingRateCoupon for StubIborCoupon with fn setPricer(self, pricer) raise @base.QlError {
  FloatingRateCoupon::setPricer(self.ibor, pricer)
}

///|
pub impl @core.Coupon for StubIborCoupon with fn coupon_base(self) {
  self.ibor.floating.coupon
}

///|
pub impl @core.Coupon for StubIborCoupon with fn day_counter(self) {
  self.ibor.floating.day_counter
}

///|
pub impl @core.Coupon for StubIborCoupon with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for StubIborCoupon with fn accrued_amount(self, date) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for StubIborCoupon with fn amount(self) raise @base.QlError {
  @core.CashFlow::amount(self.ibor)
}

///|
pub impl @core.CashFlow for StubIborCoupon with fn cashflow_base(self) {
  self.ibor.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for StubIborCoupon with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for StubIborCoupon with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  ibor_coupon_slot.val = Some(self.ibor)
  stub_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for StubIborCoupon with fn node(self) {
  @observe.Observable::node(self.ibor)
}

///|
pub impl @observe.Event for StubIborCoupon with fn date(self) {
  @observe.Event::date(self.ibor)
}

///|
pub impl @observe.LazyObjectBehavior for StubIborCoupon with fn base(self) {
  @observe.LazyObjectBehavior::base(self.ibor)
}

///|
pub impl @observe.LazyObjectBehavior for StubIborCoupon with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}
