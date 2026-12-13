// Ported from QuantLib v1.44 ql/experimental/termstructures/crosscurrencyratehelpers.hpp.
// Ported from QuantLib v1.44 ql/experimental/termstructures/crosscurrencyratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki
// Copyright (C) 2025 Uzair Beg
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Protected state of relative-date cross-currency helpers (K0016).
pub(all) struct CrossCurrencySwapRateHelperBase {
  helper_base : @bootstrap.BootstrapHelperBase
  tenor : @time.Period
  fixing_days : Int32
  calendar : @time.Calendar
  convention : @time.BusinessDayConvention
  end_of_month : Bool
  payment_lag : Int32
  payment_lag_on_notional_exchanges : Bool
  collateral_handle : @observe.Handle[&@yield.YieldTermStructure]
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure]
  mut initial_notional_exchange_date : @time.Date
  mut final_notional_exchange_date : @time.Date
}

///|
/// Protected constructor in QuantLib.
pub fn CrossCurrencySwapRateHelperBase::new(
  quote : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
  payment_lag : Int32,
  payment_lag_on_notional_exchanges~ : Bool = false,
) -> Self raise @base.QlError {
  let helper_base = @bootstrap.BootstrapHelperBase::new(ExistingHandle(quote))
  helper_base.node.register_with(@observe.Observable::node(collateral_curve))
  {
    helper_base,
    tenor: tenor.copy(),
    fixing_days,
    calendar,
    convention,
    end_of_month,
    payment_lag,
    payment_lag_on_notional_exchanges,
    collateral_handle: collateral_curve,
    term_structure_handle: @observe.Handle::new(@observe.Observable::node),
    initial_notional_exchange_date: @base.null(),
    final_notional_exchange_date: @base.null(),
  }
}

///|
pub(open) trait CrossCurrencySwapRateHelperBehavior: @bootstrap.RelativeDateBootstrapHelper {
  fn cross_currency_swap_rate_helper_base(Self) -> CrossCurrencySwapRateHelperBase
}

///|
priv struct CrossCurrencyBootstrapBaseView {
  base : @bootstrap.BootstrapHelperBase
}

///|
impl @observe.Observable for CrossCurrencyBootstrapBaseView with fn node(self) {
  self.base.node
}

///|
impl @bootstrap.BootstrapHelper for CrossCurrencyBootstrapBaseView with fn base(
  self,
) {
  self.base
}

///|
impl @bootstrap.BootstrapHelper for CrossCurrencyBootstrapBaseView with fn implied_quote(
  _,
) raise {
  @base.ql_fail("no implied quote on the abstract base")
}

///|
/// Implement BootstrapHelper::set_term_structure by delegating to this base
/// implementation when the default cross-currency curve binding is needed (K0055).
pub fn CrossCurrencySwapRateHelperBase::bind_yield_curve(
  self : Self,
  curve : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  self.term_structure_handle.link_to(curve, register_as_observer=false)
  let structure : &@curvebase.TermStructure? = match curve {
    Some(value) => Some(value)
    None => None
  }
  @bootstrap.BootstrapHelper::set_term_structure(
    CrossCurrencyBootstrapBaseView::{ base: self.helper_base, },
    structure,
  )
}

///|
/// Protected helper for computing accrual, exchange, and last payment dates.
pub fn CrossCurrencySwapRateHelperBase::initialize_dates_from_legs(
  self : Self,
  first_leg : @core.Leg,
  second_leg : @core.Leg,
) -> Unit raise @base.QlError {
  let earliest = @cmp.minimum(
    @core.CashFlows::startDate(first_leg),
    @core.CashFlows::startDate(second_leg),
  )
  let maturity = @cmp.maximum(
    @core.CashFlows::maturityDate(first_leg),
    @core.CashFlows::maturityDate(second_leg),
  )
  guard first_leg is [.., first_last] && second_leg is [.., second_last] else {
    @base.ql_fail("empty cross-currency leg")
  }
  let exchange_lag = if self.payment_lag_on_notional_exchanges {
    self.payment_lag
  } else {
    0
  }
  self.initial_notional_exchange_date = self.calendar.advance(
    earliest,
    exchange_lag,
    @time.Days,
    convention=self.convention,
  )
  self.final_notional_exchange_date = self.calendar.advance(
    maturity,
    exchange_lag,
    @time.Days,
    convention=self.convention,
  )
  let last_payment = @cmp.maximum(
    @observe.Event::date(first_last),
    @observe.Event::date(second_last),
  )
  let latest = @cmp.maximum(maturity, last_payment)
  self.helper_base.set_earliest_date(earliest)
  self.helper_base.set_maturity_date(maturity)
  self.helper_base.set_latest_relevant_date(latest)
  self.helper_base.set_latest_date(latest)
}

