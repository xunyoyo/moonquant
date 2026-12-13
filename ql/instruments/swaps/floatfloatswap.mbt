// Ported from QuantLib v1.44 ql/instruments/floatfloatswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/floatfloatswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
pub struct FloatFloatSwap {
  priv base : @swap.SwapBase
  priv swap_type : @swap.SwapType
  priv first : FloatFloatLeg
  priv second : FloatFloatLeg
  priv mut fair_spread1 : Double
  priv mut fair_spread2 : Double
}

///|
priv struct FloatFloatLeg {
  nominal : Array[Double]
  schedule : @schedules.Schedule
  index : &@indexes.InterestRateIndex
  day_count : @time.DayCounter
  payment_convention : @time.BusinessDayConvention
  gearing : Array[Double]
  spread : Array[Double]
  cap : Array[Double]
  floor : Array[Double]
}

///|
priv enum FloatFloatIndex {
  Ibor(@indexes.IborIndex)
  Cms(&@coupons_swaps.SwapIndex)
  CmsSpread(@coupons_swaps.SwapSpreadIndex)
}

///|
fn float_float_index(index : &@indexes.InterestRateIndex) -> FloatFloatIndex? {
  // The casts in floatfloatswap.cpp use the index trait (K0053) and
  // the downstream publication hooks (K0056).
  if @indexes.InterestRateIndex::as_ibor_index(index) is Some(ibor) {
    Some(Ibor(ibor))
  } else if @coupons_swaps.as_swap_index(index) is Some(cms) {
    Some(Cms(cms))
  } else if @coupons_swaps.as_swap_spread_index(index) is Some(spread) {
    Some(CmsSpread(spread))
  } else {
    None
  }
}

///|
fn float_float_default(
  values : Array[Double],
  size : Int32,
  value : Double,
) -> Array[Double] {
  if values.is_empty() {
    Array::make(size, value)
  } else {
    values.copy()
  }
}

///|
fn float_float_leg(
  nominal : Array[Double],
  schedule : @schedules.Schedule,
  index : &@indexes.InterestRateIndex,
  day_count : @time.DayCounter,
  payment_convention : @time.BusinessDayConvention?,
  gearing : Array[Double],
  spread : Array[Double],
  cap : Array[Double],
  floor : Array[Double],
) -> FloatFloatLeg {
  let size = nominal.length()
  {
    nominal: nominal.copy(),
    schedule,
    index,
    day_count,
    payment_convention: payment_convention.unwrap_or(
      schedule.business_day_convention(),
    ),
    gearing: float_float_default(gearing, size, 1.0),
    spread: float_float_default(spread, size, 0.0),
    cap: float_float_default(cap, size, @base.null()),
    floor: float_float_default(floor, size, @base.null()),
  }
}

///|
fn validate_float_float_size(
  nominal : Array[Double],
  values : Array[Double],
  leg : Int32,
  name : String,
) -> Unit raise @base.QlError {
  @base.ql_require(
    values.is_empty() || values.length() == nominal.length(),
    "nominal\{leg} size (\{nominal.length()}) does not match \{name}\{leg} size (\{values.length()})",
  )
}

///|
fn validate_float_float_strikes(
  values : Array[Double],
  name : String,
  non_null_name : String,
) -> Unit raise @base.QlError {
  if values is [first, ..] {
    if @base.is_null(first) {
      for i, value in values {
        @base.ql_require(
          @base.is_null(value),
          "\{name} must be null for all or none entry (\{i + 1}th is \{value})",
        )
      }
    } else {
      for value in values {
        @base.ql_require(
          !@base.is_null(value),
          "\{non_null_name} must be null for all or none entry (1st is \{first})",
        )
      }
    }
  }
}

///|
fn float_float_close_to_zero(value : Double) -> Bool {
  // QuantLib close(x, 0) uses the square of the default 42-epsilon tolerance.
  let tolerance = 42.0 * @base.QL_EPSILON
  value.abs() < tolerance * tolerance
}

