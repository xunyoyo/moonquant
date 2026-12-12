// Ported from QuantLib v1.44 ql/cashflows/iborcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/iborcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2017 Joseph Jeisman

///|
pub struct IborCouponBase {
  floating : FloatingRateCouponBase
  ibor_index : @indexes.IborIndex
  priv weighted_index : WeightedIndex?
  fixing_date : @time.Date
  mut cached_data_initialized : Bool
  mut fixing_value_date : @time.Date
  mut fixing_end_date : @time.Date
  mut fixing_maturity_date : @time.Date
  mut spanning_time : Double
  mut spanning_time_index_maturity : Double
}

///|
pub(open) trait IborCoupon: FloatingRateCoupon {
  fn ibor_coupon_base(Self) -> IborCouponBase
  fn iborIndex(Self) -> @indexes.IborIndex = _
  fn hasFixed(Self) -> Bool raise @base.QlError = _
  fn fixingDate(Self) -> @time.Date raise @base.QlError = _
  fn indexFixing(Self) -> Double raise @base.QlError = _
  fn fixingValueDate(Self) -> @time.Date raise @base.QlError = _
  fn fixingEndDate(Self) -> @time.Date raise @base.QlError = _
  fn fixingMaturityDate(Self) -> @time.Date raise @base.QlError = _
  fn spanningTime(Self) -> Double raise @base.QlError = _
  fn spanningTimeIndexMaturity(Self) -> Double raise @base.QlError = _
}

///|
pub fn IborCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  fixing_days : Int32,
  index : @indexes.IborIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  is_in_arrears~ : Bool = false,
  ex_coupon_date~ : @time.Date = @base.null(),
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> IborCouponBase raise @base.QlError {
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    fixing_days,
    index,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
    day_counter~,
    is_in_arrears~,
    ex_coupon_date~,
    fixing_convention~,
  )
  {
    floating,
    ibor_index: index,
    weighted_index: None,
    fixing_date: FloatingRateCoupon::fixingDate(floating),
    cached_data_initialized: false,
    fixing_value_date: @base.null(),
    fixing_end_date: @base.null(),
    fixing_maturity_date: @base.null(),
    spanning_time: @base.null(),
    spanning_time_index_maturity: @base.null(),
  }
}

///|
pub impl FloatingRateCoupon for IborCouponBase with fn floating_rate_base(self) {
  self.floating
}

///|
let ibor_coupon_slot : Ref[IborCouponBase?] = Ref(None)

///|
pub fn as_ibor_coupon(cashflow : &@core.CashFlow) -> IborCouponBase? {
  ibor_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = ibor_coupon_slot.val
  ibor_coupon_slot.val = None
  result
}

///|
pub impl IborCoupon for IborCouponBase with fn ibor_coupon_base(self) {
  self
}

///|
impl IborCoupon with fn iborIndex(self) {
  self.ibor_coupon_base().ibor_index
}

///|
impl IborCoupon with fn fixingDate(self) raise @base.QlError {
  self.ibor_coupon_base().fixing_date
}

///|
impl IborCoupon with fn hasFixed(self) raise @base.QlError {
  let date = self.ibor_coupon_base().fixing_date
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if date < today {
    true
  } else if date > today {
    false
  } else {
    if @observe.Settings::current().enforces_todays_historic_fixings() {
      return true
    }
    match self.ibor_coupon_base().weighted_index {
      Some(index) =>
        index
        .components()
        .all(component => {
          @curvebase.Index::has_historical_fixing(component.index, date)
        })
      None => @curvebase.Index::has_historical_fixing(self.iborIndex(), date)
    }
  }
}

///|
impl IborCoupon with fn indexFixing(self) raise @base.QlError {
  let coupon = self.ibor_coupon_base()
  if coupon.weighted_index is Some(index) {
    return @curvebase.Index::fixing(index, coupon.fixing_date)
  }
  coupon.initialize_cached_data()
  let index = self.iborIndex()
  if IborCoupon::hasFixed(self) {
    let fixing = @curvebase.Index::past_fixing(index, coupon.fixing_date)
    @base.ql_require(
      !@base.is_null(fixing),
      "Missing " +
      @curvebase.Index::name(index) +
      " fixing for " +
      Show::to_string(coupon.fixing_date),
    )
    fixing
  } else {
    let forwarding = index.forwarding_term_structure()
    @base.ql_require(
      !forwarding.empty(),
      "null term structure set to this instance of " +
      @curvebase.Index::name(index),
    )
    let curve = forwarding.get()
    (
      curve.discount(coupon.fixing_value_date) /
      curve.discount(coupon.fixing_end_date) -
      1.0
    ) /
    coupon.spanning_time
  }
}

