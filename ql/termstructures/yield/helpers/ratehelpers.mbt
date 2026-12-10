// Ported from QuantLib v1.44 ql/termstructures/yield/ratehelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/ratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2007, 2008, 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2007, 2009 Roland Lichters
// Copyright (C) 2015 Maddalena Zanzi
// Copyright (C) 2015 Paolo Mazzocchi
// Copyright (C) 2018 Matthias Lungwitz

///|
/// Returns the current evaluation date, matching QuantLib's default Settings.
fn rate_helper_evaluation_date() -> @time.Date raise @base.QlError {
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
fn yield_term_structure_from(
  term_structure : &@curvebase.TermStructure?,
) -> &@yield.YieldTermStructure raise @base.QlError {
  match term_structure {
    Some(term_structure) =>
      match @yield.as_yield_term_structure(term_structure) {
        Some(curve) => curve
        None => @base.ql_fail("term structure is not a yield term structure")
      }
    None => @base.ql_fail("null term structure given")
  }
}

///|
fn parent_term_structure(
  term_structure : &@yield.YieldTermStructure?,
) -> &@curvebase.TermStructure? {
  match term_structure {
    Some(curve) => Some(curve)
    None => None
  }
}

///|
fn validate_custom_pillar_date(
  custom_date : @time.Date,
  earliest_date : @time.Date,
  latest_relevant_date : @time.Date,
) -> Unit raise @base.QlError {
  @base.ql_require(
    custom_date >= earliest_date,
    "pillar date must be later than or equal to the instrument's earliest date",
  )
  @base.ql_require(
    custom_date <= latest_relevant_date,
    "pillar date must be before or equal to the instrument's latest relevant date",
  )
}

///|
fn pillar_date(
  choice : @termstructures.Choice,
  custom_date : @time.Date,
  maturity_date : @time.Date,
  latest_relevant_date : @time.Date,
  earliest_date : @time.Date,
) -> @time.Date raise @base.QlError {
  match choice {
    @termstructures.MaturityDate => maturity_date
    @termstructures.LastRelevantDate => latest_relevant_date
    @termstructures.CustomDate => {
      validate_custom_pillar_date(
        custom_date, earliest_date, latest_relevant_date,
      )
      custom_date
    }
  }
}

///|
priv struct BootstrapHelperState {
  state : @termstructures.BootstrapHelperBase
}

///|
impl @observe.Observable for BootstrapHelperState with fn node(self) {
  self.state.node
}

///|
impl @termstructures.BootstrapHelper for BootstrapHelperState with fn base(self) {
  self.state
}

///|
impl @termstructures.BootstrapHelper for BootstrapHelperState with fn implied_quote(
  _,
) raise {
  @base.ql_fail("shared bootstrap helper state does not calculate quotes")
}

///|
fn link_rate_helper_curve(
  base : @termstructures.BootstrapHelperBase,
  handle : @observe.Handle[&@yield.YieldTermStructure],
  curve : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  @base.ql_require(curve is Some(_), "null term structure given")
  handle.link_to(curve, register_as_observer=false)
  @termstructures.BootstrapHelper::set_term_structure(
    BootstrapHelperState::{ state: base, },
    parent_term_structure(curve),
  )
}

///|
fn rate_helper_curve(
  handle : @observe.Handle[&@yield.YieldTermStructure],
) -> &@yield.YieldTermStructure raise @base.QlError {
  @base.ql_require(!handle.empty(), "term structure not set")
  handle.get()
}

///|
pub type RateHelper = &@termstructures.BootstrapHelper

///|
pub type RelativeDateRateHelper = &@termstructures.RelativeDateBootstrapHelper

///|
/// Futures helper for an Ibor futures price.
pub struct FuturesRateHelper {
  priv base_ : @termstructures.BootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv convexity_adjustment_ : @observe.Handle[&@quotes.Quote]
  priv year_fraction_ : Double
}

///|
/// Builds a futures helper from a start date and a month length.
pub fn FuturesRateHelper::new(
  price : @quotes.QuoteHandleInput,
  ibor_start_date : @time.Date,
  length_in_months : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  convexity_adjustment~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  futures_type~ : @instruments.Futures = @instruments.IMM,
) -> FuturesRateHelper raise @base.QlError {
  check_futures_date(ibor_start_date, futures_type)
  let maturity_date = calendar.advance_period(
    ibor_start_date,
    @time.Period::new(length_in_months, @time.Months),
    convention~,
    end_of_month~,
  )
  FuturesRateHelper::build(
    price, ibor_start_date, maturity_date, day_counter, convexity_adjustment,
  )
}

///|
/// Builds a futures helper from explicit start and end dates.
pub fn FuturesRateHelper::with_dates(
  price : @quotes.QuoteHandleInput,
  ibor_start_date : @time.Date,
  ibor_end_date : @time.Date,
  day_counter : @time.DayCounter,
  convexity_adjustment~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  futures_type~ : @instruments.Futures = @instruments.IMM,
) -> FuturesRateHelper raise @base.QlError {
  check_futures_date(ibor_start_date, futures_type)
  let maturity_date = if futures_type == @instruments.Custom {
    ibor_end_date
  } else if @base.is_null(ibor_end_date) {
    match futures_type {
      @instruments.IMM =>
        next_futures_date(ibor_start_date, @instruments.IMM, 3)
      @instruments.ASX =>
        next_futures_date(ibor_start_date, @instruments.ASX, 3)
      @instruments.Custom => ibor_end_date
    }
  } else {
    @base.ql_require(
      ibor_end_date > ibor_start_date,
      "end date must be greater than start date",
    )
    ibor_end_date
  }
  FuturesRateHelper::build(
    price, ibor_start_date, maturity_date, day_counter, convexity_adjustment,
  )
}

///|
/// Builds a futures helper using an Ibor index's conventions.
pub fn FuturesRateHelper::with_index(
  price : @quotes.QuoteHandleInput,
  ibor_start_date : @time.Date,
  index : @indexes.IborIndex,
  convexity_adjustment~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  futures_type~ : @instruments.Futures = @instruments.IMM,
) -> FuturesRateHelper raise @base.QlError {
  check_futures_date(ibor_start_date, futures_type)
  let maturity_date = @indexes.InterestRateIndex::fixing_calendar(index).advance_period(
    ibor_start_date,
    @indexes.InterestRateIndex::tenor(index),
    convention=index.business_day_convention(),
  )
  FuturesRateHelper::build(
    price,
    ibor_start_date,
    maturity_date,
    @indexes.InterestRateIndex::day_counter(index),
    convexity_adjustment,
  )
}

///|
fn FuturesRateHelper::build(
  price : @quotes.QuoteHandleInput,
  earliest_date : @time.Date,
  maturity_date : @time.Date,
  day_counter : @time.DayCounter,
  convexity_input : @quotes.QuoteHandleInput,
) -> FuturesRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(price)
  let convexity_adjustment = @quotes.handle_from_variant(convexity_input)
  base.set_earliest_date(earliest_date)
  base.set_maturity_date(maturity_date)
  base.set_latest_date(maturity_date)
  base.set_latest_relevant_date(maturity_date)
  base.set_pillar_date(maturity_date)
  base.node.register_with(@observe.Observable::node(convexity_adjustment))
  {
    base_: base,
    term_structure_handle_: new_yield_term_structure_handle(),
    convexity_adjustment_: convexity_adjustment,
    year_fraction_: day_counter.year_fraction(
      earliest_date,
      maturity_date,
      reference_period_start=earliest_date,
      reference_period_end=maturity_date,
    ),
  }
}

