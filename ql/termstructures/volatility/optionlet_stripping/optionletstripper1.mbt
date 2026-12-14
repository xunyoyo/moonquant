// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper1.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper1.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Katiuscia Manzoni
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2015 Michael von den Driesch
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// First-stage cap/floor volatility stripper.
pub struct OptionletStripper1 {
  priv state : OptionletStripperBase
  priv cap_floor_prices : @linear_algebra.Matrix
  priv optionlet_prices : @linear_algebra.Matrix
  priv cap_floor_volatilities : @linear_algebra.Matrix
  priv optionlet_std_devs : @linear_algebra.Matrix
  priv caplet_vols : @linear_algebra.Matrix
  priv floating_switch_strike : Bool
  priv mut switch_strike : Double
  priv accuracy : Double
  priv max_iterations : @base.Natural
  priv dont_throw : Bool
}

///|
pub fn OptionletStripper1::new(
  term_vol_surface : @capfloor_vol.CapFloorTermVolSurface,
  ibor_index : @indexes.IborIndex,
  switch_strike~ : Double = @base.null(),
  accuracy~ : Double = 1.0e-6,
  max_iterations~ : @base.Natural = 100U,
  discount? : @observe.Handle[&@yield.YieldTermStructure],
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
  dont_throw~ : Bool = false,
  optionlet_frequency? : @time.Period,
  payment_lag~ : @base.Natural = 0U,
) -> Self raise @base.QlError {
  let state = OptionletStripperBase::new(
    term_vol_surface,
    ibor_index,
    discount?,
    volatility_type~,
    displacement~,
    optionlet_frequency?,
    payment_lag~,
  )
  let rows = state.n_optionlet_tenors
  let columns = state.n_strikes
  {
    state,
    cap_floor_prices: @linear_algebra.Matrix::new(rows, columns),
    optionlet_prices: @linear_algebra.Matrix::new(rows, columns),
    cap_floor_volatilities: @linear_algebra.Matrix::new(rows, columns),
    optionlet_std_devs: @linear_algebra.Matrix::new(rows, columns, fill=0.14),
    // QuantLib v1.44 leaves capletVols_ unwritten. Matrix::new zero-initializes it.
    caplet_vols: @linear_algebra.Matrix::new(rows, columns),
    floating_switch_strike: @base.is_null(switch_strike),
    switch_strike,
    accuracy,
    max_iterations,
    dont_throw,
  }
}

///|
/// Matrix accessors return copies because QuantLib returns const references (K0033).
pub fn OptionletStripper1::capFloorPrices(
  self : Self,
) -> @linear_algebra.Matrix raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.cap_floor_prices.copy()
}

///|
pub fn OptionletStripper1::capletVols(
  self : Self,
) -> @linear_algebra.Matrix raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.caplet_vols.copy()
}

///|
pub fn OptionletStripper1::capFloorVolatilities(
  self : Self,
) -> @linear_algebra.Matrix raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.cap_floor_volatilities.copy()
}

///|
pub fn OptionletStripper1::optionletPrices(
  self : Self,
) -> @linear_algebra.Matrix raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.optionlet_prices.copy()
}

///|
pub fn OptionletStripper1::switchStrike(self : Self) -> Double raise {
  if self.floating_switch_strike {
    @observe.LazyObjectBehavior::calculate(self)
  }
  self.switch_strike
}