///|
fn CrossCurrencySwapRateHelperBase::require_curves(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.term_structure_handle.empty(),
    "term structure not set",
  )
  @base.ql_require(
    !self.collateral_handle.empty(),
    "collateral term structure not set",
  )
}

///|
fn normalized_xccy_frequency(frequency : @time.Frequency?) -> @time.Frequency? {
  match frequency {
    Some(@time.NoFrequency) => None
    _ => frequency
  }
}

///|
fn CrossCurrencySwapRateHelperBase::leg_schedule(
  self : Self,
  evaluation_date : @time.Date,
  coupon_tenor : @time.Period,
) -> @schedules.Schedule raise @base.QlError {
  @base.ql_require(
    self.tenor.greater_equal(coupon_tenor),
    "XCCY instrument tenor should not be smaller than coupon frequency.",
  )
  let reference_date = self.calendar.adjust(evaluation_date)
  let start = self.calendar.advance(
    reference_date,
    self.fixing_days,
    @time.Days,
    convention=self.convention,
  )
  @schedules.MakeSchedule::new()
  .from(start)
  .to(start.add_period(self.tenor))
  .with_tenor(coupon_tenor)
  .with_calendar(self.calendar)
  .with_convention(self.convention)
  .end_of_month(flag=self.end_of_month)
  .with_rule(@time.Backward)
  .build()
}

///|
fn CrossCurrencySwapRateHelperBase::floating_leg_schedule(
  self : Self,
  evaluation_date : @time.Date,
  index : @indexes.IborIndex,
  frequency : @time.Frequency?,
) -> @schedules.Schedule raise @base.QlError {
  let tenor = match frequency {
    Some(value) => @time.Period::from_frequency(value)
    None => {
      @base.ql_require(
        !index.is_overnight(),
        "Require payment frequency for overnight indices.",
      )
      @indexes.InterestRateIndex::tenor(index)
    }
  }
  self.leg_schedule(evaluation_date, tenor)
}

///|
fn xccy_build_floating_leg(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  payment_lag : Int32,
  use_indexed_coupons : Bool?,
  stub_index_selection : @coupons_swaps.StubIndexSelection,
) -> @core.Leg raise @base.QlError {
  match @indexes.OvernightIndex::from_ibor_index(index) {
    Some(overnight) =>
      @coupons_swaps.OvernightLeg::new(schedule, overnight)
      .withNotional(1.0)
      .withPaymentLag(payment_lag)
      .build()
    None => {
      let leg = @coupons_swaps.IborLeg::new(schedule, index)
        .with_notional(1.0)
        .with_payment_lag(payment_lag)
        .with_stub_index_selection(stub_index_selection)
      if use_indexed_coupons is Some(indexed) {
        ignore(leg.with_indexed_coupons(indexed~))
      }
      leg.build()
    }
  }
}

///|
fn xccy_register_index(
  helper : CrossCurrencySwapRateHelperBase,
  index : @indexes.IborIndex,
  stub_index_selection : @coupons_swaps.StubIndexSelection,
) -> Unit raise @base.QlError {
  let node = helper.helper_base.node
  node.register_with(@observe.Observable::node(index))
  for candidate in stub_index_selection.indices() {
    node.register_with(@observe.Observable::node(candidate))
  }
}

