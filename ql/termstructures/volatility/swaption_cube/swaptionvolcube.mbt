// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolcube.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolcube.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2006 Katiuscia Manzoni

///|
/// Shared state for concrete swaption-volatility cubes. Members corresponding
/// to protected C++ state are public for implementations in downstream packages.
pub struct SwaptionVolatilityCubeBase {
  discrete_ : @swaption.SwaptionVolatilityDiscreteBase
  atm_vol_ : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  day_counter_fallback_ : @time.DayCounter
  calendar_fallback_ : @time.Calendar
  max_date_fallback_ : @time.Date
  max_swap_tenor_fallback_ : @time.Period
  volatility_type_fallback_ : @volatility.VolatilityType
  n_strikes_ : Int32
  strike_spreads_ : Array[Double]
  mut local_strikes_ : Array[Double]
  mut local_smile_ : Array[Double]
  vol_spreads_ : Array[Array[@observe.Handle[&@quotes.Quote]]]
  swap_index_base_ : &@coupons_swaps.SwapIndex
  short_swap_index_base_ : &@coupons_swaps.SwapIndex
  vega_weighted_smile_fit_ : Bool
}

///|
/// Abstract swaption-volatility cube. Concrete cubes supply smile sections.
pub(open) trait SwaptionVolatilityCube: @swaption.SwaptionVolatilityDiscrete {
  fn cube_base(Self) -> SwaptionVolatilityCubeBase
  /// The C++ virtual method is protected and defaults to two strikes.
  fn required_number_of_strikes(Self) -> Int32 = _
  fn atm_strike(Self, @time.Date, @time.Period) -> Double raise @base.QlError = _
  fn atm_strike_from_tenors(Self, @time.Period, @time.Period) -> Double raise @base.QlError = _
  fn atm_vol(Self) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] = _
  fn strike_spreads(Self) -> Array[Double] = _
  fn vol_spreads(Self) -> Array[Array[@observe.Handle[&@quotes.Quote]]] = _
  fn swap_index_base(Self) -> &@coupons_swaps.SwapIndex = _
  fn short_swap_index_base(Self) -> &@coupons_swaps.SwapIndex = _
  fn vega_weighted_smile_fit(Self) -> Bool = _
  /// Helper for LazyObjectBehavior::perform_calculations implementations.
  fn perform_cube_calculations(Self) -> Unit raise @base.QlError = _
  fn cube_volatility_time_length(Self, Double, Double, Double) -> Double raise @base.QlError = _
  fn cube_volatility_date_tenor(Self, @time.Date, @time.Period, Double) -> Double raise @base.QlError = _
  fn cube_shift_time_length(Self, Double, Double) -> Double raise @base.QlError = _
  fn cube_volatility_type(Self) -> @volatility.VolatilityType = _
}

///|
let swaption_volatility_cube_slot : Ref[&SwaptionVolatilityCube?] = Ref(None)

///|
pub fn publish_swaption_volatility_cube(cube : &SwaptionVolatilityCube) -> Unit {
  swaption_volatility_cube_slot.val = Some(cube)
}

///|
pub fn as_swaption_volatility_cube(
  structure : &@swaption.SwaptionVolatilityStructure,
) -> &SwaptionVolatilityCube? {
  swaption_volatility_cube_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = swaption_volatility_cube_slot.val
  swaption_volatility_cube_slot.val = None
  result
}

///|
impl SwaptionVolatilityCube with fn required_number_of_strikes(self) {
  SwaptionVolatilityCubeBase::required_number_of_strikes(
    SwaptionVolatilityCube::cube_base(self),
  )
}

///|
impl SwaptionVolatilityCube with fn atm_strike(self, option_date, swap_tenor) raise @base.QlError {
  SwaptionVolatilityCubeBase::atm_strike(
    SwaptionVolatilityCube::cube_base(self),
    option_date,
    swap_tenor,
  )
}