///|
pub fn OptionletStripper1::performCalculations(
  self : Self,
) -> Unit raise @base.QlError {
  let surface = self.state.term_vol_surface
  let reference_date = @curvebase.TermStructure::reference_date(surface)
  let day_counter = @curvebase.TermStructure::day_counter(surface)
  let is_overnight = self.state.is_overnight_index()
  let lengths = self.state.cap_floor_lengths
  let full_overnight_leg = if is_overnight {
    self.state.make_cap_floor_leg(lengths[lengths.length() - 1])
  } else {
    []
  }
  let make_instrument = fn(
    i : Int32,
    strike : Double,
    cap_floor_type : @capfloor_engine.CapFloorType,
    engine : &@capfloor_engine.CapFloorEngine,
  ) raise @base.QlError {
    let leg = if is_overnight {
      @base.ql_require(
        i < full_overnight_leg.length(),
        "optionlet index out of range",
      )
      full_overnight_leg[:i + 1].to_owned()
    } else {
      self.state.make_cap_floor_leg(lengths[i])
    }
    let instrument = @capfloor_engine.CapFloor::with_strikes(
      cap_floor_type,
      leg,
      [strike],
    )
    instrument.set_pricing_engine(engine)
    instrument
  }
  let forwarding = self.state.ibor_index.ibor_base().term_structure_
  let dummy_engine : &@capfloor_engine.CapFloorEngine = @capfloor_engine.BlackCapFloorEngine::with_volatility(
    forwarding,
    0.20,
    day_counter~,
  )
  for i = 0; i < self.state.n_optionlet_tenors; i = i + 1 {
    let dummy = make_instrument(i, 0.04, Cap, dummy_engine)
    guard dummy.lastFloatingRateCoupon() is Some(coupon) else {
      @base.ql_fail("cap/floor has no last floating-rate coupon")
    }
    self.state.optionlet_dates[i] = @coupons.FloatingRateCoupon::fixingDate(
      coupon,
    )
    self.state.optionlet_payment_dates[i] = @observe.Event::date(coupon)
    self.state.optionlet_accrual_periods[i] = @cashflows.Coupon::accrual_period(
      coupon,
    )
    self.state.optionlet_times[i] = day_counter.year_fraction(
      reference_date,
      self.state.optionlet_dates[i],
    )
    self.state.atm_optionlet_rates[i] = if is_overnight {
      @coupons.FloatingRateCoupon::adjustedFixing(coupon)
    } else {
      @coupons.FloatingRateCoupon::indexFixing(coupon)
    }
  }
  if self.floating_switch_strike {
    let mut sum = 0.0
    for i = 0; i < self.state.n_optionlet_tenors; i = i + 1 {
      sum += self.state.atm_optionlet_rates[i]
    }
    self.switch_strike = sum / self.state.n_optionlet_tenors.to_double()
  }
  let discount_curve = if self.state.discount.empty() {
    forwarding
  } else {
    self.state.discount
  }
  let strikes = surface.strikes()
  let volatility_quote = @quotes.SimpleQuote::new(None)
  let quote : &@quotes.Quote = volatility_quote
  let quote_handle = @quotes.quote_handle(quote)
  let engine = self.state.make_cap_floor_pricing_engine_with_quote(
    discount_curve, quote_handle,
  )
  for j = 0; j < self.state.n_strikes; j = j + 1 {
    let strike = strikes[j]
    let is_floor = strike < self.switch_strike
    let cap_floor_type = if is_floor {
      @capfloor_engine.Floor
    } else {
      @capfloor_engine.Cap
    }
    let option_type = if is_floor { @valuation.Put } else { @valuation.Call }
    let mut previous_price = 0.0
    for i = 0; i < self.state.n_optionlet_tenors; i = i + 1 {
      let cap_floor_volatility = @capfloor_vol.CapFloorTermVolatilityStructure::volatility_period(
        surface,
        lengths[i],
        strike,
        extrapolate=true,
      )
      self.cap_floor_volatilities.set((i, j), cap_floor_volatility)
      volatility_quote.set_value(cap_floor_volatility)
      let instrument = make_instrument(i, strike, cap_floor_type, engine)
      // The generic instrument error is narrowed at the QlError boundary (K0057).
      let price = @base.ql_wrap(() => @valuation.Instrument::npv(instrument))
      self.cap_floor_prices.set((i, j), price)
      let optionlet_price = price - previous_price
      self.optionlet_prices.set((i, j), optionlet_price)
      previous_price = price
      let discount_factor = @yield.YieldTermStructure::discount(
        discount_curve.get(),
        self.state.optionlet_payment_dates[i],
      )
      let annuity = self.state.optionlet_accrual_periods[i] * discount_factor
      let time = self.state.optionlet_times[i]
      let atm = self.state.atm_optionlet_rates[i]
      let std_dev = try {
        match self.state.volatility_type {
          ShiftedLognormal =>
            @formulas.black_formula_implied_std_dev(
              option_type,
              strike,
              atm,
              optionlet_price,
              discount=annuity,
              displacement=self.state.displacement,
              guess=self.optionlet_std_devs.at((i, j)),
              accuracy=self.accuracy,
              max_iterations=self.max_iterations,
            )
          Normal =>
            time.sqrt() *
            @formulas.bachelier_black_formula_implied_vol(
              option_type,
              strike,
              atm,
              time,
              optionlet_price,
              discount=annuity,
            )
        }
      } catch {
        error =>
          if self.dont_throw {
            0.0
          } else {
            let reason = match error {
              @base.QlError::_ as ql_error => ql_error.message()
              _ => error.to_string()
            }
            @base.ql_fail(
              "could not bootstrap optionlet:\n type:    \{option_type}\n strike:  \{@base.rate(strike)}\n atm:     \{@base.rate(atm)}\n price:   \{optionlet_price}\n annuity: \{annuity}\n expiry:  \{@time.long_date(self.state.optionlet_dates[i])}\n error:   \{reason}",
            )
          }
      }
      self.optionlet_std_devs.set((i, j), std_dev)
      self.state.optionlet_volatilities[i][j] = std_dev / time.sqrt()
    }
  }
}

///|
pub impl OptionletStripper for OptionletStripper1 with fn optionlet_stripper_base(
  self,
) {
  self.state
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn stripped_optionlet_base(
  self,
) {
  self.state.stripped_optionlet_base
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn as_optionlet_stripper(
  self,
) {
  let stripper : &OptionletStripper = self
  Some(stripper)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn checked_optionlet_strikes(
  self,
  index,
) {
  OptionletStripper::optionlet_strikes_checked(self, index)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn optionlet_volatilities(
  self,
  index,
) {
  OptionletStripper::optionlet_volatilities_base(self, index)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn optionlet_fixing_dates(
  self,
) {
  OptionletStripper::optionlet_fixing_dates_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn optionlet_fixing_times(
  self,
) {
  OptionletStripper::optionlet_fixing_times_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn optionlet_maturities(
  self,
) {
  OptionletStripper::optionlet_maturities_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn atm_optionlet_rates(
  self,
) {
  OptionletStripper::atm_optionlet_rates_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn day_counter(self) {
  OptionletStripper::day_counter_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn calendar(self) {
  OptionletStripper::calendar_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn checked_settlement_days(
  self,
) {
  OptionletStripper::settlement_days_checked(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn business_day_convention(
  self,
) {
  OptionletStripper::business_day_convention_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn volatility_type(
  self,
) {
  OptionletStripper::volatility_type_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper1 with fn displacement(self) {
  OptionletStripper::displacement_base(self)
}

///|
pub impl @observe.Observable for OptionletStripper1 with fn node(self) {
  self.state.stripped_optionlet_base.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for OptionletStripper1 with fn base(self) {
  self.state.stripped_optionlet_base.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for OptionletStripper1 with fn perform_calculations(
  self,
) {
  self.performCalculations()
}