///|
pub impl FloatingRateCoupon for IborCouponBase with fn indexFixing(self) raise @base.QlError {
  IborCoupon::indexFixing(self)
}

///|
fn IborCouponBase::initialize_cached_data(
  self : IborCouponBase,
) -> Unit raise @base.QlError {
  let pricer = match self.floating.pricer {
    Some(pricer) => pricer.as_ibor_pricer()
    None => None
  }
  match pricer {
    Some(pricer) => pricer.initializeCachedData(self)
    None =>
      @base.ql_fail(
        "IborCoupon: pricer not set or not derived from IborCouponPricer",
      )
  }
}

///|
pub impl FloatingRateCoupon for IborCouponBase with fn setPricer(self, pricer) raise @base.QlError {
  self.cached_data_initialized = false
  self.floating.set_pricer_base(pricer)
}

///|
impl IborCoupon with fn fixingValueDate(self) raise @base.QlError {
  let base = self.ibor_coupon_base()
  base.initialize_cached_data()
  base.fixing_value_date
}

///|
impl IborCoupon with fn fixingMaturityDate(self) raise @base.QlError {
  let base = self.ibor_coupon_base()
  base.initialize_cached_data()
  base.fixing_maturity_date
}

///|
impl IborCoupon with fn fixingEndDate(self) raise @base.QlError {
  let base = self.ibor_coupon_base()
  base.initialize_cached_data()
  base.fixing_end_date
}

///|
impl IborCoupon with fn spanningTime(self) raise @base.QlError {
  let base = self.ibor_coupon_base()
  base.initialize_cached_data()
  base.spanning_time
}

///|
impl IborCoupon with fn spanningTimeIndexMaturity(self) raise @base.QlError {
  let base = self.ibor_coupon_base()
  base.initialize_cached_data()
  base.spanning_time_index_maturity
}

///|
pub impl @core.Coupon for IborCouponBase with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for IborCouponBase with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for IborCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for IborCouponBase with fn accrued_amount(self, date) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for IborCouponBase with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for IborCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for IborCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for IborCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  ibor_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for IborCouponBase with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for IborCouponBase with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for IborCouponBase with fn base(self) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for IborCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
let ibor_coupon_using_at_par : Ref[Bool] = Ref(true)

///|
pub fn createAtParCoupons() -> Unit {
  ibor_coupon_using_at_par.val = true
}

///|
pub fn createIndexedCoupons() -> Unit {
  ibor_coupon_using_at_par.val = false
}

///|
pub fn usingAtParCoupons() -> Bool {
  ibor_coupon_using_at_par.val
}

///|
pub struct IborLeg {
  schedule : @schedules.Schedule
  index : @indexes.IborIndex
  mut notionals : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut payment_lag : Int32
  mut payment_calendar : @time.Calendar
  mut fixing_days : Array[Int32]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut caps : Array[Double]
  mut floors : Array[Double]
  mut in_arrears : Bool
  mut zero_payments : Bool
  mut fixing_convention : @time.BusinessDayConvention
  mut ex_coupon_period : @time.Period
  mut ex_coupon_calendar : @time.Calendar
  mut ex_coupon_adjustment : @time.BusinessDayConvention
  mut ex_coupon_end_of_month : Bool
  mut use_indexed_coupons : Bool?
  priv mut stub_index_selection : StubIndexSelection
}