///|
impl SwaptionVolatilityCube with fn atm_strike_from_tenors(
  self,
  option_tenor,
  swap_tenor,
) raise @base.QlError {
  SwaptionVolatilityCubeBase::atm_strike_from_tenors(
    SwaptionVolatilityCube::cube_base(self),
    option_tenor,
    swap_tenor,
  )
}

///|
impl SwaptionVolatilityCube with fn atm_vol(self) {
  SwaptionVolatilityCube::cube_base(self).atm_vol_
}

///|
impl SwaptionVolatilityCube with fn strike_spreads(self) {
  SwaptionVolatilityCube::cube_base(self).strike_spreads_.copy()
}

///|
impl SwaptionVolatilityCube with fn vol_spreads(self) {
  SwaptionVolatilityCube::cube_base(self).vol_spreads_.map(row => row.copy())
}

///|
impl SwaptionVolatilityCube with fn swap_index_base(self) {
  SwaptionVolatilityCube::cube_base(self).swap_index_base_
}

///|
impl SwaptionVolatilityCube with fn short_swap_index_base(self) {
  SwaptionVolatilityCube::cube_base(self).short_swap_index_base_
}

///|
impl SwaptionVolatilityCube with fn vega_weighted_smile_fit(self) {
  SwaptionVolatilityCube::cube_base(self).vega_weighted_smile_fit_
}

///|
impl SwaptionVolatilityCube with fn perform_cube_calculations(self) raise @base.QlError {
  SwaptionVolatilityCubeBase::perform_calculations(
    SwaptionVolatilityCube::cube_base(self),
    SwaptionVolatilityCube::required_number_of_strikes(self),
  )
}

///|
/// Implements SwaptionVolatilityStructure::volatility_impl for a concrete cube.
impl SwaptionVolatilityCube with fn cube_volatility_time_length(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  let smile = @swaption.SwaptionVolatilityStructure::smile_section_time_length(
    self, option_time, swap_length,
  )
  @volatility.SmileSection::volatility(smile, strike)
}

///|
/// Implements SwaptionVolatilityStructure::volatility_impl for a concrete cube.
impl SwaptionVolatilityCube with fn cube_volatility_date_tenor(
  self,
  option_date,
  swap_tenor,
  strike,
) raise @base.QlError {
  let smile = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
    self, option_date, swap_tenor,
  )
  @volatility.SmileSection::volatility(smile, strike)
}

///|
/// Implements SwaptionVolatilityStructure::shift_impl for a concrete cube.
impl SwaptionVolatilityCube with fn cube_shift_time_length(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::shift_time_length(
    SwaptionVolatilityCube::atm_vol(self).get(),
    option_time,
    swap_length,
  )
}

///|
impl SwaptionVolatilityCube with fn cube_volatility_type(self) {
  SwaptionVolatilityCubeBase::volatility_type(
    SwaptionVolatilityCube::cube_base(self),
  )
}

