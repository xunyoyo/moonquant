// Ported from QuantLib v1.44 ql/instruments/zerocouponswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/zerocouponswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki

///|
/// Zero-coupon interest rate swap with one fixed and one compounded floating payment.
pub struct ZeroCouponSwap {
  priv base : @swap.SwapBase
  priv type_ : @swap.SwapType
  priv base_nominal : Double
  priv start_date : @time.Date
  priv maturity_date : @time.Date
  priv ibor_index : @indexes.IborIndex
}

///|
pub fn ZeroCouponSwap::new(
  type_ : @swap.SwapType,
  base_nominal : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
  fixed_payment : Double,
  ibor_index : @indexes.IborIndex,
  payment_calendar : @time.Calendar,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  payment_lag~ : Int32 = 0,
) -> Self raise @base.QlError {
  let (state, fixed_payment_date) = zero_coupon_swap_base(
    type_, base_nominal, start_date, maturity_date, ibor_index, payment_calendar,
    payment_convention, payment_lag,
  )
  let fixed_cashflow = @core.SimpleCashFlow::new(
    fixed_payment, fixed_payment_date,
  )
  state.legs[0] = [fixed_cashflow]
  state
  .instrument()
  .node()
  .register_with(@observe.Observable::node(fixed_cashflow))
  { base: state, type_, base_nominal, start_date, maturity_date, ibor_index, }
}

///|
pub fn ZeroCouponSwap::with_fixed_rate(
  type_ : @swap.SwapType,
  base_nominal : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
  fixed_rate : Double,
  fixed_day_counter : @time.DayCounter,
  ibor_index : @indexes.IborIndex,
  payment_calendar : @time.Calendar,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  payment_lag~ : Int32 = 0,
) -> Self raise @base.QlError {
  let (state, fixed_payment_date) = zero_coupon_swap_base(
    type_, base_nominal, start_date, maturity_date, ibor_index, payment_calendar,
    payment_convention, payment_lag,
  )
  let interest = @curvebase.InterestRate::from_rate(
    fixed_rate,
    fixed_day_counter,
    @curvebase.Compounded,
    @time.Annual,
  )
  let fixed_cashflow = @core.FixedRateCoupon::with_interest_rate(
    fixed_payment_date, base_nominal, interest, start_date, maturity_date,
  )
  state.legs[0] = [fixed_cashflow]
  state
  .instrument()
  .node()
  .register_with(@observe.Observable::node(fixed_cashflow))
  { base: state, type_, base_nominal, start_date, maturity_date, ibor_index, }
}

///|
fn zero_coupon_swap_base(
  type_ : @swap.SwapType,
  base_nominal : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
  ibor_index : @indexes.IborIndex,
  payment_calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  payment_lag : Int32,
) -> (@swap.SwapBase, @time.Date) raise @base.QlError {
  @base.ql_require(!(base_nominal < 0.0), "base nominal cannot be negative")
  @base.ql_require(
    start_date < maturity_date,
    "start date (\{start_date}) later than or equal to maturity date (\{maturity_date})",
  )
  @base.ql_require(payment_lag >= 0, "negative payment delay")
  let payment_date = payment_calendar.advance(
    maturity_date,
    payment_lag,
    @time.Days,
    convention=payment_convention,
  )
  let schedule = @schedules.Schedule::new(
    start_date,
    maturity_date,
    @indexes.InterestRateIndex::tenor(ibor_index),
    @indexes.InterestRateIndex::fixing_calendar(ibor_index),
    @indexes.IborIndex::business_day_convention(ibor_index),
    @indexes.IborIndex::business_day_convention(ibor_index),
    @time.Backward,
    @indexes.IborIndex::end_of_month(ibor_index),
  )
  let coupon = @coupons_swaps.MultipleResetsCouponBase::new(
    payment_date,
    base_nominal,
    schedule,
    @indexes.InterestRateIndex::fixing_days(ibor_index),
    ibor_index,
    day_counter=@indexes.InterestRateIndex::day_counter(ibor_index),
  )
  @coupons_swaps.FloatingRateCoupon::setPricer(
    coupon,
    @coupons_swaps.CompoundingMultipleResetsPricer::new(),
  )
  let base = @swap.SwapBase::with_number_of_legs(2)
  base.legs[1] = [coupon]
  base.payer[0] = match type_ {
    @swap.Payer => -1.0
    @swap.Receiver => 1.0
  }
  base.payer[1] = -base.payer[0]
  base.instrument().node().register_with(@observe.Observable::node(coupon))
  (base, payment_date)
}

///|
pub fn ZeroCouponSwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn ZeroCouponSwap::baseNominal(self : Self) -> Double {
  self.base_nominal
}

///|
pub fn ZeroCouponSwap::startDate(self : Self) -> @time.Date {
  self.start_date
}

///|
pub fn ZeroCouponSwap::maturityDate(self : Self) -> @time.Date {
  self.maturity_date
}

///|
pub fn ZeroCouponSwap::iborIndex(self : Self) -> @indexes.IborIndex {
  self.ibor_index
}

///|
pub fn ZeroCouponSwap::fixedLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.legs[0].copy()
}

///|
pub fn ZeroCouponSwap::floatingLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.legs[1].copy()
}

///|
pub fn ZeroCouponSwap::fixedPayment(self : Self) -> Double raise @base.QlError {
  @core.CashFlow::amount(self.base.legs[0][0])
}

///|
pub fn ZeroCouponSwap::fixedLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[0])
}

///|
pub fn ZeroCouponSwap::floatingLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[1])
}

///|
pub fn ZeroCouponSwap::fairFixedPayment(
  self : Self,
) -> Double raise @base.QlError {
  let npv = self.floatingLegNPV()
  let discount = @base.ql_wrap(() => @swap.Swap::end_discounts(self, 0))
  npv / (discount * self.base.payer[1])
}

///|
pub fn ZeroCouponSwap::fairFixedRate(
  self : Self,
  day_counter : @time.DayCounter,
) -> Double raise @base.QlError {
  let compound = self.fairFixedPayment() / self.base_nominal + 1.0
  @curvebase.InterestRate::implied_rate_between(
    compound,
    day_counter,
    @curvebase.Compounded,
    @time.Annual,
    self.start_date,
    self.maturity_date,
  ).rate()
}

///|
pub impl @observe.Observable for ZeroCouponSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for ZeroCouponSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for ZeroCouponSwap with fn is_expired(self) raise {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for ZeroCouponSwap with fn setup_expired(self) {
  self.base.setup_expired()
}

///|
pub impl @valuation.Instrument for ZeroCouponSwap with fn deep_update(self) {
  self.base.deep_update(self)
}

///|
pub impl @swap.Swap for ZeroCouponSwap with fn swap_base(self) {
  self.base
}

///|
pub impl @swap.Swap for ZeroCouponSwap with fn start_date(self) raise {
  self.start_date
}

///|
pub impl @swap.Swap for ZeroCouponSwap with fn maturity_date(self) raise {
  self.maturity_date
}

///|
pub impl @swap.Swap for ZeroCouponSwap with fn setup_arguments(self, arguments) {
  arguments.legs = self.base.legs.map(leg => leg.copy())
  arguments.payer = self.base.payer.copy()
}

///|
pub impl @swap.Swap for ZeroCouponSwap with fn fetch_results(self, results) raise {
  @swap.Swap::fetch_results(self.base, results)
}