///|
fn xccy_evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
fn xccy_as_yield_curve(
  structure : &@curvebase.TermStructure?,
) -> &@yield.YieldTermStructure? raise @base.QlError {
  match structure {
    Some(value) => {
      guard @yield.as_yield_term_structure(value) is Some(curve) else {
        @base.ql_fail("term structure is not a yield term structure")
      }
      Some(curve)
    }
    None => None
  }
}

///|
/// Protected state of cross-currency basis helpers (K0016).
pub(all) struct CrossCurrencyBasisSwapRateHelperBase {
  base : CrossCurrencySwapRateHelperBase
  base_ccy_index : @indexes.IborIndex
  quote_ccy_index : @indexes.IborIndex
  is_fx_base_currency_collateral_currency : Bool
  is_basis_on_fx_base_currency_leg : Bool
  payment_frequency : @time.Frequency?
  quote_currency_payment_frequency : @time.Frequency?
  use_indexed_coupons : Bool?
  base_stub_index_selection : @coupons_swaps.StubIndexSelection
  quote_stub_index_selection : @coupons_swaps.StubIndexSelection
  mut base_ccy_schedule : @schedules.Schedule
  mut quote_ccy_schedule : @schedules.Schedule
  mut base_ccy_ibor_leg : @core.Leg
  mut quote_ccy_ibor_leg : @core.Leg
}

///|
/// Protected constructor in QuantLib.
pub fn CrossCurrencyBasisSwapRateHelperBase::new(
  basis : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_currency_index : @indexes.IborIndex,
  quote_currency_index : @indexes.IborIndex,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
  is_fx_base_currency_collateral_currency : Bool,
  is_basis_on_fx_base_currency_leg : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  quote_currency_payment_frequency? : @time.Frequency,
  use_indexed_coupons~ : Bool? = None,
  payment_lag_on_notional_exchanges~ : Bool = false,
  base_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  quote_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  let base = CrossCurrencySwapRateHelperBase::new(
    basis,
    tenor,
    fixing_days,
    calendar,
    convention,
    end_of_month,
    collateral_curve,
    payment_lag,
    payment_lag_on_notional_exchanges~,
  )
  xccy_register_index(base, base_currency_index, base_stub_index_selection)
  xccy_register_index(base, quote_currency_index, quote_stub_index_selection)
  let self = {
    base,
    base_ccy_index: base_currency_index,
    quote_ccy_index: quote_currency_index,
    is_fx_base_currency_collateral_currency,
    is_basis_on_fx_base_currency_leg,
    payment_frequency: normalized_xccy_frequency(payment_frequency),
    quote_currency_payment_frequency: normalized_xccy_frequency(
      quote_currency_payment_frequency,
    ),
    use_indexed_coupons,
    base_stub_index_selection,
    quote_stub_index_selection,
    base_ccy_schedule: Default::default(),
    quote_ccy_schedule: Default::default(),
    base_ccy_ibor_leg: [],
    quote_ccy_ibor_leg: [],
  }
  self.initialize_dates()
  self
}

///|
pub(open) trait CrossCurrencyBasisSwapRateHelperBehavior: CrossCurrencySwapRateHelperBehavior {
  fn cross_currency_basis_swap_rate_helper_base(Self) -> CrossCurrencyBasisSwapRateHelperBase
  fn initialize_basis_swap_dates(Self) -> Unit raise @base.QlError = _
}

///|
impl CrossCurrencyBasisSwapRateHelperBehavior with fn initialize_basis_swap_dates(
  self,
) raise {
  self.cross_currency_basis_swap_rate_helper_base().initialize_dates()
}