///|
/// Builds the shared discrete grid and cube state from the ATM surface.
pub fn SwaptionVolatilityCubeBase::new(
  atm_vol : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  strike_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  swap_index_base : &@coupons_swaps.SwapIndex,
  short_swap_index_base : &@coupons_swaps.SwapIndex,
  vega_weighted_smile_fit : Bool,
) -> SwaptionVolatilityCubeBase raise @base.QlError {
  @base.ql_require(!atm_vol.empty(), "atm vol handle not linked to anything")
  for i in 1..<strike_spreads.length() {
    @base.ql_require(
      strike_spreads[i - 1] < strike_spreads[i],
      "non increasing strike spreads",
    )
  }
  @base.ql_require(!vol_spreads.is_empty(), "empty vol spreads matrix")
  @base.ql_require(
    option_tenors.length() * swap_tenors.length() == vol_spreads.length(),
    "mismatch between number of option tenors * swap tenors and number of rows",
  )
  for row in vol_spreads {
    @base.ql_require(
      strike_spreads.length() == row.length(),
      "mismatch between number of strikes and number of columns",
    )
  }
  let atm = atm_vol.get()
  let day_counter = @curvebase.TermStructure::day_counter(atm)
  let calendar = @curvebase.TermStructure::calendar(atm)
  let max_date = @curvebase.TermStructure::max_date(atm)
  let max_swap_tenor = @swaption.SwaptionVolatilityStructure::max_swap_tenor(
    atm,
  )
  let volatility_type = @swaption.SwaptionVolatilityStructure::volatility_type(
    atm,
  )
  let discrete = @swaption.SwaptionVolatilityDiscreteBase::with_settlement_days(
    option_tenors,
    swap_tenors,
    0,
    calendar,
    @volatility.VolatilityTermStructure::business_day_convention(atm),
    day_counter,
  )
  @curvebase.TermStructure::enable_extrapolation(atm)
  let node = @observe.Observable::node(discrete)
  node.register_with(@observe.Observable::node(atm_vol))
  node.register_with(@observe.Observable::node(swap_index_base))
  node.register_with(@observe.Observable::node(short_swap_index_base))
  @base.ql_require(
    @time.Period::less_equal(
      @indexes.InterestRateIndex::tenor(short_swap_index_base),
      @indexes.InterestRateIndex::tenor(swap_index_base),
    ),
    "short index tenor is not less or equal than index tenor",
  )
  for row in vol_spreads {
    for quote in row {
      node.register_with(@observe.Observable::node(quote))
    }
  }
  {
    discrete_: discrete,
    atm_vol_: atm_vol,
    day_counter_fallback_: day_counter,
    calendar_fallback_: calendar,
    max_date_fallback_: max_date,
    max_swap_tenor_fallback_: max_swap_tenor,
    volatility_type_fallback_: volatility_type,
    n_strikes_: strike_spreads.length(),
    strike_spreads_: strike_spreads.copy(),
    local_strikes_: Array::make(strike_spreads.length(), 0.0),
    local_smile_: Array::make(strike_spreads.length(), 0.0),
    vol_spreads_: vol_spreads.map(row => row.copy()),
    swap_index_base_: swap_index_base,
    short_swap_index_base_: short_swap_index_base,
    vega_weighted_smile_fit_: vega_weighted_smile_fit,
  }
}

///|
/// C++ protected spread registration hook. Spread handles are observed in
/// option-tenor-major, swap-tenor-minor order.
pub fn SwaptionVolatilityCubeBase::register_with_volatility_spread(
  self : SwaptionVolatilityCubeBase,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self.discrete_)
  for row in self.vol_spreads_ {
    for quote in row {
      node.register_with(@observe.Observable::node(quote))
    }
  }
}

///|
/// C++ protected helper for the minimum number of smile strikes.
pub fn SwaptionVolatilityCubeBase::required_number_of_strikes(
  _self : SwaptionVolatilityCubeBase,
) -> Int32 {
  2
}

///|
pub fn SwaptionVolatilityCubeBase::atm_strike(
  self : SwaptionVolatilityCubeBase,
  option_date : @time.Date,
  swap_tenor : @time.Period,
) -> Double raise @base.QlError {
  let short_index = @indexes.InterestRateIndex::tenor(
    self.short_swap_index_base_,
  )
  let source = if swap_tenor.greater_than(short_index) {
    self.swap_index_base_
  } else {
    self.short_swap_index_base_
  }
  let ibor = match @coupons_swaps.SwapIndex::iborIndex(source) {
    Some(index) => index
    None => @base.ql_fail("swap index has no ibor index")
  }
  let family_name = @indexes.InterestRateIndex::family_name(source)
  let fixing_days = @indexes.InterestRateIndex::fixing_days(source)
  let currency = @indexes.InterestRateIndex::currency(source)
  let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(source)
  let fixed_tenor = @coupons_swaps.SwapIndex::fixedLegTenor(source)
  let fixed_convention = @coupons_swaps.SwapIndex::fixedLegConvention(source)
  let day_counter = @indexes.InterestRateIndex::day_counter(source)
  let index = if @coupons_swaps.SwapIndex::exogenousDiscount(source) {
    @coupons_swaps.SwapIndexBase::new(
      family_name,
      swap_tenor,
      fixing_days,
      currency,
      fixing_calendar,
      fixed_tenor,
      fixed_convention,
      day_counter,
      ibor,
      discounting=@coupons_swaps.SwapIndex::discountingTermStructure(source),
    )
  } else {
    @coupons_swaps.SwapIndexBase::new(
      family_name, swap_tenor, fixing_days, currency, fixing_calendar, fixed_tenor,
      fixed_convention, day_counter, ibor,
    )
  }
  @indexes.InterestRateIndex::fixing(index, option_date)
}

