// Ported from QuantLib v1.44 ql/cashflows/cashflows.hpp.
// Ported from QuantLib v1.44 ql/cashflows/cashflows.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2009 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// Namespace for cash-flow analysis functions.
pub struct CashFlows {}

///|
/// Position in the original leg and the direction of traversal from that position.
/// Keep the leg structurally unchanged while using a cursor.
pub struct CashFlowCursor {
  priv leg : Leg
  priv index_ : Int32
  priv reverse : Bool
}

///|
/// Zero-based position of the selected cash flow in the original leg.
pub fn CashFlowCursor::index(self : CashFlowCursor) -> Int32 {
  self.index_
}

///|
/// The selected cash flow.
pub fn CashFlowCursor::cashflow(self : CashFlowCursor) -> &CashFlow {
  self.leg[self.index_]
}

///|
/// Iterates from the selected cash flow to the corresponding end of the leg.
pub fn CashFlowCursor::iter(self : CashFlowCursor) -> Iter[&CashFlow] {
  let leg = self.leg
  let index = self.index_
  if self.reverse {
    leg[:index + 1].rev_iter()
  } else {
    leg[index:].iter()
  }
}

///|
fn cashflows_settlement_date(
  settlement_date : @time.Date,
) -> @time.Date raise @base.QlError {
  if @base.is_null(settlement_date) {
    match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
  } else {
    settlement_date
  }
}

///|
fn cashflows_valuation_dates(
  settlement_date : @time.Date,
  npv_date : @time.Date,
) -> (@time.Date, @time.Date) raise @base.QlError {
  let settlement = cashflows_settlement_date(settlement_date)
  (settlement, if @base.is_null(npv_date) { settlement } else { npv_date })
}

///|
fn cashflows_next_index(
  leg : Leg,
  settlement_date : @time.Date,
  include_settlement_date_flows : Bool?,
) -> Int32 raise @base.QlError {
  let mut i = 0
  while i < leg.length() {
    if !leg[i].has_occurred(
        ref_date=settlement_date,
        include_ref_date=include_settlement_date_flows,
      ) {
      return i
    }
    i += 1
  }
  leg.length()
}

///|
fn cashflows_previous_index(
  leg : Leg,
  settlement_date : @time.Date,
  include_settlement_date_flows : Bool?,
) -> Int32 raise @base.QlError {
  let mut i = leg.length() - 1
  while i >= 0 {
    if leg[i].has_occurred(
        ref_date=settlement_date,
        include_ref_date=include_settlement_date_flows,
      ) {
      return i
    }
    i -= 1
  }
  -1
}

///|
fn CashFlowCursor::same_date_flows(self : CashFlowCursor) -> Iter[&CashFlow] {
  let date = @observe.Event::date(self.cashflow())
  self.iter().take_while(flow => @observe.Event::date(flow) == date)
}

///|
/// Starts reverse traversal at the last cash flow that has occurred.
pub fn CashFlows::previousCashFlow(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> CashFlowCursor? raise @base.QlError {
  if leg.length() == 0 {
    return None
  }
  let settlement = cashflows_settlement_date(settlement_date)
  let index = cashflows_previous_index(
    leg, settlement, include_settlement_date_flows,
  )
  if index < 0 {
    None
  } else {
    Some({ leg, index_: index, reverse: true, })
  }
}

///|
/// Starts forward traversal at the first cash flow that has not occurred.
pub fn CashFlows::nextCashFlow(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> CashFlowCursor? raise @base.QlError {
  if leg.length() == 0 {
    return None
  }
  let settlement = cashflows_settlement_date(settlement_date)
  let index = cashflows_next_index(
    leg, settlement, include_settlement_date_flows,
  )
  if index >= leg.length() {
    None
  } else {
    Some({ leg, index_: index, reverse: false, })
  }
}

///|
/// Date of the last occurred cash flow, or the null date if none exists.
pub fn CashFlows::previousCashFlowDate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    CashFlows::previousCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    Some(cursor) => @observe.Event::date(cursor.cashflow())
    None => @base.null()
  }
}