///|
/// Protected date initialization in QuantLib.
pub fn CrossCurrencyBasisSwapRateHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let today = xccy_evaluation_date()
  let quote_frequency = match self.quote_currency_payment_frequency {
    Some(_) as frequency => frequency
    None => self.payment_frequency
  }
  let base_schedule = self.base.floating_leg_schedule(
    today,
    self.base_ccy_index,
    self.payment_frequency,
  )
  let base_leg = xccy_build_floating_leg(
    base_schedule,
    self.base_ccy_index,
    self.base.payment_lag,
    self.use_indexed_coupons,
    self.base_stub_index_selection,
  )
  let quote_schedule = self.base.floating_leg_schedule(
    today,
    self.quote_ccy_index,
    quote_frequency,
  )
  let quote_leg = xccy_build_floating_leg(
    quote_schedule,
    self.quote_ccy_index,
    self.base.payment_lag,
    self.use_indexed_coupons,
    self.quote_stub_index_selection,
  )
  self.base.initialize_dates_from_legs(base_leg, quote_leg)
  self.base_ccy_schedule = base_schedule
  self.quote_ccy_schedule = quote_schedule
  self.base_ccy_ibor_leg = base_leg
  self.quote_ccy_ibor_leg = quote_leg
}

///|
/// Protected discount handle selector in QuantLib.
pub fn CrossCurrencyBasisSwapRateHelperBase::base_ccy_leg_discount_handle(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  if self.is_fx_base_currency_collateral_currency {
    self.base.collateral_handle
  } else {
    self.base.term_structure_handle
  }
}

///|
/// Protected discount handle selector in QuantLib.
pub fn CrossCurrencyBasisSwapRateHelperBase::quote_ccy_leg_discount_handle(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  if self.is_fx_base_currency_collateral_currency {
    self.base.term_structure_handle
  } else {
    self.base.collateral_handle
  }
}

///|
fn xccy_constant_leg_npv_bps(
  leg : @core.Leg,
  initial : @time.Date,
  final_date : @time.Date,
  discount : @observe.Handle[&@yield.YieldTermStructure],
) -> (Double, Double) raise @base.QlError {
  let curve = discount.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let (npv, bps) = @core.CashFlows::npvbps(
    leg,
    curve,
    include_settlement_date_flows=Some(true),
    settlement_date=reference_date,
    npv_date=reference_date,
  )
  let npv = npv + -1.0 * @yield.YieldTermStructure::discount(curve, initial)
  let npv = npv + @yield.YieldTermStructure::discount(curve, final_date)
  (npv, bps / 1.0e-4)
}

///|
fn xccy_build_constant_basis_swap(
  state : CrossCurrencyBasisSwapRateHelperBase,
) -> @swaps.ConstNotionalCrossCurrencyBasisSwap raise @base.QlError {
  let base_currency = @indexes.InterestRateIndex::currency(state.base_ccy_index)
  let quote_currency = @indexes.InterestRateIndex::currency(
    state.quote_ccy_index,
  )
  let swap = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
    1.0,
    base_currency,
    state.base_ccy_schedule,
    state.base_ccy_index,
    0.0,
    1.0,
    1.0,
    quote_currency,
    state.quote_ccy_schedule,
    state.quote_ccy_index,
    0.0,
    1.0,
    pay_payment_lag=state.base.payment_lag,
    rec_payment_lag=state.base.payment_lag,
    use_indexed_coupons=state.use_indexed_coupons,
    payment_lag_on_notional_exchanges=state.base.payment_lag_on_notional_exchanges,
    pay_stub_index_selection=state.base_stub_index_selection,
    rec_stub_index_selection=state.quote_stub_index_selection,
  )
  let engine = @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
    quote_currency,
    state.quote_ccy_leg_discount_handle(),
    base_currency,
    state.base_ccy_leg_discount_handle(),
    @quotes.make_quote_handle(1.0),
    include_settlement_date_flows=true,
  )
  @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)
  swap
}