///|
fn check_futures_date(
  date : @time.Date,
  futures_type : @instruments.Futures,
) -> Unit raise @base.QlError {
  match futures_type {
    @instruments.IMM =>
      @base.ql_require(
        @futures_codes.IMM::is_imm_date(date, main_cycle=false),
        "date is not a valid IMM date",
      )
    @instruments.ASX =>
      @base.ql_require(
        @futures_codes.ASX::is_asx_date(date, main_cycle=false),
        "date is not a valid ASX date",
      )
    @instruments.Custom => ()
  }
}

///|
fn next_futures_date(
  date : @time.Date,
  futures_type : @instruments.Futures,
  count : Int32,
) -> @time.Date raise @base.QlError {
  let mut maturity = date
  for _ in 0..<count {
    maturity = match futures_type {
      @instruments.IMM =>
        @futures_codes.IMM::next_date(date=maturity, main_cycle=false)
      @instruments.ASX =>
        @futures_codes.ASX::next_date(date=maturity, main_cycle=false)
      @instruments.Custom =>
        @base.ql_fail("custom futures type has no date calculator")
    }
  }
  maturity
}

///|
pub fn FuturesRateHelper::convexityAdjustment(
  self : FuturesRateHelper,
) -> Double raise @base.QlError {
  if self.convexity_adjustment_.empty() {
    0.0
  } else {
    @quotes.Quote::value(self.convexity_adjustment_.get())
  }
}

