// Ported from QuantLib v1.44 ql/experimental/termstructures/overnightindexedfundingratehelper.hpp.
// Ported from QuantLib v1.44 ql/experimental/termstructures/overnightindexedfundingratehelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Rate helper for bootstrapping funding margins over compounded overnight rates.
pub struct OvernightIndexedFundingRateHelper {
  priv base_ : @bootstrap.BootstrapHelperBase
  priv relative_base_ : @bootstrap.RelativeDateBootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv discount_relinkable_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv swap_ : Ref[&@swapbase.Swap?]
}

///|
priv struct OvernightFundingHelperBaseView {
  state : @bootstrap.BootstrapHelperBase
}

///|
/// Constructs a helper whose start date follows the evaluation date.
pub fn OvernightIndexedFundingRateHelper::new(
  margin : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  overnight_index : @indexes.OvernightIndex,
  payment_tenor : @time.Period,
  payment_day_counter : @time.DayCounter,
  payment_lag~ : Int32 = 0,
  telescopic_value_dates~ : Bool = false,
  rule~ : @time.DateGeneration = @time.Backward,
  pillar~ : @bootstrap.Choice = @bootstrap.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> OvernightIndexedFundingRateHelper raise @base.QlError {
  OvernightIndexedFundingRateHelper::create(
    margin,
    tenor,
    settlement_days,
    @base.null(),
    @base.null(),
    calendar,
    convention,
    end_of_month,
    overnight_index,
    payment_tenor,
    payment_day_counter,
    payment_lag,
    telescopic_value_dates,
    rule,
    pillar,
    custom_pillar_date,
    true,
  )
}

///|
/// Constructs a helper with explicit start and end dates.
pub fn OvernightIndexedFundingRateHelper::with_dates(
  margin : @quotes.QuoteHandleInput,
  start_date : @time.Date,
  end_date : @time.Date,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  overnight_index : @indexes.OvernightIndex,
  payment_tenor : @time.Period,
  payment_day_counter : @time.DayCounter,
  payment_lag~ : Int32 = 0,
  telescopic_value_dates~ : Bool = false,
  rule~ : @time.DateGeneration = @time.Backward,
  pillar~ : @bootstrap.Choice = @bootstrap.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> OvernightIndexedFundingRateHelper raise @base.QlError {
  OvernightIndexedFundingRateHelper::create(
    margin,
    @time.Period::new(0, @time.Days),
    @base.null(),
    start_date,
    end_date,
    calendar,
    convention,
    end_of_month,
    overnight_index,
    payment_tenor,
    payment_day_counter,
    payment_lag,
    telescopic_value_dates,
    rule,
    pillar,
    custom_pillar_date,
    false,
  )
}

///|
fn OvernightIndexedFundingRateHelper::create(
  margin : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  start_date : @time.Date,
  end_date : @time.Date,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  overnight_index : @indexes.OvernightIndex,
  payment_tenor : @time.Period,
  payment_day_counter : @time.DayCounter,
  payment_lag : Int32,
  telescopic_value_dates : Bool,
  rule : @time.DateGeneration,
  pillar_choice : @bootstrap.Choice,
  custom_pillar_date : @time.Date,
  update_dates : Bool,
) -> OvernightIndexedFundingRateHelper raise @base.QlError {
  @base.ql_require(
    !overnight_index.as_ibor_index().forwarding_term_structure().empty(),
    "the overnight index must have a forwarding curve",
  )
  @base.ql_require(payment_tenor.length() > 0, "non-positive payment tenor")
  @base.ql_require(payment_lag >= 0, "negative payment lag")
  let base = @bootstrap.BootstrapHelperBase::new(margin)
  let term_structure_handle = new_yield_term_structure_handle()
  let discount_handle = new_yield_term_structure_handle()
  let swap = Ref(None)
  let relative_base = @bootstrap.RelativeDateBootstrapHelperBase::new(
    base,
    fn() raise @base.QlError {
      initialize_funding_helper_dates(
        base, discount_handle, tenor, settlement_days, start_date, end_date, calendar,
        convention, end_of_month, overnight_index, payment_tenor, payment_day_counter,
        payment_lag, telescopic_value_dates, rule, pillar_choice, custom_pillar_date,
        swap,
      )
    },
    update_dates~,
  )
  let helper : OvernightIndexedFundingRateHelper = {
    base_: base,
    relative_base_: relative_base,
    term_structure_handle_: term_structure_handle,
    discount_relinkable_handle_: discount_handle,
    swap_: swap,
  }
  base.node.register_with(@observe.Observable::node(overnight_index))
  initialize_funding_helper_dates(
    base, discount_handle, tenor, settlement_days, start_date, end_date, calendar,
    convention, end_of_month, overnight_index, payment_tenor, payment_day_counter,
    payment_lag, telescopic_value_dates, rule, pillar_choice, custom_pillar_date,
    swap,
  )
  helper
}

///|
fn initialize_funding_helper_dates(
  base : @bootstrap.BootstrapHelperBase,
  discount_handle : @observe.Handle[&@yield.YieldTermStructure],
  tenor : @time.Period,
  settlement_days : Int32,
  start_date : @time.Date,
  end_date : @time.Date,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  overnight_index : @indexes.OvernightIndex,
  payment_tenor : @time.Period,
  payment_day_counter : @time.DayCounter,
  payment_lag : Int32,
  telescopic_value_dates : Bool,
  rule : @time.DateGeneration,
  pillar_choice : @bootstrap.Choice,
  custom_pillar_date : @time.Date,
  swap : Ref[&@swapbase.Swap?],
) -> Unit raise @base.QlError {
  let effective_date = if @base.is_null(start_date) {
    calendar.advance(
      funding_helper_evaluation_date(),
      settlement_days,
      @time.Days,
      convention=@time.Following,
    )
  } else {
    start_date
  }
  let termination_date = if @base.is_null(end_date) {
    effective_date.add_period(tenor)
  } else {
    end_date
  }
  @base.ql_require(
    effective_date < termination_date,
    "start date must be before end date",
  )
  let schedule = @schedules.MakeSchedule::new()
    .from(effective_date)
    .to(termination_date)
    .with_tenor(payment_tenor)
    .with_calendar(calendar)
    .with_convention(convention)
    .with_termination_date_convention(convention)
    .end_of_month(flag=end_of_month)
    .with_rule(rule)
    .build()
  let overnight_leg = @coupons_swaps.OvernightLeg::new(
      schedule, overnight_index,
    )
    .withNotional(100.0)
    .withPaymentDayCounter(payment_day_counter)
    .withPaymentCalendar(calendar)
    .withPaymentAdjustment(@time.Following)
    .withPaymentLag(payment_lag)
    .withTelescopicValueDates(value=telescopic_value_dates)
    .withAveragingMethod(@core.Compound)
    .build()
  let initial_payment_date = calendar.advance(
    schedule.start_date(),
    payment_lag,
    @time.Days,
    convention=@time.Following,
  )
  let final_payment_date = @observe.Event::date(
    overnight_leg[overnight_leg.length() - 1],
  )
  let exchanges : Array[&@core.CashFlow] = [
    @core.SimpleCashFlow::new(100.0, initial_payment_date),
    @core.SimpleCashFlow::new(-100.0, final_payment_date),
  ]
  let last_coupon = match
    @coupons_swaps.as_overnight_indexed_coupon(
      overnight_leg[overnight_leg.length() - 1],
    ) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected an overnight indexed coupon")
  }
  let index = overnight_index.as_ibor_index()
  let fixing_end_date = index.maturity_date(
    index.value_date(@coupons_swaps.FloatingRateCoupon::fixingDate(last_coupon)),
  )
  let maturity_date = schedule.end_date()
  let latest_relevant_date = if final_payment_date > fixing_end_date {
    final_payment_date
  } else {
    fixing_end_date
  }
  let pillar_date = match pillar_choice {
    @bootstrap.MaturityDate => maturity_date
    @bootstrap.LastRelevantDate => latest_relevant_date
    @bootstrap.CustomDate => {
      @base.ql_require(
        custom_pillar_date >= schedule.start_date(),
        "pillar date must not be before the start date",
      )
      @base.ql_require(
        custom_pillar_date <= latest_relevant_date,
        "pillar date must not be after the latest relevant date",
      )
      custom_pillar_date
    }
  }
  base.set_earliest_date(schedule.start_date())
  base.set_maturity_date(maturity_date)
  base.set_latest_relevant_date(latest_relevant_date)
  base.set_pillar_date(pillar_date)
  base.set_latest_date(pillar_date)
  let swap_value = @swapbase.SwapBase::new(overnight_leg, exchanges)
  let engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=discount_handle,
    include_settlement_date_flows=true,
  )
  @swapbase.set_swap_pricing_engine(swap_value, engine)
  swap.val = Some(swap_value)
}