///|
/// Date of the first not-yet-occurred cash flow, or the null date if none exists.
pub fn CashFlows::nextCashFlowDate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    CashFlows::nextCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    Some(cursor) => @observe.Event::date(cursor.cashflow())
    None => @base.null()
  }
}

///|
/// Sum of cash flows paid on the date of the last occurred cash flow.
pub fn CashFlows::previousCashFlowAmount(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    CashFlows::previousCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    None => 0.0
    Some(cursor) => cashflows_same_day_amount(cursor)
  }
}

///|
/// Sum of cash flows paid on the date of the first not-yet-occurred cash flow.
pub fn CashFlows::nextCashFlowAmount(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    CashFlows::nextCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    None => 0.0
    Some(cursor) => cashflows_same_day_amount(cursor)
  }
}

///|
fn cashflows_same_day_amount(
  cursor : CashFlowCursor,
) -> Double raise @base.QlError {
  let mut result = 0.0
  for cashflow in cursor.same_date_flows() {
    result += cashflow.amount()
  }
  result
}

///|
fn cashflows_inspector_coupon(
  leg : Leg,
  include_settlement_date_flows : Bool?,
  settlement_date : @time.Date,
) -> &Coupon? raise @base.QlError {
  if CashFlows::nextCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    )
    is Some(cursor) {
    for cashflow in cursor.same_date_flows() {
      if cashflow.as_coupon() is Some(coupon) {
        return Some(coupon)
      }
    }
  }
  None
}

///|
fn cashflows_same_day_coupon_rate(
  cursor : CashFlowCursor,
) -> Double raise @base.QlError {
  let payment_date = @observe.Event::date(cursor.cashflow())
  let mut coupon_terms : (Double, Double, @time.DayCounter)? = None
  let mut result = 0.0
  for cashflow in cursor.same_date_flows() {
    if cashflow.as_coupon() is Some(coupon) {
      match coupon_terms {
        None =>
          coupon_terms = Some(
            (coupon.nominal(), coupon.accrual_period(), coupon.day_counter()),
          )
        Some((nominal, accrual_period, day_counter)) =>
          @base.ql_require(
            nominal == coupon.nominal() &&
            accrual_period == coupon.accrual_period() &&
            day_counter.equal(coupon.day_counter()),
            "cannot aggregate two different coupons on \{payment_date}",
          )
      }
      result += coupon.rate()
    }
  }
  @base.ql_ensure(
    coupon_terms is Some(_),
    "no coupon paid at cashflow date \{payment_date}",
  )
  result
}

///|
/// Rate of the coupon paid on the previous cash-flow date.
pub fn CashFlows::previousCouponRate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    CashFlows::previousCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    Some(cursor) => cashflows_same_day_coupon_rate(cursor)
    None => 0.0
  }
}

///|
/// Rate of the coupon paid on the next cash-flow date.
pub fn CashFlows::nextCouponRate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    CashFlows::nextCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date~,
    ) {
    Some(cursor) => cashflows_same_day_coupon_rate(cursor)
    None => 0.0
  }
}

///|
/// Nominal of the first not-yet-occurred coupon.
pub fn CashFlows::nominal(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.nominal()
    None => 0.0
  }
}

///|
/// Accrual start date of the first not-yet-occurred coupon.
pub fn CashFlows::accrualStartDate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.accrual_start_date()
    None => @base.null()
  }
}

///|
/// Accrual end date of the first not-yet-occurred coupon.
pub fn CashFlows::accrualEndDate(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.accrual_end_date()
    None => @base.null()
  }
}

///|
/// Reference-period start date of the first not-yet-occurred coupon.
pub fn CashFlows::referencePeriodStart(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.reference_period_start()
    None => @base.null()
  }
}

///|
/// Reference-period end date of the first not-yet-occurred coupon.
pub fn CashFlows::referencePeriodEnd(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.reference_period_end()
    None => @base.null()
  }
}

///|
/// Accrual time of the first not-yet-occurred coupon.
pub fn CashFlows::accrualPeriod(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.accrual_period()
    None => 0.0
  }
}