///|
pub fn FuturesRateHelper::impliedQuote(
  self : FuturesRateHelper,
) -> Double raise @base.QlError {
  let curve = rate_helper_curve(self.term_structure_handle_)
  let forward_rate = (
      curve.discount(self.base_.earliest_date_) /
      curve.discount(self.base_.maturity_date_) -
      1.0
    ) /
    self.year_fraction_
  100.0 * (1.0 - (forward_rate + self.convexityAdjustment()))
}

///|
pub fn FuturesRateHelper::set_curve(
  self : FuturesRateHelper,
  curve : &@yield.YieldTermStructure,
) -> Unit raise @base.QlError {
  link_rate_helper_curve(self.base_, self.term_structure_handle_, Some(curve))
}

///|
/// QuantLib's acyclic visitor uses a directly typed callback here (K0001).
pub fn FuturesRateHelper::accept(
  self : FuturesRateHelper,
  visitor : @observe.Visitor[FuturesRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FuturesRateHelper with fn node(self) {
  self.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for FuturesRateHelper with fn base(
  self,
) {
  self.base_
}

///|
pub impl @termstructures.BootstrapHelper for FuturesRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for FuturesRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    Some(yield_term_structure_from(term_structure)),
  )
}

///|
pub impl @termstructures.BootstrapHelper for FuturesRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
/// Deposit helper using a synthetic Ibor index with the requested conventions.
pub struct DepositRateHelper {
  priv base_ : @termstructures.BootstrapHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv index_ : @indexes.IborIndex
  priv fixing_date_ : Ref[@time.Date]
}

///|
pub fn DepositRateHelper::new(
  rate : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
) -> DepositRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let currency : @currency.Currency = Default::default()
  let index = @indexes.IborIndex::new(
    "no-fix",
    tenor,
    fixing_days,
    currency,
    calendar,
    convention,
    end_of_month,
    day_counter,
    forwarding=term_structure_handle,
  )
  DepositRateHelper::create(rate, index, term_structure_handle, None, true)
}

///|
pub fn DepositRateHelper::with_index(
  rate : @quotes.QuoteHandleInput,
  index : @indexes.IborIndex,
) -> DepositRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let cloned_index = index.clone(term_structure_handle)
  DepositRateHelper::create(
    rate,
    cloned_index,
    term_structure_handle,
    None,
    true,
  )
}

///|
pub fn DepositRateHelper::with_fixing_date(
  rate : @quotes.QuoteHandleInput,
  fixing_date : @time.Date,
  index : @indexes.IborIndex,
) -> DepositRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let cloned_index = index.clone(term_structure_handle)
  DepositRateHelper::create(
    rate,
    cloned_index,
    term_structure_handle,
    Some(fixing_date),
    false,
  )
}

