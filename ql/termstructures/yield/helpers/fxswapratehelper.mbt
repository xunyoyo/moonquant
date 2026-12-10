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
priv struct FxSwapRateHelperConfig {
  tenor : @time.Period
  fixing_days : Int32
  calendar : @time.Calendar
  convention : @time.BusinessDayConvention
  end_of_month : Bool
  is_base_currency_collateral : Bool
  collateral_handle : @observe.Handle[&@yield.YieldTermStructure]
  collateral_relinkable_handle : @observe.Handle[&@yield.YieldTermStructure]
  trading_calendar : @time.Calendar
  adjustment_calendar : @time.Calendar
}

///|
/// Rate helper for bootstrapping over FX swap forward points.
pub struct FxSwapRateHelper {
  priv base_ : @termstructures.BootstrapHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv spot_handle_ : @observe.Handle[&@quotes.Quote]
  priv config_ : FxSwapRateHelperConfig
}

///|
/// Constructs a relative-date FX swap helper.
pub fn FxSwapRateHelper::new(
  forward_point : @observe.Handle[&@quotes.Quote],
  spot_fx : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  is_fx_base_currency_collateral_currency : Bool,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
  trading_calendar~ : @time.Calendar = @time.Calendar::new(),
) -> FxSwapRateHelper raise @base.QlError {
  let joint_calendar = if trading_calendar.empty() {
    calendar
  } else {
    @time.Calendar::new(
      implementation=Some(
        @calendars.JointCalendar::from_two(
          trading_calendar,
          calendar,
          rule=@calendars.JoinHolidays,
        ),
      ),
    )
  }
  FxSwapRateHelper::create(
    forward_point,
    spot_fx,
    tenor,
    fixing_days,
    calendar,
    convention,
    end_of_month,
    is_fx_base_currency_collateral_currency,
    collateral_curve,
    trading_calendar,
    joint_calendar,
    @base.null(),
    @base.null(),
    true,
  )
}

///|
/// Constructs an FX swap helper from explicit start and end dates.
pub fn FxSwapRateHelper::with_dates(
  forward_point : @observe.Handle[&@quotes.Quote],
  spot_fx : @observe.Handle[&@quotes.Quote],
  start_date : @time.Date,
  end_date : @time.Date,
  is_fx_base_currency_collateral_currency : Bool,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> FxSwapRateHelper raise @base.QlError {
  let empty_calendar = @time.Calendar::new()
  FxSwapRateHelper::create(
    forward_point,
    spot_fx,
    @time.Period::new(0, @time.Days),
    0,
    empty_calendar,
    @time.Unadjusted,
    false,
    is_fx_base_currency_collateral_currency,
    collateral_curve,
    empty_calendar,
    empty_calendar,
    start_date,
    end_date,
    false,
  )
}

///|
fn FxSwapRateHelper::create(
  forward_point : @observe.Handle[&@quotes.Quote],
  spot_fx : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  is_base_currency_collateral : Bool,
  collateral_handle : @observe.Handle[&@yield.YieldTermStructure],
  trading_calendar : @time.Calendar,
  adjustment_calendar : @time.Calendar,
  explicit_start_date : @time.Date,
  explicit_end_date : @time.Date,
  update_dates : Bool,
) -> FxSwapRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(
    @quotes.ExistingHandle(forward_point),
  )
  let term_structure_handle = new_yield_term_structure_handle()
  let collateral_relinkable_handle = new_yield_term_structure_handle()
  let config : FxSwapRateHelperConfig = {
    tenor: tenor.copy(),
    fixing_days,
    calendar,
    convention,
    end_of_month,
    is_base_currency_collateral,
    collateral_handle,
    collateral_relinkable_handle,
    trading_calendar,
    adjustment_calendar,
  }
  base.node.register_with(@observe.Observable::node(spot_fx))
  base.node.register_with(@observe.Observable::node(collateral_handle))
  let initialize_dates = fn() raise @base.QlError {
    initialize_fx_swap_dates(
      base, config, explicit_start_date, explicit_end_date, update_dates,
    )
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
    spot_handle_: spot_fx,
    config_: config,
  }
}

