// Ported from QuantLib v1.44 ql/termstructures/yield/bondhelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/bondhelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Toyin Akin
// Copyright (C) 2007, 2009 StatPro Italia srl
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// BondHelper's protected state, available to derived helpers (K0016).
pub(all) struct BondHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  mut bond_ : &@bonds.Bond
  mut term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  mut price_type_ : @bonds.BondPriceType
}

///|
/// Recomputes the helper dates after an evaluation-date change.
pub fn BondHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let bond = self.bond_
  let cashflows = bond.cashflows()
  let latest = match cashflows.last() {
    Some(last) => @observe.Event::date(last)
    None => @base.ql_fail("bond with no cashflows")
  }
  let maturity = bond.maturity_date()
  self.helper_base.set_earliest_date(bond.next_cash_flow_date())
  self.helper_base.set_latest_date(latest)
  self.helper_base.set_maturity_date(maturity)
  self.helper_base.set_latest_relevant_date(maturity)
  self.helper_base.set_pillar_date(maturity)
}

///|
/// Constructs the base with an independent Bond and discounting engine.
/// The curve reference date is assumed stable between calls to setTermStructure.
pub fn BondHelperBase::new(
  price : @observe.Handle[&@quotes.Quote],
  bond : &@bonds.Bond,
  price_type~ : @bonds.BondPriceType = @bonds.Clean,
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(
    @quotes.ExistingHandle(price),
  )
  let bond = copy_bond_for_helper(bond)
  let bond : &@bonds.Bond = bond
  let term_structure_handle = new_yield_term_structure_handle()
  let engine = @bonds.DiscountingBondEngine::new(
    discount_curve=term_structure_handle,
  )
  @bonds.set_bond_pricing_engine(bond, engine)
  let state = {
    helper_base,
    bond_: bond,
    term_structure_handle_: term_structure_handle,
    price_type_: price_type,
  }
  state.initialize_dates()
  state
}

///|
/// Copies the Bond subobject as in C++ Bond(*bond), sharing individual cash
/// flows while giving the helper its own instrument and cash-flow containers.
fn copy_bond_for_helper(
  bond : &@bonds.Bond,
) -> @bonds.BondBase raise @base.QlError {
  let source = @bonds.Bond::bond_base(bond)
  let copy = @bonds.BondBase::new(
    source.settlement_days_,
    source.calendar_,
    issue_date=source.issue_date_,
  )
  copy.notional_schedule_ = source.notional_schedule_.copy()
  copy.notionals_ = source.notionals_.copy()
  copy.cashflows_ = source.cashflows_.copy()
  copy.redemptions_ = source.redemptions_.copy()
  copy.maturity_date_ = source.maturity_date_
  let node = copy.instrument().node()
  node.register_with_observables(source.instrument().node())
  if @valuation.Instrument::pricing_engine(bond) is Some(engine) {
    let engine_node = @observe.Observable::node(engine)
    if !physical_equal(engine_node, @observe.Settings::node()) {
      ignore(node.unregister_with(engine_node))
    }
  }
  copy
}

///|
/// Calculates the quote every time because the handle does not observe the curve.
pub fn BondHelperBase::implied_quote(self : Self) -> Double raise @base.QlError {
  @base.ql_require(
    self.helper_base.term_structure_ is Some(_),
    "term structure not set",
  )
  let bond = self.bond_
  @base.ql_wrap(() => {
    @valuation.Instrument::recalculate(bond)
    match self.price_type_ {
      @bonds.Clean => bond.clean_price()
      @bonds.Dirty => bond.dirty_price()
    }
  })
}

///|
/// Links the pricing engine to the curve without observing curve changes.
pub fn BondHelperBase::set_term_structure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  // QuantLib relinks the engine before the bootstrap base validates the curve.
  self.term_structure_handle_.link_to(
    term_structure,
    register_as_observer=false,
  )
  @termstructures.BootstrapHelper::set_term_structure(
    BootstrapHelperState::{ state: self.helper_base, },
    parent_term_structure(term_structure),
  )
}

///|
/// Gives derived helpers access to the shared BondHelper implementation.
pub(open) trait BondHelperBehavior: @termstructures.BootstrapHelper {
  fn bond_helper_base(Self) -> BondHelperBase
}

///|
/// Bond helper for yield curve bootstrapping.
pub struct BondHelper {
  priv state : BondHelperBase
  priv relative_base : @termstructures.RelativeDateBootstrapHelperBase
}

///|
pub fn BondHelper::new(
  price : @observe.Handle[&@quotes.Quote],
  bond : &@bonds.Bond,
  price_type~ : @bonds.BondPriceType = @bonds.Clean,
) -> Self raise @base.QlError {
  let state = BondHelperBase::new(price, bond, price_type~)
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    state.helper_base,
    fn() raise @base.QlError { state.initialize_dates() },
  )
  { state, relative_base, }
}

///|
pub fn BondHelper::bond(self : Self) -> &@bonds.Bond {
  self.state.bond_
}

///|
pub fn BondHelper::priceType(self : Self) -> @bonds.BondPriceType {
  self.state.price_type_
}

///|
pub fn BondHelper::impliedQuote(self : Self) -> Double raise @base.QlError {
  self.state.implied_quote()
}

///|
pub fn BondHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  self.state.set_term_structure(term_structure)
}

///|
/// The C++ visitor cross-cast is represented by a typed callback (K0001).
pub fn BondHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl BondHelperBehavior for BondHelper with fn bond_helper_base(self) {
  self.state
}