///|
fn DepositRateHelper::create(
  rate : @quotes.QuoteHandleInput,
  index : @indexes.IborIndex,
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure],
  fixed_fixing_date : @time.Date?,
  update_dates : Bool,
) -> DepositRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(rate)
  let fixing_date = Ref(
    match fixed_fixing_date {
      Some(date) => date
      None => @base.null()
    },
  )
  let initialize_dates = fn() raise @base.QlError {
    let earliest_date = match fixed_fixing_date {
      Some(date) => index.value_date(date)
      None =>
        @indexes.InterestRateIndex::fixing_calendar(index).advance(
          rate_helper_evaluation_date(),
          @indexes.InterestRateIndex::fixing_days(index),
          @time.Days,
        )
    }
    if fixed_fixing_date is None {
      fixing_date.val = @indexes.InterestRateIndex::fixing_date(
        index, earliest_date,
      )
    }
    let maturity_date = index.maturity_date(earliest_date)
    base.set_earliest_date(earliest_date)
    base.set_maturity_date(maturity_date)
    base.set_latest_date(maturity_date)
    base.set_latest_relevant_date(maturity_date)
    base.set_pillar_date(maturity_date)
  }
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base,
    initialize_dates,
    update_dates~,
  )
  initialize_dates()
  {
    base_: base,
    relative_base_: relative_base,
    term_structure_handle_: term_structure_handle,
    index_: index,
    fixing_date_: fixing_date,
  }
}

///|
pub fn DepositRateHelper::impliedQuote(
  self : DepositRateHelper,
) -> Double raise @base.QlError {
  let _ = rate_helper_curve(self.term_structure_handle_)
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  @curvebase.Index::fixing(
    self.index_,
    self.fixing_date_.val,
    forecast_todays_fixing=true,
  )
}

///|
pub fn DepositRateHelper::setTermStructure(
  self : DepositRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    term_structure,
  )
}