///|
pub fn IborLeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
) -> IborLeg {
  {
    schedule,
    index,
    notionals: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    payment_lag: 0,
    payment_calendar: @time.Calendar::new(),
    fixing_days: [],
    gearings: [],
    spreads: [],
    caps: [],
    floors: [],
    in_arrears: false,
    zero_payments: false,
    fixing_convention: @time.Preceding,
    ex_coupon_period: @time.Period::new(0, @time.Days),
    ex_coupon_calendar: @time.Calendar::new(),
    ex_coupon_adjustment: @time.Unadjusted,
    ex_coupon_end_of_month: false,
    use_indexed_coupons: None,
    stub_index_selection: StubIndexSelection::default_selection(),
  }
}

///|
pub fn IborLeg::with_notional(self : IborLeg, notional : Double) -> IborLeg {
  self.notionals = [notional]
  self
}

///|
pub fn IborLeg::with_notionals(
  self : IborLeg,
  notionals : Array[Double],
) -> IborLeg {
  self.notionals = notionals.copy()
  self
}

///|
pub fn IborLeg::with_payment_day_counter(
  self : IborLeg,
  day_counter : @time.DayCounter,
) -> IborLeg {
  self.payment_day_counter = day_counter
  self
}

///|
pub fn IborLeg::with_payment_adjustment(
  self : IborLeg,
  convention : @time.BusinessDayConvention,
) -> IborLeg {
  self.payment_adjustment = convention
  self
}

///|
pub fn IborLeg::with_payment_lag(self : IborLeg, lag : Int32) -> IborLeg {
  self.payment_lag = lag
  self
}

///|
pub fn IborLeg::with_payment_calendar(
  self : IborLeg,
  calendar : @time.Calendar,
) -> IborLeg {
  self.payment_calendar = calendar
  self
}

///|
pub fn IborLeg::with_fixing_days(
  self : IborLeg,
  fixing_days : Int32,
) -> IborLeg {
  self.fixing_days = [fixing_days]
  self
}

///|
pub fn IborLeg::with_fixing_days_array(
  self : IborLeg,
  fixing_days : Array[Int32],
) -> IborLeg {
  self.fixing_days = fixing_days.copy()
  self
}

///|
pub fn IborLeg::with_gearing(self : IborLeg, gearing : Double) -> IborLeg {
  self.gearings = [gearing]
  self
}

///|
pub fn IborLeg::with_gearings(
  self : IborLeg,
  gearings : Array[Double],
) -> IborLeg {
  self.gearings = gearings.copy()
  self
}

///|
pub fn IborLeg::with_spread(self : IborLeg, spread : Double) -> IborLeg {
  self.spreads = [spread]
  self
}

///|
pub fn IborLeg::with_spreads(
  self : IborLeg,
  spreads : Array[Double],
) -> IborLeg {
  self.spreads = spreads.copy()
  self
}

///|
pub fn IborLeg::with_cap(self : IborLeg, cap : Double) -> IborLeg {
  self.caps = [cap]
  self
}

///|
pub fn IborLeg::with_caps(self : IborLeg, caps : Array[Double]) -> IborLeg {
  self.caps = caps.copy()
  self
}

///|
pub fn IborLeg::with_floor(self : IborLeg, floor : Double) -> IborLeg {
  self.floors = [floor]
  self
}

///|
pub fn IborLeg::with_floors(self : IborLeg, floors : Array[Double]) -> IborLeg {
  self.floors = floors.copy()
  self
}

///|
pub fn IborLeg::in_arrears(self : IborLeg, flag~ : Bool = true) -> IborLeg {
  self.in_arrears = flag
  self
}

///|
pub fn IborLeg::with_zero_payments(
  self : IborLeg,
  flag~ : Bool = true,
) -> IborLeg {
  self.zero_payments = flag
  self
}

///|
pub fn IborLeg::with_fixing_convention(
  self : IborLeg,
  convention : @time.BusinessDayConvention,
) -> IborLeg {
  self.fixing_convention = convention
  self
}

///|
pub fn IborLeg::with_ex_coupon_period(
  self : IborLeg,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month~ : Bool = false,
) -> IborLeg {
  self.ex_coupon_period = period.copy()
  self.ex_coupon_calendar = calendar
  self.ex_coupon_adjustment = convention
  self.ex_coupon_end_of_month = end_of_month
  self
}

///|
pub fn IborLeg::with_indexed_coupons(
  self : IborLeg,
  indexed~ : Bool = true,
) -> IborLeg {
  self.use_indexed_coupons = Some(indexed)
  self
}