///|
fn initialize_fx_swap_dates(
  base : @termstructures.BootstrapHelperBase,
  config : FxSwapRateHelperConfig,
  explicit_start_date : @time.Date,
  explicit_end_date : @time.Date,
  update_dates : Bool,
) -> Unit raise @base.QlError {
  if !update_dates {
    base.set_earliest_date(explicit_start_date)
    base.set_latest_date(explicit_end_date)
    return
  }
  let reference_date = config.calendar.adjust(rate_helper_evaluation_date())
  let mut earliest_date = config.calendar.advance(
    reference_date,
    config.fixing_days,
    @time.Days,
  )
  let latest_date = if config.trading_calendar.empty() {
    config.calendar.advance_period(
      earliest_date,
      config.tenor,
      convention=config.convention,
      end_of_month=config.end_of_month,
    )
  } else {
    earliest_date = config.adjustment_calendar.adjust(earliest_date)
    config.adjustment_calendar.advance_period(
      earliest_date,
      config.tenor,
      convention=config.convention,
      end_of_month=config.end_of_month,
    )
  }
  base.set_earliest_date(earliest_date)
  base.set_latest_date(latest_date)
}

///|
pub fn FxSwapRateHelper::spot(
  self : FxSwapRateHelper,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.spot_handle_.get())
}

///|
pub fn FxSwapRateHelper::tenor(self : FxSwapRateHelper) -> @time.Period {
  self.config_.tenor.copy()
}

///|
pub fn FxSwapRateHelper::fixingDays(self : FxSwapRateHelper) -> Int32 {
  self.config_.fixing_days
}

///|
pub fn FxSwapRateHelper::calendar(self : FxSwapRateHelper) -> @time.Calendar {
  self.config_.calendar
}

///|
pub fn FxSwapRateHelper::businessDayConvention(
  self : FxSwapRateHelper,
) -> @time.BusinessDayConvention {
  self.config_.convention
}

///|
pub fn FxSwapRateHelper::endOfMonth(self : FxSwapRateHelper) -> Bool {
  self.config_.end_of_month
}

///|
pub fn FxSwapRateHelper::isFxBaseCurrencyCollateralCurrency(
  self : FxSwapRateHelper,
) -> Bool {
  self.config_.is_base_currency_collateral
}

///|
pub fn FxSwapRateHelper::tradingCalendar(
  self : FxSwapRateHelper,
) -> @time.Calendar {
  self.config_.trading_calendar
}

///|
pub fn FxSwapRateHelper::adjustmentCalendar(
  self : FxSwapRateHelper,
) -> @time.Calendar {
  self.config_.adjustment_calendar
}

///|
pub fn FxSwapRateHelper::impliedQuote(
  self : FxSwapRateHelper,
) -> Double raise @base.QlError {
  let curve = rate_helper_curve(self.term_structure_handle_)
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  @base.ql_require(
    !self.config_.collateral_handle.empty(),
    "collateral term structure not set",
  )
  let collateral_curve = self.config_.collateral_handle.get()
  let collateral_ratio = collateral_curve.discount(self.base_.earliest_date_) /
    collateral_curve.discount(self.base_.latest_date_)
  let ratio = curve.discount(self.base_.earliest_date_) /
    curve.discount(self.base_.latest_date_)
  let spot = self.spot()
  if self.config_.is_base_currency_collateral {
    (ratio / collateral_ratio - 1.0) * spot
  } else {
    (collateral_ratio / ratio - 1.0) * spot
  }
}

///|
pub fn FxSwapRateHelper::setTermStructure(
  self : FxSwapRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  @base.ql_require(term_structure is Some(_), "null term structure given")
  self.config_.collateral_relinkable_handle.link_to(
    Some(self.config_.collateral_handle.get()),
    register_as_observer=false,
  )
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    term_structure,
  )
}

///|
pub fn FxSwapRateHelper::accept(
  self : FxSwapRateHelper,
  visitor : @observe.Visitor[FxSwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FxSwapRateHelper with fn node(self) {
  self.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for FxSwapRateHelper with fn base(self) {
  self.base_
}

///|
pub impl @termstructures.BootstrapHelper for FxSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for FxSwapRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = yield_term_structure_from(term_structure)
  self.setTermStructure(Some(curve))
}

///|
pub impl @termstructures.BootstrapHelper for FxSwapRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for FxSwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}