///|
fn FloatFloatLeg::build(
  self : Self,
  index : FloatFloatIndex,
) -> @core.Leg raise @base.QlError {
  let caps = if self.cap is [first, ..] && !@base.is_null(first) {
    self.cap
  } else {
    []
  }
  let floors = if self.floor is [first, ..] && !@base.is_null(first) {
    self.floor
  } else {
    []
  }
  match index {
    Ibor(index) =>
      @coupons_swaps.IborLeg::new(self.schedule, index)
      .with_notionals(self.nominal)
      .with_payment_day_counter(self.day_count)
      .with_payment_adjustment(self.payment_convention)
      .with_spreads(self.spread)
      .with_gearings(self.gearing)
      .with_caps(caps)
      .with_floors(floors)
      .build()
    Cms(index) =>
      @coupons_swaps.CmsLeg::new(self.schedule, index)
      .with_notionals(self.nominal)
      .with_payment_day_counter(self.day_count)
      .with_payment_adjustment(self.payment_convention)
      .with_spreads(self.spread)
      .with_gearings(self.gearing)
      .with_caps(caps)
      .with_floors(floors)
      .build()
    CmsSpread(index) =>
      @coupons_swaps.CmsSpreadLeg::new(self.schedule, index)
      .with_notionals(self.nominal)
      .with_payment_day_counter(self.day_count)
      .with_payment_adjustment(self.payment_convention)
      .with_spreads(self.spread)
      .with_gearings(self.gearing)
      .with_caps(caps)
      .with_floors(floors)
      .build()
  }
}

///|
fn FloatFloatLeg::add_capital_exchanges(
  self : Self,
  leg : @core.Leg,
  intermediate : Bool,
  final_exchange : Bool,
) -> Unit raise @base.QlError {
  if intermediate {
    for i = 0; i + 1 < leg.length(); {
      let amount = self.nominal[i] - self.nominal[i + 1]
      if float_float_close_to_zero(amount) {
        continue i + 1
      }
      leg.insert(
        i + 1,
        @core.Redemption::new(amount, @observe.Event::date(leg[i])),
      )
      self.nominal.insert(i + 1, self.nominal[i])
      continue i + 2
    }
  }
  if final_exchange {
    let last = leg.length() - 1
    let nominal = self.nominal[last]
    leg.push(@core.Redemption::new(nominal, @observe.Event::date(leg[last])))
    self.nominal.push(nominal)
  }
}

///|
pub fn FloatFloatSwap::new(
  swap_type : @swap.SwapType,
  nominal1 : Double,
  nominal2 : Double,
  schedule1 : @schedules.Schedule,
  index1 : &@indexes.InterestRateIndex,
  day_count1 : @time.DayCounter,
  schedule2 : @schedules.Schedule,
  index2 : &@indexes.InterestRateIndex,
  day_count2 : @time.DayCounter,
  intermediate_capital_exchange~ : Bool = false,
  final_capital_exchange~ : Bool = false,
  gearing1~ : Double = 1.0,
  spread1~ : Double = 0.0,
  capped_rate1~ : Double = @base.null(),
  floored_rate1~ : Double = @base.null(),
  gearing2~ : Double = 1.0,
  spread2~ : Double = 0.0,
  capped_rate2~ : Double = @base.null(),
  floored_rate2~ : Double = @base.null(),
  payment_convention1? : @time.BusinessDayConvention,
  payment_convention2? : @time.BusinessDayConvention,
) -> Self raise @base.QlError {
  let size1 = schedule1.size() - 1
  let size2 = schedule2.size() - 1
  @base.ql_require(size1 > 0, "schedule1 must contain at least two dates")
  @base.ql_require(size2 > 0, "schedule2 must contain at least two dates")
  FloatFloatSwap::with_notionals(
    swap_type,
    Array::make(size1, nominal1),
    Array::make(size2, nominal2),
    schedule1,
    index1,
    day_count1,
    schedule2,
    index2,
    day_count2,
    intermediate_capital_exchange~,
    final_capital_exchange~,
    gearing1=Array::make(size1, gearing1),
    spread1=Array::make(size1, spread1),
    capped_rate1=Array::make(size1, capped_rate1),
    floored_rate1=Array::make(size1, floored_rate1),
    gearing2=Array::make(size2, gearing2),
    spread2=Array::make(size2, spread2),
    capped_rate2=Array::make(size2, capped_rate2),
    floored_rate2=Array::make(size2, floored_rate2),
    payment_convention1?,
    payment_convention2?,
  )
}