///|
pub fn IborLeg::with_at_par_coupons(
  self : IborLeg,
  at_par~ : Bool = true,
) -> IborLeg {
  self.use_indexed_coupons = Some(!at_par)
  self
}

///|
pub fn IborLeg::with_stub_index_selection(
  self : IborLeg,
  selection : StubIndexSelection,
) -> IborLeg {
  self.stub_index_selection = selection
  self
}

///|
pub fn IborLeg::build(
  self : IborLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let make_coupon = fn(spec : @core.FloatingCouponSpec) -> &@core.Coupon raise {
    IborCouponBase::new(
      spec.payment_date,
      spec.nominal,
      spec.accrual_start_date,
      spec.accrual_end_date,
      spec.fixing_days,
      self.index,
      gearing=spec.gearing,
      spread=spec.spread,
      reference_period_start=spec.reference_period_start,
      reference_period_end=spec.reference_period_end,
      day_counter=spec.payment_day_counter,
      is_in_arrears=spec.is_in_arrears,
      ex_coupon_date=spec.ex_coupon_date,
      fixing_convention=spec.fixing_convention,
    )
  }
  let make_capped_coupon = fn(
    spec : @core.FloatingCouponSpec,
  ) -> &@core.Coupon raise {
    let underlying = make_coupon(spec)
    let floating_coupon = match as_floating_rate_coupon(underlying) {
      Some(value) => value
      None => @base.ql_fail("IborLeg: floating coupon conversion failed")
    }
    CappedFlooredCouponBase::new(
      floating_coupon,
      cap=spec.cap,
      floor=spec.floor,
    )
  }
  let leg = @base.ql_wrap(fn() raise {
    @core.floating_leg(
      self.schedule,
      self.notionals,
      () => @indexes.InterestRateIndex::fixing_days(self.index),
      self.payment_day_counter,
      self.payment_adjustment,
      self.fixing_days,
      self.gearings,
      self.spreads,
      self.caps,
      self.floors,
      self.in_arrears,
      self.zero_payments,
      make_coupon,
      make_capped_coupon,
      payment_lag=self.payment_lag,
      payment_calendar=self.payment_calendar,
      ex_coupon_period=self.ex_coupon_period,
      ex_coupon_calendar=self.ex_coupon_calendar,
      ex_coupon_adjustment=self.ex_coupon_adjustment,
      ex_coupon_end_of_month=self.ex_coupon_end_of_month,
      fixing_convention=self.fixing_convention,
    )
  })
  if !self.stub_index_selection.empty() {
    @base.ql_require(
      self.caps.is_empty() && self.floors.is_empty(),
      "stub index conventions are not supported for capped/floored Ibor legs",
    )
    @base.ql_require(
      !self.in_arrears,
      "stub index conventions are not supported for in-arrears Ibor legs",
    )
    @base.ql_require(
      self.use_indexed_coupons.unwrap_or(!usingAtParCoupons()),
      "stub index conventions require indexed coupons",
    )
    @base.ql_require(
      self.schedule.has_is_regular(),
      "schedule does not provide regularity information for stub index selection",
    )
    for i, cashflow in leg {
      if !self.schedule.is_regular(i + 1) &&
        as_ibor_coupon(cashflow) is Some(coupon) {
        let floating = coupon.floating
        let accrual = floating.coupon
        leg[i] = StubIborCoupon::new(
          accrual.payment_date,
          accrual.nominal,
          accrual.accrual_start_date,
          accrual.accrual_end_date,
          floating.fixing_days,
          self.stub_index_selection,
          gearing=floating.gearing,
          spread=floating.spread,
          reference_period_start=accrual.reference_period_start,
          reference_period_end=accrual.reference_period_end,
          day_counter=floating.day_counter,
          is_in_arrears=floating.is_in_arrears,
          ex_coupon_date=accrual.cashflow.ex_coupon_date,
          fixing_convention=floating.fixing_convention,
        )
      }
    }
  }
  if self.caps.is_empty() && self.floors.is_empty() && !self.in_arrears {
    setCouponPricer(
      leg,
      BlackIborCouponPricer::new(use_indexed_coupon?=self.use_indexed_coupons),
    )
  }
  leg
}
