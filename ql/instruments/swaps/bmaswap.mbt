// Ported from QuantLib v1.44 ql/instruments/bmaswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/bmaswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Roland Lichters
// Copyright (C) 2007 StatPro Italia srl

///|
/// Swap paying Libor against BMA coupons.
pub struct BMASwap {
  priv base : @swap.SwapBase
  priv type_ : @swap.SwapType
  priv nominal_ : Double
  priv libor_fraction_ : Double
  priv libor_spread_ : Double
}

///|
/// The type refers to the BMA leg, as in QuantLib's constructor.
pub fn BMASwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  libor_schedule : @schedules.Schedule,
  libor_fraction : Double,
  libor_spread : Double,
  libor_index : @indexes.IborIndex,
  libor_day_count : @time.DayCounter,
  bma_schedule : @schedules.Schedule,
  bma_index : @indexes.BMAIndex,
  bma_day_count : @time.DayCounter,
) -> Self raise @base.QlError {
  let libor_convention = libor_schedule.business_day_convention()
  let libor_leg = @coupons_swaps.IborLeg::new(libor_schedule, libor_index)
    .with_notional(nominal)
    .with_payment_day_counter(libor_day_count)
    .with_payment_adjustment(libor_convention)
    .with_fixing_days(@indexes.InterestRateIndex::fixing_days(libor_index))
    .with_gearing(libor_fraction)
    .with_spread(libor_spread)
    .build()
  let bma_convention = bma_schedule.business_day_convention()
  let bma_leg = @pricers.AverageBMALeg::new(bma_schedule, bma_index)
    .withNotionals(nominal)
    .withPaymentDayCounter(bma_day_count)
    .withPaymentAdjustment(bma_convention)
    .build()
  let payer = match type_ {
    @swap.Payer => [false, true]
    @swap.Receiver => [true, false]
  }
  {
    base: @swap.SwapBase::with_legs([libor_leg, bma_leg], payer),
    type_,
    nominal_: nominal,
    libor_fraction_: libor_fraction,
    libor_spread_: libor_spread,
  }
}

///|
pub fn BMASwap::liborFraction(self : Self) -> Double {
  self.libor_fraction_
}

///|
pub fn BMASwap::liborSpread(self : Self) -> Double {
  self.libor_spread_
}

///|
pub fn BMASwap::nominal(self : Self) -> Double {
  self.nominal_
}

///|
pub fn BMASwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn BMASwap::liborLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.legs[0].copy()
}

///|
pub fn BMASwap::bmaLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.legs[1].copy()
}

///|
pub fn BMASwap::liborLegBPS(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_bps[0])
}

///|
pub fn BMASwap::liborLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_npv[0])
}

///|
pub fn BMASwap::fairLiborFraction(self : Self) -> Double raise @base.QlError {
  let basis_point = 1.0e-4
  let spread_npv = self.libor_spread_ / basis_point * self.liborLegBPS()
  let pure_libor_npv = self.liborLegNPV() - spread_npv
  @base.ql_require(
    pure_libor_npv != 0.0,
    "result not available (null libor NPV)",
  )
  -self.libor_fraction_ * (self.bmaLegNPV() + spread_npv) / pure_libor_npv
}

///|
pub fn BMASwap::fairLiborSpread(self : Self) -> Double raise @base.QlError {
  let basis_point = 1.0e-4
  let npv = @base.ql_wrap(fn() raise { @valuation.Instrument::npv(self) })
  self.libor_spread_ - npv / (self.liborLegBPS() / basis_point)
}

///|
pub fn BMASwap::bmaLegBPS(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_bps[1])
}

///|
pub fn BMASwap::bmaLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_npv[1])
}

///|
pub impl @observe.Observable for BMASwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for BMASwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for BMASwap with fn is_expired(self) raise {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for BMASwap with fn setup_expired(self) {
  self.base.setup_expired()
}

///|
pub impl @valuation.Instrument for BMASwap with fn deep_update(self) {
  self.base.deep_update(self)
}

///|
pub impl @swap.Swap for BMASwap with fn swap_base(self) {
  self.base
}

///|
pub impl @swap.Swap for BMASwap with fn start_date(self) raise {
  @swap.Swap::start_date(self.base)
}

///|
pub impl @swap.Swap for BMASwap with fn maturity_date(self) raise {
  @swap.Swap::maturity_date(self.base)
}

///|
pub impl @swap.Swap for BMASwap with fn setup_arguments(self, arguments) {
  @swap.Swap::setup_arguments(self.base, arguments)
}

///|
pub impl @swap.Swap for BMASwap with fn fetch_results(self, results) raise {
  @swap.Swap::fetch_results(self.base, results)
}