///|
pub fn FloatFloatSwap::with_notionals(
  swap_type : @swap.SwapType,
  nominal1 : Array[Double],
  nominal2 : Array[Double],
  schedule1 : @schedules.Schedule,
  index1 : &@indexes.InterestRateIndex,
  day_count1 : @time.DayCounter,
  schedule2 : @schedules.Schedule,
  index2 : &@indexes.InterestRateIndex,
  day_count2 : @time.DayCounter,
  intermediate_capital_exchange~ : Bool = false,
  final_capital_exchange~ : Bool = false,
  gearing1~ : Array[Double] = [],
  spread1~ : Array[Double] = [],
  capped_rate1~ : Array[Double] = [],
  floored_rate1~ : Array[Double] = [],
  gearing2~ : Array[Double] = [],
  spread2~ : Array[Double] = [],
  capped_rate2~ : Array[Double] = [],
  floored_rate2~ : Array[Double] = [],
  payment_convention1? : @time.BusinessDayConvention,
  payment_convention2? : @time.BusinessDayConvention,
) -> Self raise @base.QlError {
  @base.ql_require(
    nominal1.length() == schedule1.size() - 1,
    "nominal1 size (\{nominal1.length()}) does not match schedule1 size (\{schedule1.size()})",
  )
  @base.ql_require(
    nominal2.length() == schedule2.size() - 1,
    "nominal2 size (\{nominal2.length()}) does not match schedule2 size (\{nominal2.length()})",
  )
  validate_float_float_size(nominal1, gearing1, 1, "gearing")
  validate_float_float_size(nominal2, gearing2, 2, "gearing")
  validate_float_float_size(nominal1, capped_rate1, 1, "cappedRate")
  validate_float_float_size(nominal2, capped_rate2, 2, "cappedRate")
  validate_float_float_size(nominal1, floored_rate1, 1, "flooredRate")
  validate_float_float_size(nominal2, floored_rate2, 2, "flooredRate")
  @base.ql_require(
    !nominal1.is_empty(),
    "schedule1 must contain at least two dates",
  )
  @base.ql_require(
    !nominal2.is_empty(),
    "schedule2 must contain at least two dates",
  )
  let first = float_float_leg(
    nominal1, schedule1, index1, day_count1, payment_convention1, gearing1, spread1,
    capped_rate1, floored_rate1,
  )
  let second = float_float_leg(
    nominal2, schedule2, index2, day_count2, payment_convention2, gearing2, spread2,
    capped_rate2, floored_rate2,
  )
  validate_float_float_strikes(first.cap, "cappedRate1", "cappedRate 1")
  validate_float_float_strikes(second.cap, "cappedRate2", "cappedRate2")
  validate_float_float_strikes(first.floor, "flooredRate1", "flooredRate 1")
  validate_float_float_strikes(second.floor, "flooredRate2", "flooredRate2")
  // The leg builders otherwise turn zero-gearing coupons into fixed coupons.
  for leg in [first, second] {
    for i, gearing in leg.gearing {
      if float_float_close_to_zero(gearing) {
        leg.gearing[i] = @base.QL_EPSILON
      }
    }
  }
  let first_index = match float_float_index(index1) {
    Some(index) => index
    None => @base.ql_fail("index1 must be ibor or cms or cms spread")
  }
  let second_index = match float_float_index(index2) {
    Some(index) => index
    None => @base.ql_fail("index2 must be ibor or cms")
  }
  let leg1 = first.build(first_index)
  let leg2 = second.build(second_index)
  first.add_capital_exchanges(leg1, intermediate_capital_exchange, false)
  second.add_capital_exchanges(leg2, intermediate_capital_exchange, false)
  first.add_capital_exchanges(leg1, false, final_capital_exchange)
  second.add_capital_exchanges(leg2, false, final_capital_exchange)
  let pays_first = swap_type == @swap.Payer
  {
    base: @swap.SwapBase::with_legs([leg1, leg2], [pays_first, !pays_first]),
    swap_type,
    first,
    second,
    fair_spread1: @base.null(),
    fair_spread2: @base.null(),
  }
}