///|
/// Accrual day count of the first not-yet-occurred coupon.
pub fn CashFlows::accrualDays(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Int32 raise @base.QlError {
  match
    cashflows_inspector_coupon(
      leg, include_settlement_date_flows, settlement_date,
    ) {
    Some(coupon) => coupon.accrual_days()
    None => 0
  }
}

///|
/// Accrued time of the first not-yet-occurred coupon.
pub fn CashFlows::accruedPeriod(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = cashflows_settlement_date(settlement_date)
  match
    cashflows_inspector_coupon(leg, include_settlement_date_flows, settlement) {
    Some(coupon) => coupon.accrued_period(settlement)
    None => 0.0
  }
}

///|
/// Accrued day count of the first not-yet-occurred coupon.
pub fn CashFlows::accruedDays(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Int32 raise @base.QlError {
  let settlement = cashflows_settlement_date(settlement_date)
  match
    cashflows_inspector_coupon(leg, include_settlement_date_flows, settlement) {
    Some(coupon) => coupon.accrued_days(settlement)
    None => 0
  }
}

///|
/// Total accrued amount of all coupons paid on the first upcoming cash-flow date.
pub fn CashFlows::accruedAmount(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = cashflows_settlement_date(settlement_date)
  let mut result = 0.0
  if CashFlows::nextCashFlow(
      leg,
      include_settlement_date_flows~,
      settlement_date=settlement,
    )
    is Some(cursor) {
    for cashflow in cursor.same_date_flows() {
      if cashflow.as_coupon() is Some(coupon) {
        result += coupon.accrued_amount(settlement)
      }
    }
  }
  result
}

///|
/// Earliest accrual start date, or payment date for a non-coupon cash flow.
pub fn CashFlows::startDate(leg : Leg) -> @time.Date raise @base.QlError {
  @base.ql_require(leg.length() > 0, "empty leg")
  let mut earliest = @time.Date::max_date()
  for cashflow in leg {
    let date = match cashflow.as_coupon() {
      Some(coupon) => coupon.accrual_start_date()
      None => @observe.Event::date(cashflow)
    }
    if date < earliest {
      earliest = date
    }
  }
  earliest
}

///|
/// Latest accrual end date, or payment date for a non-coupon cash flow.
pub fn CashFlows::maturityDate(leg : Leg) -> @time.Date raise @base.QlError {
  @base.ql_require(leg.length() > 0, "empty leg")
  let mut latest = @time.Date::min_date()
  for cashflow in leg {
    let date = match cashflow.as_coupon() {
      Some(coupon) => coupon.accrual_end_date()
      None => @observe.Event::date(cashflow)
    }
    if latest < date {
      latest = date
    }
  }
  latest
}

///|
/// Whether every cash flow has occurred at the settlement date.
pub fn CashFlows::isExpired(
  leg : Leg,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
) -> Bool raise @base.QlError {
  if leg.length() == 0 {
    return true
  }
  let settlement = cashflows_settlement_date(settlement_date)
  for cashflow in leg.rev_iter() {
    if !cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) {
      return false
    }
  }
  true
}

///|
/// NPV discounted by a yield term structure and expressed at `npv_date`.
pub fn CashFlows::npv(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let mut total = 0.0
  for cashflow in leg {
    if !cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) &&
      !cashflow.trading_ex_coupon(ref_date=settlement) {
      let payment_date = @observe.Event::date(cashflow)
      total += cashflow.amount() * discount_curve.discount(payment_date)
    }
  }
  total / discount_curve.discount(valuation_date)
}