///|
fn xccy_build_mtm_basis_swap(
  state : CrossCurrencyBasisSwapRateHelperBase,
  reset_base : Bool,
  fx_reset_fixing_days : Int32,
  fx_reset_fixing_calendar : @time.Calendar,
) -> @fx.MtMCrossCurrencyBasisSwap raise @base.QlError {
  let base_currency = @indexes.InterestRateIndex::currency(state.base_ccy_index)
  let quote_currency = @indexes.InterestRateIndex::currency(
    state.quote_ccy_index,
  )
  let swap = @fx.MtMCrossCurrencyBasisSwap::new(
    @fx.PayFxBaseCurrency,
    1.0,
    base_currency,
    state.base_ccy_schedule,
    state.base_ccy_index,
    0.0,
    1.0,
    1.0,
    quote_currency,
    state.quote_ccy_schedule,
    state.quote_ccy_index,
    0.0,
    1.0,
    reset_base,
    fx_reset_fixing_days~,
    fx_reset_fixing_calendar~,
    fx_base_payment_lag=state.base.payment_lag,
    fx_quote_payment_lag=state.base.payment_lag,
    fx_base_payment_convention=state.base.convention,
    fx_quote_payment_convention=state.base.convention,
    use_indexed_coupons=state.use_indexed_coupons,
    fx_base_stub_index_selection=state.base_stub_index_selection,
    fx_quote_stub_index_selection=state.quote_stub_index_selection,
  )
  let engine = @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
    quote_currency,
    state.quote_ccy_leg_discount_handle(),
    base_currency,
    state.base_ccy_leg_discount_handle(),
    @quotes.make_quote_handle(1.0),
    include_settlement_date_flows=true,
  )
  @fx.set_mtm_cross_currency_basis_swap_pricing_engine(swap, engine)
  swap
}