///|
pub fn FloatFloatSwap::type_(self : Self) -> @swap.SwapType {
  self.swap_type
}

///|
pub fn FloatFloatSwap::nominal1(self : Self) -> Array[Double] {
  self.first.nominal.copy()
}

///|
pub fn FloatFloatSwap::nominal2(self : Self) -> Array[Double] {
  self.second.nominal.copy()
}

///|
pub fn FloatFloatSwap::schedule1(self : Self) -> @schedules.Schedule {
  self.first.schedule
}

///|
pub fn FloatFloatSwap::schedule2(self : Self) -> @schedules.Schedule {
  self.second.schedule
}

///|
pub fn FloatFloatSwap::index1(self : Self) -> &@indexes.InterestRateIndex {
  self.first.index
}

///|
pub fn FloatFloatSwap::index2(self : Self) -> &@indexes.InterestRateIndex {
  self.second.index
}

///|
pub fn FloatFloatSwap::dayCount1(self : Self) -> @time.DayCounter {
  self.first.day_count
}

///|
pub fn FloatFloatSwap::dayCount2(self : Self) -> @time.DayCounter {
  self.second.day_count
}

///|
pub fn FloatFloatSwap::paymentConvention1(
  self : Self,
) -> @time.BusinessDayConvention {
  self.first.payment_convention
}

///|
pub fn FloatFloatSwap::paymentConvention2(
  self : Self,
) -> @time.BusinessDayConvention {
  self.second.payment_convention
}

///|
pub fn FloatFloatSwap::spread1(self : Self) -> Array[Double] {
  self.first.spread.copy()
}

///|
pub fn FloatFloatSwap::spread2(self : Self) -> Array[Double] {
  self.second.spread.copy()
}

///|
pub fn FloatFloatSwap::gearing1(self : Self) -> Array[Double] {
  self.first.gearing.copy()
}

///|
pub fn FloatFloatSwap::gearing2(self : Self) -> Array[Double] {
  self.second.gearing.copy()
}

///|
pub fn FloatFloatSwap::cappedRate1(self : Self) -> Array[Double] {
  self.first.cap.copy()
}

///|
pub fn FloatFloatSwap::cappedRate2(self : Self) -> Array[Double] {
  self.second.cap.copy()
}

///|
pub fn FloatFloatSwap::flooredRate1(self : Self) -> Array[Double] {
  self.first.floor.copy()
}

///|
pub fn FloatFloatSwap::flooredRate2(self : Self) -> Array[Double] {
  self.second.floor.copy()
}

///|
pub fn FloatFloatSwap::leg1(self : Self) -> @core.Leg {
  self.base.legs[0].copy()
}

///|
pub fn FloatFloatSwap::fairSpread1(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(
    !@base.is_null(self.fair_spread1),
    "fair spread 1 not available",
  )
  self.fair_spread1
}

///|
pub fn FloatFloatSwap::leg2(self : Self) -> @core.Leg {
  self.base.legs[1].copy()
}

///|
pub fn FloatFloatSwap::fairSpread2(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(
    !@base.is_null(self.fair_spread2),
    "fair spread 2 not available",
  )
  self.fair_spread2
}

///|
pub impl @observe.Observable for FloatFloatSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for FloatFloatSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for FloatFloatSwap with fn is_expired(self) {
  @swap.Swap::swap_is_expired(self)
}

///|
pub impl @valuation.Instrument for FloatFloatSwap with fn setup_expired(self) {
  @swap.Swap::setup_swap_expired(self)
}