///|
/// NPV and coupon BPS calculated in one pass through the leg.
pub fn CashFlows::npvbps(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> (Double, Double) raise @base.QlError {
  if leg.length() == 0 {
    return (0.0, 0.0)
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let mut total_npv = 0.0
  let mut total_bps = 0.0
  for cashflow in leg {
    if !cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) &&
      !cashflow.trading_ex_coupon(ref_date=settlement) {
      let coupon = cashflow.as_coupon()
      let discount = discount_curve.discount(@observe.Event::date(cashflow))
      total_npv += cashflow.amount() * discount
      match coupon {
        Some(coupon) =>
          total_bps += coupon.nominal() * coupon.accrual_period() * discount
        None => ()
      }
    }
  }
  let valuation_discount = discount_curve.discount(valuation_date)
  (total_npv / valuation_discount, 0.0001 * total_bps / valuation_discount)
}

///|
priv struct BPSCalculator {
  curve : &@yield.YieldTermStructure
  mut sensitivity : Double
  mut non_sensitive_npv : Double
}

///|
fn BPSCalculator::add(
  self : BPSCalculator,
  cashflow : &CashFlow,
) -> Unit raise @base.QlError {
  match cashflow.as_coupon() {
    Some(coupon) =>
      self.sensitivity += coupon.nominal() *
        coupon.accrual_period() *
        self.curve.discount(@observe.Event::date(cashflow))
    None =>
      self.non_sensitive_npv += cashflow.amount() *
        self.curve.discount(@observe.Event::date(cashflow))
  }
}

///|
/// Basis-point sensitivity of a leg discounted by a yield term structure.
pub fn CashFlows::bps(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let calc : BPSCalculator = {
    curve: discount_curve,
    sensitivity: 0.0,
    non_sensitive_npv: 0.0,
  }
  for cashflow in leg {
    if cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) ||
      cashflow.trading_ex_coupon(ref_date=settlement) {
      continue
    }
    calc.add(cashflow)
  }
  0.0001 * calc.sensitivity / discount_curve.discount(valuation_date)
}

///|
/// Par fixed rate for the floating-rate sensitivity of a cash-flow leg.
pub fn CashFlows::atmRate(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  target_npv~ : Double = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let mut total_npv = 0.0
  let calc : BPSCalculator = {
    curve: discount_curve,
    sensitivity: 0.0,
    non_sensitive_npv: 0.0,
  }
  for cashflow in leg {
    if !cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) &&
      !cashflow.trading_ex_coupon(ref_date=settlement) {
      total_npv += cashflow.amount() *
        discount_curve.discount(@observe.Event::date(cashflow))
      calc.add(cashflow)
    }
  }
  let target = if @base.is_null(target_npv) {
    total_npv - calc.non_sensitive_npv
  } else {
    target_npv * discount_curve.discount(valuation_date) -
    calc.non_sensitive_npv
  }
  if target == 0.0 {
    return 0.0
  }
  @base.ql_require(calc.sensitivity != 0.0, "null bps: impossible atm rate")
  target / calc.sensitivity
}

///|
priv struct CashFlowResults {
  mut npv : Double
  mut first_derivative : Double
  mut second_derivative : Double
  mut weighted_time : Double
}

///|
fn cashflows_stepwise_yield(
  yield : @curvebase.InterestRate,
) -> (@curvebase.InterestRate, @curvebase.InterestRate) raise @base.QlError {
  match yield.compounding() {
    SimpleThenCompounded | CompoundedThenSimple =>
      (
        @curvebase.InterestRate::from_rate(
          yield.rate(),
          yield.day_counter(),
          Compounded,
          yield.frequency(),
        ),
        @curvebase.InterestRate::from_rate(
          yield.rate(),
          yield.day_counter(),
          Simple,
          yield.frequency(),
        ),
      )
    _ => (yield, yield)
  }
}

///|
fn cashflows_discount_time(
  cashflow : &CashFlow,
  day_counter : @time.DayCounter,
  npv_date : @time.Date,
  last_date : @time.Date,
) -> Double raise @base.QlError {
  let payment_date = @observe.Event::date(cashflow)
  match cashflow.as_coupon() {
    Some(coupon) => {
      let reference_start = coupon.reference_period_start()
      let reference_end = coupon.reference_period_end()
      if last_date != coupon.accrual_start_date() {
        let coupon_time = day_counter.year_fraction(
          coupon.accrual_start_date(),
          payment_date,
          reference_period_start=reference_start,
          reference_period_end=reference_end,
        )
        let elapsed_time = day_counter.year_fraction(
          coupon.accrual_start_date(),
          last_date,
          reference_period_start=reference_start,
          reference_period_end=reference_end,
        )
        coupon_time - elapsed_time
      } else {
        day_counter.year_fraction(
          last_date,
          payment_date,
          reference_period_start=reference_start,
          reference_period_end=reference_end,
        )
      }
    }
    None => {
      let reference_start = if last_date == npv_date {
        payment_date.sub_period(@time.Period::new(1, @time.Years))
      } else {
        last_date
      }
      day_counter.year_fraction(
        last_date,
        payment_date,
        reference_period_start=reference_start,
        reference_period_end=payment_date,
      )
    }
  }
}