///|
pub fn SwaptionVolatilityCubeBase::atm_strike_from_tenors(
  self : SwaptionVolatilityCubeBase,
  option_tenor : @time.Period,
  swap_tenor : @time.Period,
) -> Double raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self.atm_vol_.get(),
    option_tenor,
  )
  self.atm_strike(option_date, swap_tenor)
}

///|
pub fn SwaptionVolatilityCubeBase::perform_calculations(
  self : SwaptionVolatilityCubeBase,
  required_strikes : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.n_strikes_ >= required_strikes,
    "too few strikes ({self.n_strikes_}) required are at least {required_strikes}",
  )
  self.discrete_.refresh_grid()
}

///|
pub fn SwaptionVolatilityCubeBase::day_counter(
  self : SwaptionVolatilityCubeBase,
) -> @time.DayCounter {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback_
  }
}

///|
/// Checked ATM-surface accessor. The infallible counterpart follows K0054.
pub fn SwaptionVolatilityCubeBase::day_counter_checked(
  self : SwaptionVolatilityCubeBase,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::calendar(
  self : SwaptionVolatilityCubeBase,
) -> @time.Calendar {
  self.calendar_checked() catch {
    _ => self.calendar_fallback_
  }
}

///|
/// Checked ATM-surface accessor. The infallible counterpart follows K0054.
pub fn SwaptionVolatilityCubeBase::calendar_checked(
  self : SwaptionVolatilityCubeBase,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::max_date(
  self : SwaptionVolatilityCubeBase,
) -> @time.Date {
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
/// Checked ATM-surface accessor. The infallible counterpart follows K0054.
pub fn SwaptionVolatilityCubeBase::max_date_checked(
  self : SwaptionVolatilityCubeBase,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::max_time(
  self : SwaptionVolatilityCubeBase,
) -> Double raise @base.QlError {
  @curvebase.TermStructure::max_time(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::reference_date(
  self : SwaptionVolatilityCubeBase,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::settlement_days(
  self : SwaptionVolatilityCubeBase,
) -> Int32 raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::min_strike(
  _self : SwaptionVolatilityCubeBase,
) -> Double {
  -@base.QL_MAX_REAL
}

///|
pub fn SwaptionVolatilityCubeBase::max_strike(
  _self : SwaptionVolatilityCubeBase,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn SwaptionVolatilityCubeBase::max_swap_tenor(
  self : SwaptionVolatilityCubeBase,
) -> @time.Period {
  self.max_swap_tenor_checked() catch {
    _ => self.max_swap_tenor_fallback_
  }
}

///|
/// Checked ATM-surface accessor. The infallible counterpart follows K0054.
pub fn SwaptionVolatilityCubeBase::max_swap_tenor_checked(
  self : SwaptionVolatilityCubeBase,
) -> @time.Period raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::max_swap_tenor(self.atm_vol_.get())
}

///|
pub fn SwaptionVolatilityCubeBase::volatility_type(
  self : SwaptionVolatilityCubeBase,
) -> @volatility.VolatilityType {
  self.volatility_type_checked() catch {
    _ => self.volatility_type_fallback_
  }
}

///|
/// Checked ATM-surface accessor. The infallible counterpart follows K0054.
pub fn SwaptionVolatilityCubeBase::volatility_type_checked(
  self : SwaptionVolatilityCubeBase,
) -> @volatility.VolatilityType raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::volatility_type(self.atm_vol_.get())
}