///|
pub fn DepositRateHelper::accept(
  self : DepositRateHelper,
  visitor : @observe.Visitor[DepositRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for DepositRateHelper with fn node(self) {
  self.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for DepositRateHelper with fn base(
  self,
) {
  self.base_
}

///|
pub impl @termstructures.BootstrapHelper for DepositRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for DepositRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    Some(yield_term_structure_from(term_structure)),
  )
}

///|
pub impl @termstructures.BootstrapHelper for DepositRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for DepositRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
/// FRA start-date configuration used by the helper's date callback.
priv enum FraStart {
  PeriodStart(@time.Period)
  ImmOffsets(Int32, Int32)
  ExplicitDates(@time.Date, @time.Date)
}

///|
/// FRA helper using an Ibor index, with indexed-coupon or discount-factor quotes.
pub struct FraRateHelper {
  priv base_ : @termstructures.BootstrapHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv index_ : @indexes.IborIndex
  priv fixing_date_ : Ref[@time.Date]
  priv spanning_time_ : Ref[Double]
  priv use_indexed_coupon_ : Bool
}

///|
/// Constructs an FRA helper from month offsets and custom index conventions.
pub fn FraRateHelper::new_months(
  rate : @quotes.QuoteHandleInput,
  months_to_start : Int32,
  months_to_end : Int32,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let helper = FraRateHelper::new_period(
    rate,
    @time.Period::new(months_to_start, @time.Months),
    months_to_end - months_to_start,
    fixing_days,
    calendar,
    convention,
    end_of_month,
    day_counter,
    pillar~,
    custom_pillar_date~,
    use_indexed_coupon~,
  )
  @base.ql_require(
    months_to_end > months_to_start,
    "monthsToEnd (\{months_to_end}) must be grater than monthsToStart (\{months_to_start})",
  )
  helper
}

///|
/// Constructs an FRA helper from month offsets and an existing Ibor index.
pub fn FraRateHelper::new_months_with_index(
  rate : @quotes.QuoteHandleInput,
  months_to_start : Int32,
  index : @indexes.IborIndex,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  FraRateHelper::with_period_start(
    rate,
    @time.Period::new(months_to_start, @time.Months),
    index,
    pillar~,
    custom_pillar_date~,
    use_indexed_coupon~,
  )
}

///|
/// Constructs an FRA helper from a forward-start period and custom conventions.
pub fn FraRateHelper::new_period(
  rate : @quotes.QuoteHandleInput,
  period_to_start : @time.Period,
  length_in_months : Int32,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let currency : @currency.Currency = Default::default()
  let index = @indexes.IborIndex::new(
    "no-fix",
    @time.Period::new(length_in_months, @time.Months),
    fixing_days,
    currency,
    calendar,
    convention,
    end_of_month,
    day_counter,
    forwarding=term_structure_handle,
  )
  FraRateHelper::create(
    rate,
    index,
    term_structure_handle,
    PeriodStart(period_to_start.copy()),
    true,
    pillar,
    custom_pillar_date,
    use_indexed_coupon,
    observe_index=false,
  )
}

///|
/// Constructs an FRA helper from a forward-start period and an Ibor index.
pub fn FraRateHelper::with_period_start(
  rate : @quotes.QuoteHandleInput,
  period_to_start : @time.Period,
  index : @indexes.IborIndex,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let cloned_index = index.clone(term_structure_handle)
  FraRateHelper::create(
    rate,
    cloned_index,
    term_structure_handle,
    PeriodStart(period_to_start.copy()),
    true,
    pillar,
    custom_pillar_date,
    use_indexed_coupon,
  )
}

///|
/// Constructs an FRA helper from IMM offsets and an Ibor index.
pub fn FraRateHelper::with_imm_offsets(
  rate : @quotes.QuoteHandleInput,
  imm_offset_start : Int32,
  imm_offset_end : Int32,
  index : @indexes.IborIndex,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let cloned_index = index.clone(term_structure_handle)
  FraRateHelper::create(
    rate,
    cloned_index,
    term_structure_handle,
    ImmOffsets(imm_offset_start, imm_offset_end),
    true,
    pillar,
    custom_pillar_date,
    use_indexed_coupon,
  )
}

///|
/// Constructs an FRA helper from explicit dates and an Ibor index.
pub fn FraRateHelper::with_dates(
  rate : @quotes.QuoteHandleInput,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @indexes.IborIndex,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  use_indexed_coupon~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let term_structure_handle = new_yield_term_structure_handle()
  let cloned_index = index.clone(term_structure_handle)
  FraRateHelper::create(
    rate,
    cloned_index,
    term_structure_handle,
    ExplicitDates(start_date, end_date),
    false,
    pillar,
    custom_pillar_date,
    use_indexed_coupon,
  )
}

///|
fn FraRateHelper::create(
  rate : @quotes.QuoteHandleInput,
  index : @indexes.IborIndex,
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure],
  start : FraStart,
  update_dates : Bool,
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
  use_indexed_coupon : Bool,
  observe_index~ : Bool = true,
) -> FraRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(rate)
  let fixing_date = Ref(@base.null())
  let spanning_time = Ref(0.0)
  let initialize_dates = fn() raise @base.QlError {
    initialize_fra_dates(
      base, index, fixing_date, spanning_time, start, update_dates, pillar, custom_pillar_date,
      use_indexed_coupon,
    )
  }
  if observe_index {
    let _ = @observe.Observable::node(index).unregister_with(
      @observe.Observable::node(term_structure_handle),
    )
    base.node.register_with(@observe.Observable::node(index))
  }
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base,
    initialize_dates,
    update_dates~,
  )
  initialize_dates()
  {
    base_: base,
    relative_base_: relative_base,
    term_structure_handle_: term_structure_handle,
    index_: index,
    fixing_date_: fixing_date,
    spanning_time_: spanning_time,
    use_indexed_coupon_: use_indexed_coupon,
  }
}