///|
fn cashflows_interest_rate_results(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows : Bool?,
  settlement_date : @time.Date,
  npv_date : @time.Date,
  first_derivative_requested : Bool,
  second_derivative_requested : Bool,
  weighted_time_requested : Bool,
) -> CashFlowResults raise @base.QlError {
  let result = {
    npv: 0.0,
    first_derivative: 0.0,
    second_derivative: 0.0,
    weighted_time: 0.0,
  }
  let (main_yield, exceptional_yield) = cashflows_stepwise_yield(yield)
  let mut discount = 1.0
  let mut derivative = 0.0
  let mut second_derivative = 0.0
  let mut elapsed = 0.0
  let mut last_date = npv_date
  let mut first_period = true
  for cashflow in leg {
    if cashflow.has_occurred(
        ref_date=settlement_date,
        include_ref_date=include_settlement_date_flows,
      ) {
      continue
    }
    let cashflow_amount = cashflow.amount()
    let amount = if cashflow.trading_ex_coupon(ref_date=settlement_date) {
      0.0
    } else {
      cashflow_amount
    }
    let payment_date = @observe.Event::date(cashflow)
    let dt = cashflows_discount_time(
      cashflow,
      yield.day_counter(),
      npv_date,
      last_date,
    )
    elapsed += dt
    let interval_yield = match yield.compounding() {
      SimpleThenCompounded if first_period => exceptional_yield
      CompoundedThenSimple if payment_date ==
        @observe.Event::date(leg[leg.length() - 1]) => exceptional_yield
      _ => main_yield
    }
    let previous_discount = discount
    let interval_discount = interval_yield.discount_factor(dt)
    discount = previous_discount * interval_discount
    if first_derivative_requested {
      let previous_derivative = derivative
      let interval_first_derivative = interval_yield.discount_factor_first_derivative(
        dt,
      )
      derivative = previous_derivative * interval_discount +
        previous_discount * interval_first_derivative
      result.first_derivative += amount * derivative
      if second_derivative_requested {
        let interval_second_derivative = interval_yield.discount_factor_second_derivative(
          dt,
        )
        second_derivative = second_derivative * interval_discount +
          2.0 * previous_derivative * interval_first_derivative +
          previous_discount * interval_second_derivative
        result.second_derivative += amount * second_derivative
      }
    }
    result.npv += amount * discount
    if weighted_time_requested {
      result.weighted_time += elapsed * amount * discount
    }
    last_date = payment_date
    first_period = false
  }
  result
}

///|
/// NPV under a constant interest rate using the given day counter and compounding.
pub fn CashFlows::npv_at_yield(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  cashflows_interest_rate_results(
    leg, yield, include_settlement_date_flows, settlement, valuation_date, false,
    false, false,
  ).npv
}

///|
/// Basis-point sensitivity under a constant interest rate.
pub fn CashFlows::bps_at_yield(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let (main_yield, exceptional_yield) = cashflows_stepwise_yield(yield)
  let mut discount = 1.0
  let mut result = 0.0
  let mut last_date = valuation_date
  let mut first_period = true
  for cashflow in leg {
    if cashflow.has_occurred(
        ref_date=settlement,
        include_ref_date=include_settlement_date_flows,
      ) {
      continue
    }
    let coupon = match cashflow.as_coupon() {
      Some(value) => value
      None => continue
    }
    let payment_date = @observe.Event::date(cashflow)
    let interval_yield = match yield.compounding() {
      SimpleThenCompounded if first_period => exceptional_yield
      CompoundedThenSimple if payment_date ==
        @observe.Event::date(leg[leg.length() - 1]) => exceptional_yield
      _ => main_yield
    }
    let dt = cashflows_discount_time(
      cashflow,
      yield.day_counter(),
      valuation_date,
      last_date,
    )
    discount *= interval_yield.discount_factor(dt)
    result += coupon.nominal() * coupon.accrual_period() * discount
    last_date = payment_date
    first_period = false
  }
  0.0001 * result
}