///|
pub struct ConstNotionalCrossCurrencyBasisSwapRateHelper {
  priv state : CrossCurrencyBasisSwapRateHelperBase
  priv relative : @bootstrap.RelativeDateBootstrapHelperBase
  priv swap_ : Ref[@swaps.ConstNotionalCrossCurrencyBasisSwap]
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapRateHelper::new(
  basis : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_currency_index : @indexes.IborIndex,
  quote_currency_index : @indexes.IborIndex,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
  is_fx_base_currency_collateral_currency : Bool,
  is_basis_on_fx_base_currency_leg : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  quote_currency_payment_frequency? : @time.Frequency,
  use_indexed_coupons~ : Bool? = None,
  payment_lag_on_notional_exchanges~ : Bool = false,
  base_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  quote_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  let state = CrossCurrencyBasisSwapRateHelperBase::new(
    basis,
    tenor,
    fixing_days,
    calendar,
    convention,
    end_of_month,
    base_currency_index,
    quote_currency_index,
    collateral_curve,
    is_fx_base_currency_collateral_currency,
    is_basis_on_fx_base_currency_leg,
    payment_frequency?,
    payment_lag~,
    quote_currency_payment_frequency?,
    use_indexed_coupons~,
    payment_lag_on_notional_exchanges~,
    base_stub_index_selection~,
    quote_stub_index_selection~,
  )
  let swap_ = Ref(xccy_build_constant_basis_swap(state))
  let relative = @bootstrap.RelativeDateBootstrapHelperBase::new(
    state.base.helper_base,
    () => {
      state.initialize_dates()
      swap_.val = xccy_build_constant_basis_swap(state)
    },
  )
  { state, relative, swap_, }
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapRateHelper::swap(
  self : Self,
) -> @swaps.ConstNotionalCrossCurrencyBasisSwap raise @base.QlError {
  @bootstrap.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.swap_.val
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  self.state.base.require_curves()
  @bootstrap.RelativeDateBootstrapHelper::synchronize_dates(self)
  let state = self.state
  let initial = state.base.initial_notional_exchange_date
  let final_date = state.base.final_notional_exchange_date
  let (base_npv, base_bps) = xccy_constant_leg_npv_bps(
    state.base_ccy_ibor_leg,
    initial,
    final_date,
    state.base_ccy_leg_discount_handle(),
  )
  let (quote_npv, quote_bps) = xccy_constant_leg_npv_bps(
    state.quote_ccy_ibor_leg,
    initial,
    final_date,
    state.quote_ccy_leg_discount_handle(),
  )
  let bps = if state.is_basis_on_fx_base_currency_leg {
    -base_bps
  } else {
    quote_bps
  }
  @base.ql_require(bps.abs() > 0.0, "null BPS")
  -(quote_npv - base_npv) / bps
}

///|
pub impl CrossCurrencyBasisSwapRateHelperBehavior for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn cross_currency_basis_swap_rate_helper_base(
  self,
) {
  self.state
}

///|
pub impl CrossCurrencyBasisSwapRateHelperBehavior for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn initialize_basis_swap_dates(
  self,
) raise {
  self.state.initialize_dates()
  self.swap_.val = xccy_build_constant_basis_swap(self.state)
}

///|
pub struct MtMCrossCurrencyBasisSwapRateHelper {
  priv state : CrossCurrencyBasisSwapRateHelperBase
  priv relative : @bootstrap.RelativeDateBootstrapHelperBase
  priv swap_ : Ref[@fx.MtMCrossCurrencyBasisSwap]
  reset_base : Bool
  fx_reset_fixing_days : Int32
  fx_reset_fixing_calendar : @time.Calendar
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::new(
  basis : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_currency_index : @indexes.IborIndex,
  quote_currency_index : @indexes.IborIndex,
  collateral_curve : @observe.Handle[&@yield.YieldTermStructure],
  is_fx_base_currency_collateral_currency : Bool,
  is_basis_on_fx_base_currency_leg : Bool,
  is_fx_base_currency_leg_resettable : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  quote_currency_payment_frequency? : @time.Frequency,
  fx_reset_fixing_days~ : Int32 = 0,
  fx_reset_fixing_calendar~ : @time.Calendar = @time.Calendar::new(),
  use_indexed_coupons~ : Bool? = None,
  base_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  quote_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  let state = CrossCurrencyBasisSwapRateHelperBase::new(
    basis,
    tenor,
    fixing_days,
    calendar,
    convention,
    end_of_month,
    base_currency_index,
    quote_currency_index,
    collateral_curve,
    is_fx_base_currency_collateral_currency,
    is_basis_on_fx_base_currency_leg,
    payment_frequency?,
    payment_lag~,
    quote_currency_payment_frequency?,
    use_indexed_coupons~,
    base_stub_index_selection~,
    quote_stub_index_selection~,
  )
  let swap_ = Ref(
    xccy_build_mtm_basis_swap(
      state, is_fx_base_currency_leg_resettable, fx_reset_fixing_days, fx_reset_fixing_calendar,
    ),
  )
  let relative = @bootstrap.RelativeDateBootstrapHelperBase::new(
    state.base.helper_base,
    () => {
      state.initialize_dates()
      swap_.val = xccy_build_mtm_basis_swap(
        state, is_fx_base_currency_leg_resettable, fx_reset_fixing_days, fx_reset_fixing_calendar,
      )
    },
  )
  {
    state,
    relative,
    swap_,
    reset_base: is_fx_base_currency_leg_resettable,
    fx_reset_fixing_days,
    fx_reset_fixing_calendar,
  }
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::swap(
  self : Self,
) -> @fx.MtMCrossCurrencyBasisSwap raise @base.QlError {
  @bootstrap.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.swap_.val
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  self.state.base.require_curves()
  let swap = self.swap()
  @swapbase.Swap::deep_update_swap(swap)
  if self.state.is_basis_on_fx_base_currency_leg {
    swap.fairFxBaseSpread()
  } else {
    swap.fairFxQuoteSpread()
  }
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::fxResetFixingDays(
  self : Self,
) -> Int32 {
  self.fx_reset_fixing_days
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::fxResetFixingCalendar(
  self : Self,
) -> @time.Calendar {
  self.fx_reset_fixing_calendar
}

///|
pub impl CrossCurrencyBasisSwapRateHelperBehavior for MtMCrossCurrencyBasisSwapRateHelper with fn cross_currency_basis_swap_rate_helper_base(
  self,
) {
  self.state
}

///|
pub impl CrossCurrencyBasisSwapRateHelperBehavior for MtMCrossCurrencyBasisSwapRateHelper with fn initialize_basis_swap_dates(
  self,
) raise {
  self.state.initialize_dates()
  self.swap_.val = xccy_build_mtm_basis_swap(
    self.state,
    self.reset_base,
    self.fx_reset_fixing_days,
    self.fx_reset_fixing_calendar,
  )
}

///|
/// Par fixed-vs-floating cross-currency bootstrap helper.
pub struct ConstNotionalCrossCurrencySwapRateHelper {
  priv state : CrossCurrencySwapRateHelperBase
  priv relative : @bootstrap.RelativeDateBootstrapHelperBase
  fixed_frequency : @time.Frequency
  fixed_day_count : @time.DayCounter
  float_index : @indexes.IborIndex
  collateral_on_fixed_leg : Bool
  use_indexed_coupons : Bool?
  float_payment_frequency : @time.Frequency?
  float_stub_index_selection : @coupons_swaps.StubIndexSelection
  swap_ : Ref[@swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap]
}

///|
pub fn ConstNotionalCrossCurrencySwapRateHelper::new(
  fixed_rate : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  fixing_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  fixed_frequency : @time.Frequency,
  fixed_day_count : @time.DayCounter,
  float_index : @indexes.IborIndex?,
  collateral_on_fixed_leg_curve : @observe.Handle[&@yield.YieldTermStructure],
  collateral_on_fixed_leg : Bool,
  payment_lag~ : Int32 = 0,
  use_indexed_coupons~ : Bool? = None,
  float_payment_frequency? : @time.Frequency,
  float_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  guard float_index is Some(float_index) else {
    @base.ql_fail("floating index required")
  }
  let state = CrossCurrencySwapRateHelperBase::new(
    fixed_rate, tenor, fixing_days, calendar, convention, end_of_month, collateral_on_fixed_leg_curve,
    payment_lag,
  )
  xccy_register_index(state, float_index, float_stub_index_selection)
  let float_payment_frequency = normalized_xccy_frequency(
    float_payment_frequency,
  )
  let build = fn() raise @base.QlError {
    xccy_build_fixed_float_swap(
      state, fixed_frequency, fixed_day_count, float_index, collateral_on_fixed_leg,
      use_indexed_coupons, float_payment_frequency, float_stub_index_selection,
    )
  }
  let swap_ = Ref(build())
  let relative = @bootstrap.RelativeDateBootstrapHelperBase::new(
    state.helper_base,
    () => swap_.val = build(),
  )
  {
    state,
    relative,
    fixed_frequency,
    fixed_day_count,
    float_index,
    collateral_on_fixed_leg,
    use_indexed_coupons,
    float_payment_frequency,
    float_stub_index_selection,
    swap_,
  }
}

///|
fn xccy_fixed_float_discount_handles(
  state : CrossCurrencySwapRateHelperBase,
  collateral_on_fixed_leg : Bool,
) -> (
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@yield.YieldTermStructure],
) {
  if collateral_on_fixed_leg {
    (state.collateral_handle, state.term_structure_handle)
  } else {
    (state.term_structure_handle, state.collateral_handle)
  }
}

///|
/// Protected fixed-leg discount selector in QuantLib.
pub fn ConstNotionalCrossCurrencySwapRateHelper::fixed_leg_discount_handle(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  let (fixed, _) = xccy_fixed_float_discount_handles(
    self.state,
    self.collateral_on_fixed_leg,
  )
  fixed
}

///|
/// Protected floating-leg discount selector in QuantLib.
pub fn ConstNotionalCrossCurrencySwapRateHelper::floating_leg_discount_handle(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  let (_, floating) = xccy_fixed_float_discount_handles(
    self.state,
    self.collateral_on_fixed_leg,
  )
  floating
}

///|
/// Protected date initialization in QuantLib.
pub fn ConstNotionalCrossCurrencySwapRateHelper::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  self.swap_.val = xccy_build_fixed_float_swap(
    self.state,
    self.fixed_frequency,
    self.fixed_day_count,
    self.float_index,
    self.collateral_on_fixed_leg,
    self.use_indexed_coupons,
    self.float_payment_frequency,
    self.float_stub_index_selection,
  )
}

///|
fn xccy_build_fixed_float_swap(
  state : CrossCurrencySwapRateHelperBase,
  fixed_frequency : @time.Frequency,
  fixed_day_count : @time.DayCounter,
  float_index : @indexes.IborIndex,
  collateral_on_fixed_leg : Bool,
  use_indexed_coupons : Bool?,
  float_payment_frequency : @time.Frequency?,
  float_stub_index_selection : @coupons_swaps.StubIndexSelection,
) -> @swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap raise @base.QlError {
  let today = xccy_evaluation_date()
  let fixed_schedule = state.leg_schedule(
    today,
    @time.Period::from_frequency(fixed_frequency),
  )
  let float_schedule = state.floating_leg_schedule(
    today, float_index, float_payment_frequency,
  )
  let fixed_currency : @currency.Currency = Default::default()
  let float_currency = @indexes.InterestRateIndex::currency(float_index)
  let swap = @swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap::new(
    @swapbase.Payer,
    1.0,
    fixed_currency,
    fixed_schedule,
    0.01,
    fixed_day_count,
    state.convention,
    state.payment_lag,
    state.calendar,
    1.0,
    float_currency,
    float_schedule,
    float_index,
    0.0,
    state.convention,
    state.payment_lag,
    state.calendar,
    use_indexed_coupons~,
    float_stub_index_selection~,
  )
  let (fixed_discount, float_discount) = xccy_fixed_float_discount_handles(
    state, collateral_on_fixed_leg,
  )
  let engine = @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
    float_currency,
    float_discount,
    fixed_currency,
    fixed_discount,
    @quotes.make_quote_handle(1.0),
    include_settlement_date_flows=true,
  )
  @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)
  state.initialize_dates_from_legs(
    @base.ql_wrap(() => @swapbase.Swap::leg(swap, 0)),
    @base.ql_wrap(() => @swapbase.Swap::leg(swap, 1)),
  )
  swap
}

///|
pub fn ConstNotionalCrossCurrencySwapRateHelper::swap(
  self : Self,
) -> @swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap raise @base.QlError {
  @bootstrap.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.swap_.val
}

///|
pub fn ConstNotionalCrossCurrencySwapRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  self.state.require_curves()
  let swap = self.swap()
  @swapbase.Swap::deep_update_swap(swap)
  swap.fairRate()
}

///|
pub impl CrossCurrencySwapRateHelperBehavior for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn cross_currency_swap_rate_helper_base(
  self,
) {
  self.state.base
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn node(
  self,
) {
  self.state.base.helper_base.node
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn base(
  self,
) {
  self.state.base.helper_base
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.base.bind_yield_curve(xccy_as_yield_curve(structure))
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for ConstNotionalCrossCurrencyBasisSwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative
}

///|
pub impl CrossCurrencySwapRateHelperBehavior for MtMCrossCurrencyBasisSwapRateHelper with fn cross_currency_swap_rate_helper_base(
  self,
) {
  self.state.base
}

///|
pub fn MtMCrossCurrencyBasisSwapRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for MtMCrossCurrencyBasisSwapRateHelper with fn node(
  self,
) {
  self.state.base.helper_base.node
}

///|
pub impl @bootstrap.BootstrapHelper for MtMCrossCurrencyBasisSwapRateHelper with fn base(
  self,
) {
  self.state.base.helper_base
}

///|
pub impl @bootstrap.BootstrapHelper for MtMCrossCurrencyBasisSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @bootstrap.BootstrapHelper for MtMCrossCurrencyBasisSwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.base.bind_yield_curve(xccy_as_yield_curve(structure))
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for MtMCrossCurrencyBasisSwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative
}

///|
pub impl CrossCurrencySwapRateHelperBehavior for ConstNotionalCrossCurrencySwapRateHelper with fn cross_currency_swap_rate_helper_base(
  self,
) {
  self.state
}

///|
pub fn ConstNotionalCrossCurrencySwapRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for ConstNotionalCrossCurrencySwapRateHelper with fn node(
  self,
) {
  self.state.helper_base.node
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencySwapRateHelper with fn base(
  self,
) {
  self.state.helper_base
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencySwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @bootstrap.BootstrapHelper for ConstNotionalCrossCurrencySwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.bind_yield_curve(xccy_as_yield_curve(structure))
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for ConstNotionalCrossCurrencySwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative
}