///|
pub impl @valuation.Instrument for FloatFloatSwap with fn deep_update(self) {
  @swap.Swap::deep_update_swap(self)
}

///|
pub impl @swap.Swap for FloatFloatSwap with fn swap_base(self) {
  self.base
}

///|
pub impl @swap.Swap for FloatFloatSwap with fn setup_swap_expired(self) {
  self.base.setup_expired()
  self.fair_spread1 = @base.null()
  self.fair_spread2 = @base.null()
}

///|
pub(all) struct FloatFloatSwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut type_ : @swap.SwapType
  mut nominal1 : Array[Double]
  mut index1 : &@indexes.InterestRateIndex?
  mut leg1_reset_dates : Array[@time.Date]
  mut leg1_fixing_dates : Array[@time.Date]
  mut leg1_pay_dates : Array[@time.Date]
  mut leg1_spreads : Array[Double]
  mut leg1_gearings : Array[Double]
  mut leg1_capped_rates : Array[Double]
  mut leg1_floored_rates : Array[Double]
  mut leg1_coupons : Array[Double]
  mut leg1_accrual_times : Array[Double]
  mut leg1_is_redemption_flow : Array[Bool]
  mut nominal2 : Array[Double]
  mut index2 : &@indexes.InterestRateIndex?
  mut leg2_reset_dates : Array[@time.Date]
  mut leg2_fixing_dates : Array[@time.Date]
  mut leg2_pay_dates : Array[@time.Date]
  mut leg2_spreads : Array[Double]
  mut leg2_gearings : Array[Double]
  mut leg2_capped_rates : Array[Double]
  mut leg2_floored_rates : Array[Double]
  mut leg2_coupons : Array[Double]
  mut leg2_accrual_times : Array[Double]
  mut leg2_is_redemption_flow : Array[Bool]
}

///|
pub fn FloatFloatSwapArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    type_: @swap.Receiver,
    nominal1: [],
    index1: None,
    leg1_reset_dates: [],
    leg1_fixing_dates: [],
    leg1_pay_dates: [],
    leg1_spreads: [],
    leg1_gearings: [],
    leg1_capped_rates: [],
    leg1_floored_rates: [],
    leg1_coupons: [],
    leg1_accrual_times: [],
    leg1_is_redemption_flow: [],
    nominal2: [],
    index2: None,
    leg2_reset_dates: [],
    leg2_fixing_dates: [],
    leg2_pay_dates: [],
    leg2_spreads: [],
    leg2_gearings: [],
    leg2_capped_rates: [],
    leg2_floored_rates: [],
    leg2_coupons: [],
    leg2_accrual_times: [],
    leg2_is_redemption_flow: [],
  }
}

///|
pub fn FloatFloatSwapArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
  for
    field in [
      (self.leg1_reset_dates.length(), "resetDates1"),
      (self.leg1_fixing_dates.length(), "fixingDates1"),
      (self.leg1_pay_dates.length(), "payDates1"),
      (self.leg1_spreads.length(), "spreads1"),
      (self.leg1_gearings.length(), "gearings1"),
      (self.leg1_capped_rates.length(), "cappedRates1"),
      (self.leg1_floored_rates.length(), "flooredRates1"),
      (self.leg1_coupons.length(), "coupons1"),
      (self.leg1_accrual_times.length(), "accrualTimes1"),
      (self.leg1_is_redemption_flow.length(), "redemption1"),
    ] {
    let (size, name) = field
    @base.ql_require(
      self.nominal1.length() == size,
      "nominal1 size is different from \{name} size",
    )
  }
  for
    field in [
      (self.leg2_reset_dates.length(), "resetDates2"),
      (self.leg2_fixing_dates.length(), "fixingDates2"),
      (self.leg2_pay_dates.length(), "payDates2"),
      (self.leg2_spreads.length(), "spreads2"),
      (self.leg2_gearings.length(), "gearings2"),
      (self.leg2_capped_rates.length(), "cappedRates2"),
      (self.leg2_floored_rates.length(), "flooredRates2"),
      (self.leg2_coupons.length(), "coupons2"),
      (self.leg2_accrual_times.length(), "accrualTimes2"),
      (self.leg2_is_redemption_flow.length(), "redemption2"),
    ] {
    let (size, name) = field
    @base.ql_require(
      self.nominal2.length() == size,
      "nominal2 size is different from \{name} size",
    )
  }
  @base.ql_require(self.index1 is Some(_), "index1 is null")
  @base.ql_require(self.index2 is Some(_), "index2 is null")
}