///|
pub impl @observe.Observable for BondHelper with fn node(self) {
  self.state.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for BondHelper with fn base(self) {
  self.state.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for BondHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for BondHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = match term_structure {
    Some(_) => Some(yield_term_structure_from(term_structure))
    None => None
  }
  self.setTermStructure(curve)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for BondHelper with fn relative_date_base(
  self,
) {
  self.relative_base
}

///|
/// Yield curve helper that constructs a fixed-rate bond from its terms.
pub struct FixedRateBondHelper {
  priv helper : BondHelper
}

///|
pub fn FixedRateBondHelper::new(
  price : @observe.Handle[&@quotes.Quote],
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  coupons : Array[Double],
  day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  payment_calendar? : @time.Calendar,
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  price_type~ : @bonds.BondPriceType = @bonds.Clean,
) -> Self raise @base.QlError {
  let bond = @bonds.FixedRateBond::new(
    settlement_days,
    face_amount,
    schedule,
    coupons,
    day_counter,
    payment_convention~,
    redemption~,
    issue_date~,
    payment_calendar?,
    ex_coupon_period~,
    ex_coupon_calendar?,
    ex_coupon_convention~,
    ex_coupon_end_of_month~,
  )
  { helper: BondHelper::new(price, bond, price_type~), }
}

///|
pub fn FixedRateBondHelper::bond(self : Self) -> &@bonds.Bond {
  self.helper.bond()
}

///|
pub fn FixedRateBondHelper::priceType(self : Self) -> @bonds.BondPriceType {
  self.helper.priceType()
}

///|
pub fn FixedRateBondHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  self.helper.impliedQuote()
}

///|
pub fn FixedRateBondHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  self.helper.setTermStructure(term_structure)
}

///|
/// The C++ visitor cross-cast is represented by a typed callback (K0001).
pub fn FixedRateBondHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl BondHelperBehavior for FixedRateBondHelper with fn bond_helper_base(
  self,
) {
  self.helper.state
}

///|
pub impl @observe.Observable for FixedRateBondHelper with fn node(self) {
  @observe.Observable::node(self.helper)
}

///|
pub impl @termstructures.BootstrapHelper for FixedRateBondHelper with fn base(
  self,
) {
  @termstructures.BootstrapHelper::base(self.helper)
}

///|
pub impl @termstructures.BootstrapHelper for FixedRateBondHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for FixedRateBondHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  @termstructures.BootstrapHelper::set_term_structure(
    self.helper,
    term_structure,
  )
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for FixedRateBondHelper with fn relative_date_base(
  self,
) {
  @termstructures.RelativeDateBootstrapHelper::relative_date_base(self.helper)
}

///|
/// Yield curve helper that constructs an inflation-linked CPI bond.
pub struct CPIBondHelper {
  priv helper : BondHelper
}

///|
/// The optional growth_only parameter maps the deprecated C++ overload.
/// The current overload uses the default value false.
pub fn CPIBondHelper::new(
  price : @observe.Handle[&@quotes.Quote],
  settlement_days : Int32,
  face_amount : Double,
  base_cpi : Double,
  observation_lag : @time.Period,
  cpi_index : @inflation.ZeroInflationIndex,
  observation_interpolation : @inflation.InterpolationType,
  schedule : @schedules.Schedule,
  fixed_rate : Array[Double],
  accrual_day_counter : @time.DayCounter,
  growth_only~ : Bool = false,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  issue_date~ : @time.Date = @base.null(),
  payment_calendar? : @time.Calendar,
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  price_type~ : @bonds.BondPriceType = @bonds.Clean,
) -> Self raise @base.QlError {
  let bond = @bonds.CPIBond::new(
    settlement_days,
    face_amount,
    base_cpi,
    observation_lag,
    cpi_index,
    observation_interpolation,
    schedule,
    fixed_rate,
    accrual_day_counter,
    growth_only~,
    payment_convention~,
    issue_date~,
    payment_calendar?,
    ex_coupon_period~,
    ex_coupon_calendar?,
    ex_coupon_convention~,
    ex_coupon_end_of_month~,
  )
  { helper: BondHelper::new(price, bond, price_type~), }
}

///|
pub fn CPIBondHelper::bond(self : Self) -> &@bonds.Bond {
  self.helper.bond()
}

///|
pub fn CPIBondHelper::priceType(self : Self) -> @bonds.BondPriceType {
  self.helper.priceType()
}

///|
pub fn CPIBondHelper::impliedQuote(self : Self) -> Double raise @base.QlError {
  self.helper.impliedQuote()
}

///|
pub fn CPIBondHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  self.helper.setTermStructure(term_structure)
}

///|
/// The C++ visitor cross-cast is represented by a typed callback (K0001).
pub fn CPIBondHelper::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl BondHelperBehavior for CPIBondHelper with fn bond_helper_base(self) {
  self.helper.state
}

///|
pub impl @observe.Observable for CPIBondHelper with fn node(self) {
  @observe.Observable::node(self.helper)
}

///|
pub impl @termstructures.BootstrapHelper for CPIBondHelper with fn base(self) {
  @termstructures.BootstrapHelper::base(self.helper)
}

///|
pub impl @termstructures.BootstrapHelper for CPIBondHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for CPIBondHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  @termstructures.BootstrapHelper::set_term_structure(
    self.helper,
    term_structure,
  )
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for CPIBondHelper with fn relative_date_base(
  self,
) {
  @termstructures.RelativeDateBootstrapHelper::relative_date_base(self.helper)
}