///|
/// Cash-flow duration using a constant interest rate.
pub fn CashFlows::duration(
  leg : Leg,
  yield : @curvebase.InterestRate,
  type_ : DurationType,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  match type_ {
    Simple => {
      let results = cashflows_interest_rate_results(
        leg, yield, include_settlement_date_flows, settlement, valuation_date, false,
        false, true,
      )
      if results.npv == 0.0 {
        0.0
      } else {
        results.weighted_time / results.npv
      }
    }
    Modified => {
      let results = cashflows_interest_rate_results(
        leg, yield, include_settlement_date_flows, settlement, valuation_date, true,
        false, false,
      )
      if results.npv == 0.0 {
        0.0
      } else {
        -results.first_derivative / results.npv
      }
    }
    Macaulay => {
      @base.ql_require(
        yield.compounding() == Compounded,
        "compounded rate required",
      )
      let modified = CashFlows::duration(
        leg,
        yield,
        Modified,
        include_settlement_date_flows~,
        settlement_date=settlement,
        npv_date=valuation_date,
      )
      (1.0 + yield.rate() / yield.frequency().to_int().to_double()) * modified
    }
  }
}

///|
/// Convexity of the cash flows under a constant interest rate.
pub fn CashFlows::convexity(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let results = cashflows_interest_rate_results(
    leg, yield, include_settlement_date_flows, settlement, valuation_date, true,
    true, false,
  )
  if results.npv == 0.0 {
    0.0
  } else {
    results.second_derivative / results.npv
  }
}