///|
pub impl @valuation.PricingEngineArguments for FloatFloatSwapArguments with fn validate(
  self,
) {
  self.validate()
}

///|
priv struct FloatFloatLegArguments {
  reset_dates : Array[@time.Date]
  fixing_dates : Array[@time.Date]
  pay_dates : Array[@time.Date]
  spreads : Array[Double]
  gearings : Array[Double]
  capped_rates : Array[Double]
  floored_rates : Array[Double]
  coupons : Array[Double]
  accrual_times : Array[Double]
  is_redemption_flow : Array[Bool]
}

///|
fn float_float_leg_arguments(
  leg : @core.Leg,
) -> FloatFloatLegArguments raise @base.QlError {
  let size = leg.length()
  let args : FloatFloatLegArguments = {
    reset_dates: Array::make(size, @base.null()),
    fixing_dates: Array::make(size, @base.null()),
    pay_dates: Array::make(size, @base.null()),
    spreads: Array::make(size, 0.0),
    gearings: Array::make(size, 0.0),
    capped_rates: Array::make(size, @base.null()),
    floored_rates: Array::make(size, @base.null()),
    coupons: Array::make(size, @base.null()),
    accrual_times: Array::make(size, 0.0),
    is_redemption_flow: Array::make(size, false),
  }
  for i, cashflow in leg {
    let pay_date = @observe.Event::date(cashflow)
    if @coupons_swaps.as_floating_rate_coupon(cashflow) is Some(coupon) {
      args.accrual_times[i] = @core.Coupon::accrual_period(coupon)
      args.pay_dates[i] = pay_date
      args.reset_dates[i] = @core.Coupon::accrual_start_date(coupon)
      args.fixing_dates[i] = @coupons_swaps.FloatingRateCoupon::fixingDate(
        coupon,
      )
      args.spreads[i] = @coupons_swaps.FloatingRateCoupon::spread(coupon)
      args.gearings[i] = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
      args.coupons[i] = @core.CashFlow::amount(coupon) catch {
        _ => @base.null()
      }
      if @coupons_swaps.as_capped_floored_coupon(cashflow) is Some(capped) {
        args.capped_rates[i] = @coupons_swaps.CappedFlooredCoupon::cap(capped)
        args.floored_rates[i] = @coupons_swaps.CappedFlooredCoupon::floor(
          capped,
        )
      }
    } else {
      let mut coupon_index = -1
      for j, date in args.pay_dates {
        if date == pay_date {
          coupon_index = j
          break
        }
      }
      @base.ql_require(
        coupon_index >= 0,
        "nominal redemption on \{pay_date}has no corresponding coupon",
      )
      args.is_redemption_flow[i] = true
      args.coupons[i] = @core.CashFlow::amount(cashflow)
      args.reset_dates[i] = args.reset_dates[coupon_index]
      args.fixing_dates[i] = args.fixing_dates[coupon_index]
      args.gearings[i] = 1.0
      args.pay_dates[i] = pay_date
    }
  }
  args
}