///|
fn initialize_fra_dates(
  base : @termstructures.BootstrapHelperBase,
  index : @indexes.IborIndex,
  fixing_date : Ref[@time.Date],
  spanning_time : Ref[Double],
  start : FraStart,
  update_dates : Bool,
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
  use_indexed_coupon : Bool,
) -> Unit raise @base.QlError {
  if update_dates {
    let spot_date = @indexes.InterestRateIndex::fixing_calendar(index).advance(
      rate_helper_evaluation_date(),
      @indexes.InterestRateIndex::fixing_days(index),
      @time.Days,
    )
    match start {
      PeriodStart(period) => {
        let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(index)
        let earliest_date = fixing_calendar.advance_period(
          spot_date,
          period,
          convention=index.business_day_convention(),
          end_of_month=index.end_of_month(),
        )
        let maturity_date = fixing_calendar.advance_period(
          spot_date,
          period.add_checked(@indexes.InterestRateIndex::tenor(index)),
          convention=index.business_day_convention(),
          end_of_month=index.end_of_month(),
        )
        base.set_earliest_date(earliest_date)
        base.set_maturity_date(maturity_date)
      }
      ImmOffsets(start_offset, end_offset) => {
        let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(index)
        let earliest_date = fixing_calendar.adjust(
          nth_imm_date(spot_date, start_offset),
        )
        let maturity_date = fixing_calendar.adjust(
          nth_imm_date(spot_date, end_offset),
        )
        base.set_earliest_date(earliest_date)
        base.set_maturity_date(maturity_date)
      }
      ExplicitDates(earliest_date, maturity_date) => {
        base.set_earliest_date(earliest_date)
        base.set_maturity_date(maturity_date)
      }
    }
  } else {
    match start {
      ExplicitDates(earliest_date, maturity_date) => {
        base.set_earliest_date(earliest_date)
        base.set_maturity_date(maturity_date)
      }
      _ => ()
    }
  }
  let earliest_date = base.earliest_date_
  let maturity_date = base.maturity_date_
  let latest_relevant_date = if use_indexed_coupon {
    index.maturity_date(earliest_date)
  } else {
    spanning_time.val = @indexes.InterestRateIndex::day_counter(index).year_fraction(
      earliest_date, maturity_date,
    )
    maturity_date
  }
  let selected_pillar = pillar_date(
    pillar, custom_pillar_date, maturity_date, latest_relevant_date, earliest_date,
  )
  fixing_date.val = @indexes.InterestRateIndex::fixing_date(
    index, earliest_date,
  )
  base.set_latest_relevant_date(latest_relevant_date)
  base.set_latest_date(selected_pillar)
  base.set_pillar_date(selected_pillar)
}

///|
fn nth_imm_date(
  date : @time.Date,
  offset : Int32,
) -> @time.Date raise @base.QlError {
  let mut imm_date = date
  for _ in 0..<offset {
    imm_date = @futures_codes.IMM::next_date(date=imm_date, main_cycle=true)
  }
  imm_date
}

///|
pub fn FraRateHelper::impliedQuote(
  self : FraRateHelper,
) -> Double raise @base.QlError {
  let curve = rate_helper_curve(self.term_structure_handle_)
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  if self.use_indexed_coupon_ {
    @curvebase.Index::fixing(
      self.index_,
      self.fixing_date_.val,
      forecast_todays_fixing=true,
    )
  } else {
    (
      curve.discount(self.base_.earliest_date_) /
      curve.discount(self.base_.maturity_date_) -
      1.0
    ) /
    self.spanning_time_.val
  }
}

///|
pub fn FraRateHelper::setTermStructure(
  self : FraRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    term_structure,
  )
}

///|
pub fn FraRateHelper::accept(
  self : FraRateHelper,
  visitor : @observe.Visitor[FraRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FraRateHelper with fn node(self) {
  self.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for FraRateHelper with fn base(self) {
  self.base_
}

///|
pub impl @termstructures.BootstrapHelper for FraRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for FraRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    Some(yield_term_structure_from(term_structure)),
  )
}

///|
pub impl @termstructures.BootstrapHelper for FraRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for FraRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}