///|
/// Second-order Taylor approximation to NPV for a one-basis-point yield change.
pub fn CashFlows::basisPointValue(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement_date, npv_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let npv = CashFlows::npv_at_yield(
    leg,
    yield,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  let modified = CashFlows::duration(
    leg,
    yield,
    Modified,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  let convexity = CashFlows::convexity(
    leg,
    yield,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  let delta = -modified * npv
  let gamma = convexity * npv
  let shift = 0.0001
  delta * shift + 0.5 * (gamma * (shift * shift))
}

///|
/// Yield change corresponding to a one-cent price change per 100 nominal.
pub fn CashFlows::yieldValueBasisPoint(
  leg : Leg,
  yield : @curvebase.InterestRate,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement_date, npv_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let npv = CashFlows::npv_at_yield(
    leg,
    yield,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  let modified = CashFlows::duration(
    leg,
    yield,
    Modified,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  1.0 / (-npv * modified) * 0.01
}

///|
/// NPV under a scalar yield specification.
pub fn CashFlows::npv_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::npv_at_yield(
    leg,
    interest_rate,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
/// Basis-point sensitivity under a scalar yield specification.
pub fn CashFlows::bps_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::bps_at_yield(
    leg,
    interest_rate,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
/// Duration under a scalar yield specification.
pub fn CashFlows::duration_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  type_ : DurationType,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::duration(
    leg,
    interest_rate,
    type_,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
/// Convexity under a scalar yield specification.
pub fn CashFlows::convexity_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::convexity(
    leg,
    interest_rate,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
/// Basis-point value under a scalar yield specification.
pub fn CashFlows::basisPointValue_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::basisPointValue(
    leg,
    interest_rate,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
/// Yield value of a basis point under a scalar yield specification.
pub fn CashFlows::yieldValueBasisPoint_with_rate(
  leg : Leg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  CashFlows::yieldValueBasisPoint(
    leg,
    interest_rate,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
priv struct IrrFinder {
  leg : Leg
  target_npv : Double
  day_counter : @time.DayCounter
  compounding : @curvebase.Compounding
  frequency : @time.Frequency
  include_settlement_date_flows : Bool?
  settlement_date : @time.Date
  npv_date : @time.Date
}

///|
impl @solvers1d.SolverFunction for IrrFinder with fn value(self, rate) raise {
  @base.ql_wrap(fn() raise {
    let interest_rate = @curvebase.InterestRate::from_rate(
      rate,
      self.day_counter,
      self.compounding,
      self.frequency,
    )
    CashFlows::npv_at_yield(
      self.leg,
      interest_rate,
      include_settlement_date_flows=self.include_settlement_date_flows,
      settlement_date=self.settlement_date,
      npv_date=self.npv_date,
    ) -
    self.target_npv
  })
}

///|
impl @solvers1d.SolverFunction for IrrFinder with fn derivative(self, rate) raise {
  @base.ql_wrap(fn() raise {
    let interest_rate = @curvebase.InterestRate::from_rate(
      rate,
      self.day_counter,
      self.compounding,
      self.frequency,
    )
    let price = CashFlows::npv_at_yield(
      self.leg,
      interest_rate,
      include_settlement_date_flows=self.include_settlement_date_flows,
      settlement_date=self.settlement_date,
      npv_date=self.npv_date,
    )
    let duration = CashFlows::duration(
      self.leg,
      interest_rate,
      Modified,
      include_settlement_date_flows=self.include_settlement_date_flows,
      settlement_date=self.settlement_date,
      npv_date=self.npv_date,
    )
    Some(-duration * price)
  })
}

///|
/// Solver interface used by the generic CashFlows IRR overload.
/// Implement this trait to use a caller-defined root solver. The arguments
/// after the objective function are accuracy, initial guess, and bracket step.
pub(open) trait CashFlowYieldSolver {
  fn solve(Self, &@solvers1d.SolverFunction, Double, Double, Double) -> Double raise @base.QlError
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Bisection with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Bisection::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Brent with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Brent::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.FalsePosition with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.FalsePosition::solve_with_step(
      self, function, accuracy, guess, step,
    )
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.FiniteDifferenceNewtonSafe with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.FiniteDifferenceNewtonSafe::solve_with_step(
      self, function, accuracy, guess, step,
    )
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Newton with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Newton::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.NewtonSafe with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.NewtonSafe::solve_with_step(
      self, function, accuracy, guess, step,
    )
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Ridder with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Ridder::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Secant with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Secant::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
pub impl CashFlowYieldSolver for @solvers1d.Solver1D with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @solvers1d.Solver1D::solve_with_step(self, function, accuracy, guess, step)
  })
}

///|
fn cashflows_check_irr_sign(
  leg : Leg,
  target_npv : Double,
  settlement_date : @time.Date,
  include_settlement_date_flows : Bool?,
) -> Unit raise @base.QlError {
  let mut last_sign = if target_npv > 0.0 {
    -1
  } else if target_npv < 0.0 {
    1
  } else {
    0
  }
  let mut sign_changes = 0
  for cashflow in leg {
    if !cashflow.has_occurred(
        ref_date=settlement_date,
        include_ref_date=include_settlement_date_flows,
      ) &&
      !cashflow.trading_ex_coupon(ref_date=settlement_date) {
      let amount = cashflow.amount()
      let current_sign = if amount > 0.0 {
        1
      } else if amount < 0.0 {
        -1
      } else {
        0
      }
      if last_sign * current_sign < 0 {
        sign_changes += 1
      }
      if current_sign != 0 {
        last_sign = current_sign
      }
    }
  }
  @base.ql_require(
    sign_changes > 0,
    "the given cash flows cannot result in the given market price due to their sign",
  )
}

///|
/// Implied internal rate of return for a cash-flow leg.
pub fn CashFlows::yield_with_solver(
  solver : &CashFlowYieldSolver,
  leg : Leg,
  target_npv : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  guess~ : Double = 0.05,
) -> Double raise @base.QlError {
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  cashflows_check_irr_sign(
    leg, target_npv, settlement, include_settlement_date_flows,
  )
  let finder = IrrFinder::{
    leg,
    target_npv,
    day_counter,
    compounding,
    frequency,
    include_settlement_date_flows,
    settlement_date: settlement,
    npv_date: valuation_date,
  }
  solver.solve(finder, accuracy, guess, guess / 10.0)
}

///|
/// Implied internal rate of return using the default NewtonSafe solver.
#alias("yield")
pub fn CashFlows::yield_rate(
  leg : Leg,
  target_npv : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.05,
) -> Double raise @base.QlError {
  let solver = @solvers1d.NewtonSafe::new()
  solver.set_max_evaluations(max_iterations)
  CashFlows::yield_with_solver(
    solver,
    leg,
    target_npv,
    day_counter,
    compounding,
    frequency,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
    accuracy~,
    guess~,
  )
}

///|
priv struct ZSpreadFinder {
  leg : Leg
  curve : &@yield.YieldTermStructure
  spread_quote : @quotes.SimpleQuote
  target_npv : Double
  include_settlement_date_flows : Bool?
  settlement_date : @time.Date
  npv_date : @time.Date
}

///|
impl @solvers1d.SolverFunction for ZSpreadFinder with fn value(self, spread) raise {
  @base.ql_wrap(fn() raise {
    self.spread_quote.set_value(spread)
    self.target_npv -
    CashFlows::npv(
      self.leg,
      self.curve,
      include_settlement_date_flows=self.include_settlement_date_flows,
      settlement_date=self.settlement_date,
      npv_date=self.npv_date,
    )
  })
}

///|
impl @solvers1d.SolverFunction for ZSpreadFinder with fn derivative(_, _) {
  None
}

///|
/// NPV after applying a constant z-spread to a yield term structure.
pub fn CashFlows::npv_z_spread(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if leg.length() == 0 {
    return 0.0
  }
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let (spreaded_curve, _) = cashflows_spreaded_curve(
    discount_curve, z_spread, compounding, frequency,
  )
  CashFlows::npv(
    leg,
    spreaded_curve,
    include_settlement_date_flows~,
    settlement_date=settlement,
    npv_date=valuation_date,
  )
}

///|
/// Compatibility overload deprecated in QuantLib 1.42.
/// The spread uses the day counter of the discount curve.
#deprecated("Use CashFlows::npv_z_spread")
pub fn CashFlows::npv_z_spread_with_day_counter(
  leg : Leg,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  _day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  CashFlows::npv_z_spread(
    leg,
    discount_curve,
    z_spread,
    compounding,
    frequency,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
}

///|
fn cashflows_spreaded_curve(
  discount_curve : &@yield.YieldTermStructure,
  spread : Double,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
) -> (&@yield.YieldTermStructure, @quotes.SimpleQuote) raise @base.QlError {
  let base_curve = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  base_curve.link_to(Some(discount_curve))
  let spread_quote = @quotes.SimpleQuote::new(Some(spread))
  let curve : &@yield.YieldTermStructure = @yield.ZeroSpreadedTermStructure::new(
    base_curve,
    @quotes.quote_handle(spread_quote),
    compounding~,
    frequency~,
  )
  (curve, spread_quote)
}

///|
/// Implied z-spread for a cash-flow leg and a discount curve.
pub fn CashFlows::zSpread(
  leg : Leg,
  target_npv : Double,
  discount_curve : &@yield.YieldTermStructure,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.0,
) -> Double raise @base.QlError {
  let (settlement, valuation_date) = cashflows_valuation_dates(
    settlement_date, npv_date,
  )
  let (curve, spread_quote) = cashflows_spreaded_curve(
    discount_curve, guess, compounding, frequency,
  )
  let finder = ZSpreadFinder::{
    leg,
    curve,
    spread_quote,
    target_npv,
    include_settlement_date_flows,
    settlement_date: settlement,
    npv_date: valuation_date,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_iterations)
  @base.ql_wrap(fn() raise {
    solver.solve_with_step(finder, accuracy, guess, 0.01)
  })
}

///|
/// Compatibility overload deprecated in QuantLib 1.42.
/// The spread uses the day counter of the discount curve.
#deprecated("Use CashFlows::zSpread")
pub fn CashFlows::zSpread_with_day_counter(
  leg : Leg,
  target_npv : Double,
  discount_curve : &@yield.YieldTermStructure,
  _day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  include_settlement_date_flows~ : Bool? = None,
  settlement_date~ : @time.Date = @base.null(),
  npv_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.0,
) -> Double raise @base.QlError {
  CashFlows::zSpread(
    leg,
    target_npv,
    discount_curve,
    compounding,
    frequency,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
    accuracy~,
    max_iterations~,
    guess~,
  )
}