///|
fn funding_helper_evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
fn new_yield_term_structure_handle() -> @observe.Handle[
  &@yield.YieldTermStructure,
] {
  @observe.Handle::new(@observe.Observable::node)
}

///|
fn funding_helper_curve(
  handle : @observe.Handle[&@yield.YieldTermStructure],
) -> &@yield.YieldTermStructure raise @base.QlError {
  @base.ql_require(!handle.empty(), "term structure not set")
  handle.get()
}

///|
/// Returns the underlying swap.
pub fn OvernightIndexedFundingRateHelper::swap(
  self : OvernightIndexedFundingRateHelper,
) -> &@swapbase.Swap raise @base.QlError {
  let _ = @bootstrap.BootstrapHelper::earliest_date(self)
  match self.swap_.val {
    Some(swap) => swap
    None => @base.ql_fail("swap not initialized")
  }
}

///|
/// Calculates the funding margin implied by the attached discount curve.
pub fn OvernightIndexedFundingRateHelper::impliedQuote(
  self : OvernightIndexedFundingRateHelper,
) -> Double raise @base.QlError {
  let _ = funding_helper_curve(self.term_structure_handle_)
  let swap = self.swap()
  @swapbase.Swap::deep_update_swap(swap)
  let npv = @base.ql_wrap(() => {
    @swapbase.Swap::leg_npv(swap, 0) + @swapbase.Swap::leg_npv(swap, 1)
  })
  let bps = @base.ql_wrap(() => @swapbase.Swap::leg_bps(swap, 0))
  -(npv / bps) * 1.0e-4
}