///|
pub fn FloatFloatSwap::setup_arguments(
  self : Self,
  args : FloatFloatSwapArguments,
) -> Unit raise {
  let swap_args = @swap.SwapArguments::new()
  @swap.Swap::setup_arguments(self, swap_args)
  args.legs = swap_args.legs
  args.payer = swap_args.payer
  args.type_ = self.swap_type
  args.nominal1 = self.nominal1()
  args.nominal2 = self.nominal2()
  args.index1 = Some(self.index1())
  args.index2 = Some(self.index2())
  let leg1 = float_float_leg_arguments(swap_args.legs[0])
  args.leg1_reset_dates = leg1.reset_dates
  args.leg1_fixing_dates = leg1.fixing_dates
  args.leg1_pay_dates = leg1.pay_dates
  args.leg1_spreads = leg1.spreads
  args.leg1_gearings = leg1.gearings
  args.leg1_capped_rates = leg1.capped_rates
  args.leg1_floored_rates = leg1.floored_rates
  args.leg1_coupons = leg1.coupons
  args.leg1_accrual_times = leg1.accrual_times
  args.leg1_is_redemption_flow = leg1.is_redemption_flow
  let leg2 = float_float_leg_arguments(swap_args.legs[1])
  args.leg2_reset_dates = leg2.reset_dates
  args.leg2_fixing_dates = leg2.fixing_dates
  args.leg2_pay_dates = leg2.pay_dates
  args.leg2_spreads = leg2.spreads
  args.leg2_gearings = leg2.gearings
  args.leg2_capped_rates = leg2.capped_rates
  args.leg2_floored_rates = leg2.floored_rates
  args.leg2_coupons = leg2.coupons
  args.leg2_accrual_times = leg2.accrual_times
  args.leg2_is_redemption_flow = leg2.is_redemption_flow
}

///|
pub(all) struct FloatFloatSwapResults {
  mut swap_results : @swap.SwapResults
  mut fair_spread1 : Double
  mut fair_spread2 : Double
}

///|
pub fn FloatFloatSwapResults::new() -> Self {
  {
    swap_results: @swap.SwapResults::new(),
    fair_spread1: @base.null(),
    fair_spread2: @base.null(),
  }
}

///|
pub fn FloatFloatSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_spread1 = @base.null()
  self.fair_spread2 = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for FloatFloatSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for FloatFloatSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
fn float_float_fair_spread(
  fair_spread : Double,
  spread : Array[Double],
  npv : Double?,
  bps : Double?,
) -> Double {
  if @base.is_null(fair_spread) &&
    bps is Some(sensitivity) &&
    !@base.is_null(sensitivity) &&
    sensitivity != 0.0 {
    let current_spread = if spread is [first, ..] { first } else { 0.0 }
    current_spread - npv.unwrap_or(@base.null()) / (sensitivity / 1.0e-4)
  } else {
    fair_spread
  }
}

///|
fn FloatFloatSwap::apply_results(
  self : Self,
  results : @swap.SwapResults,
  fair_spread1 : Double,
  fair_spread2 : Double,
) -> Unit raise {
  self.base.fetch_base_results(results)
  self.fair_spread1 = float_float_fair_spread(
    fair_spread1,
    self.first.spread,
    results.instrument_results.value,
    self.base.leg_bps[0],
  )
  self.fair_spread2 = float_float_fair_spread(
    fair_spread2,
    self.second.spread,
    results.instrument_results.value,
    self.base.leg_bps[1],
  )
}

///|
pub fn FloatFloatSwap::fetch_results(
  self : Self,
  results : FloatFloatSwapResults,
) -> Unit raise {
  self.apply_results(
    results.swap_results,
    results.fair_spread1,
    results.fair_spread2,
  )
}

///|
pub impl @swap.Swap for FloatFloatSwap with fn fetch_results(self, results) {
  self.apply_results(results, @base.null(), @base.null())
}

///|
pub(open) trait FloatFloatSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    FloatFloatSwapArguments,
    FloatFloatSwapResults,
  ]
}

///|
/// Binds the typed argument and result family at compile time (K0035).
/// Engines using the base swap arguments use `set_swap_pricing_engine`.
pub fn set_float_float_swap_pricing_engine(
  swap : FloatFloatSwap,
  engine : &FloatFloatSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    FloatFloatSwapEngine::core(engine),
    args => swap.setup_arguments(args),
    results => swap.fetch_results(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