///|
/// Relinks the discounting curve and records the bootstrap term structure.
pub fn OvernightIndexedFundingRateHelper::setTermStructure(
  self : OvernightIndexedFundingRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  @base.ql_require(term_structure is Some(_), "null term structure given")
  self.term_structure_handle_.link_to(
    term_structure,
    register_as_observer=false,
  )
  self.discount_relinkable_handle_.link_to(
    term_structure,
    register_as_observer=false,
  )
  match term_structure {
    Some(curve) => {
      let structure : &@curvebase.TermStructure? = Some(curve)
      @bootstrap.BootstrapHelper::set_term_structure(
        OvernightFundingHelperBaseView::{ state: self.base_, },
        structure,
      )
    }
    None => @base.ql_fail("null term structure given")
  }
}

///|
/// Visits this concrete helper.
pub fn OvernightIndexedFundingRateHelper::accept(
  self : OvernightIndexedFundingRateHelper,
  visitor : @observe.Visitor[OvernightIndexedFundingRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for OvernightIndexedFundingRateHelper with fn node(
  self,
) {
  self.base_.node
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIndexedFundingRateHelper with fn base(
  self,
) {
  self.base_
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIndexedFundingRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIndexedFundingRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = match term_structure {
    Some(structure) =>
      match @yield.as_yield_term_structure(structure) {
        Some(curve) => Some(curve)
        None => @base.ql_fail("term structure is not a yield term structure")
      }
    None => None
  }
  self.setTermStructure(curve)
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIndexedFundingRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for OvernightIndexedFundingRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
impl @observe.Observable for OvernightFundingHelperBaseView with fn node(self) {
  self.state.node
}

///|
impl @bootstrap.BootstrapHelper for OvernightFundingHelperBaseView with fn base(
  self,
) {
  self.state
}

///|
impl @bootstrap.BootstrapHelper for OvernightFundingHelperBaseView with fn implied_quote(
  _,
) raise {
  @base.ql_fail("bootstrap helper base view does not calculate quotes")
}
