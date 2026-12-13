// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/interpolatedswaptionvolatilitycube.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/interpolatedswaptionvolatilitycube.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2023 Ignacio Anguita

///|
/// Bilinearly interpolated swaption cube with one surface per strike spread.
pub struct InterpolatedSwaptionVolatilityCube {
  cube_ : SwaptionVolatilityCubeBase
  vol_spreads_interpolator_ : Array[@interpolations.Interpolation2D]
  vol_spreads_matrix_ : Array[@linear_algebra.Matrix]
}

///|
pub fn InterpolatedSwaptionVolatilityCube::new(
  atm_vol_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  strike_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  swap_index_base : &@coupons_swaps.SwapIndex,
  short_swap_index_base : &@coupons_swaps.SwapIndex,
  vega_weighted_smile_fit : Bool,
) -> InterpolatedSwaptionVolatilityCube raise @base.QlError {
  let cube = SwaptionVolatilityCubeBase::new(
    atm_vol_structure, option_tenors, swap_tenors, strike_spreads, vol_spreads, swap_index_base,
    short_swap_index_base, vega_weighted_smile_fit,
  )
  let strike_count = strike_spreads.length()
  let matrices = Array(capacity=strike_count)
  for _ in 0..<strike_count {
    matrices.push(
      @linear_algebra.Matrix::new(option_tenors.length(), swap_tenors.length()),
    )
  }
  let interpolators = Array::make(
    strike_count,
    @interpolations.Interpolation2D::new(),
  )
  {
    cube_: cube,
    vol_spreads_interpolator_: interpolators,
    vol_spreads_matrix_: matrices,
  }
}

///|
/// Rebuilds strike-layer data and interpolators from the current quote values.
pub fn InterpolatedSwaptionVolatilityCube::perform_calculations(
  self : InterpolatedSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  SwaptionVolatilityCubeBase::perform_calculations(self.cube_, 2)
  let quotes = SwaptionVolatilityCube::vol_spreads(self)
  let strike_count = self.cube_.n_strikes_
  let option_count = @swaption.SwaptionVolatilityDiscrete::option_tenors(self).length()
  let swap_count = @swaption.SwaptionVolatilityDiscrete::swap_tenors(self).length()
  for strike_index in 0..<strike_count {
    let matrix = self.vol_spreads_matrix_[strike_index]
    for option_index in 0..<option_count {
      for swap_index in 0..<swap_count {
        matrix.set(
          (option_index, swap_index),
          @quotes.Quote::value(
            quotes[option_index * swap_count + swap_index][strike_index].get(),
          ),
        )
      }
    }
  }
  let swap_lengths = @swaption.SwaptionVolatilityDiscrete::swap_lengths(self)
  let option_times = @swaption.SwaptionVolatilityDiscrete::option_times(self)
  for strike_index in 0..<strike_count {
    let interpolation = @interpolations.BilinearInterpolation::new(
      swap_lengths,
      option_times,
      self.vol_spreads_matrix_[strike_index],
    )
    interpolation.enable_extrapolation()
    self.vol_spreads_interpolator_[strike_index] = interpolation
  }
}

///|
/// Returns a copy of the matrix for one strike-spread layer, following K0033.
pub fn InterpolatedSwaptionVolatilityCube::vol_spreads_at(
  self : InterpolatedSwaptionVolatilityCube,
  strike_index : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  @base.ql_require(
    strike_index >= 0 && strike_index < self.vol_spreads_matrix_.length(),
    "strike spread index out of range",
  )
  self.vol_spreads_matrix_[strike_index].copy()
}

///|
/// Creates a smile section from interpolated strike-layer spread values.
pub fn InterpolatedSwaptionVolatilityCube::smile_section_impl_time_length(
  self : InterpolatedSwaptionVolatilityCube,
  option_time : Double,
  swap_length : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  let option_date = @swaption.SwaptionVolatilityDiscrete::option_date_from_time(
    self, option_time,
  )
  let rounded_months = @math.closest_rounding(0).round(swap_length * 12.0)
  let swap_tenor = @time.Period::new(rounded_months.to_int(), @time.Months)
  let short_tenor = @indexes.InterestRateIndex::tenor(
    SwaptionVolatilityCube::short_swap_index_base(self),
  )
  let fixing_calendar = if swap_tenor.greater_than(short_tenor) {
    @indexes.InterestRateIndex::fixing_calendar(
      SwaptionVolatilityCube::swap_index_base(self),
    )
  } else {
    @indexes.InterestRateIndex::fixing_calendar(
      SwaptionVolatilityCube::short_swap_index_base(self),
    )
  }
  let adjusted_date = fixing_calendar.adjust(
    option_date,
    convention=@time.Following,
  )
  self.smile_section_impl_date_tenor(adjusted_date, swap_tenor)
}

///|
/// Creates a smile section for an option date and swap tenor.
pub fn InterpolatedSwaptionVolatilityCube::smile_section_impl_date_tenor(
  self : InterpolatedSwaptionVolatilityCube,
  option_date : @time.Date,
  swap_tenor : @time.Period,
) -> &@volatility.SmileSection raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  let atm_forward = SwaptionVolatilityCube::atm_strike(
    self, option_date, swap_tenor,
  )
  let atm_surface = SwaptionVolatilityCube::atm_vol(self).get()
  let atm_volatility = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
    atm_surface, option_date, swap_tenor, atm_forward,
  )
  let option_time = @curvebase.TermStructure::time_from_reference(
    self, option_date,
  )
  let exercise_time_sqrt = option_time.sqrt()
  let length = @swaption.SwaptionVolatilityStructure::swap_length_tenor(
    self, swap_tenor,
  )
  let strike_spreads = SwaptionVolatilityCube::strike_spreads(self)
  let strikes = Array(capacity=strike_spreads.length())
  let standard_deviations = Array(capacity=strike_spreads.length())
  for strike_index in 0..<strike_spreads.length() {
    strikes.push(atm_forward + strike_spreads[strike_index])
    standard_deviations.push(
      exercise_time_sqrt *
      (
        atm_volatility +
        @base.ql_wrap(fn() raise {
          @interpolations.Interpolation2D::call(
            self.vol_spreads_interpolator_[strike_index],
            length,
            option_time,
            allow_extrapolation=true,
          )
        })
      ),
    )
  }
  let shift = @swaption.SwaptionVolatilityStructure::shift_time_length(
    atm_surface, option_time, length,
  )
  let smile : &@volatility.SmileSection = @volatility.InterpolatedSmileSection::new(
    option_time,
    strikes,
    standard_deviations,
    atm_forward,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    volatility_type=SwaptionVolatilityCube::cube_volatility_type(self),
    shift~,
  )
  smile
}

///|
pub impl @observe.Observable for InterpolatedSwaptionVolatilityCube with fn node(
  self,
) {
  @observe.Observable::node(self.cube_.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for InterpolatedSwaptionVolatilityCube with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.cube_.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for InterpolatedSwaptionVolatilityCube with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for InterpolatedSwaptionVolatilityCube with fn update(
  self,
) {
  @observe.LazyObjectBehavior::update(self.cube_.discrete_)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSwaptionVolatilityCube with fn base(
  self,
) {
  self.cube_.discrete_.swaption_base().volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedSwaptionVolatilityCube with fn max_date(
  self,
) {
  SwaptionVolatilityCubeBase::max_date(self.cube_)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSwaptionVolatilityCube with fn update(
  self,
) {
  self.cube_.discrete_.update()
}

///|
pub impl @curvebase.TermStructure for InterpolatedSwaptionVolatilityCube with fn publish_self(
  self,
) {
  publish_swaption_volatility_cube(self)
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedSwaptionVolatilityCube with fn volatility_base(
  self,
) {
  self.cube_.discrete_.swaption_base().volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedSwaptionVolatilityCube with fn min_strike(
  self,
) {
  SwaptionVolatilityCubeBase::min_strike(self.cube_)
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedSwaptionVolatilityCube with fn max_strike(
  self,
) {
  SwaptionVolatilityCubeBase::max_strike(self.cube_)
}

///|
pub impl SwaptionVolatilityCube for InterpolatedSwaptionVolatilityCube with fn cube_base(
  self,
) {
  self.cube_
}

///|
pub impl SwaptionVolatilityCube for InterpolatedSwaptionVolatilityCube with fn perform_cube_calculations(
  self,
) raise @base.QlError {
  self.perform_calculations()
}

///|
pub impl SwaptionVolatilityCube for InterpolatedSwaptionVolatilityCube with fn cube_volatility_time_length(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  let smile = self.smile_section_impl_time_length(option_time, swap_length)
  @volatility.SmileSection::volatility(smile, strike)
}

///|
pub impl SwaptionVolatilityCube for InterpolatedSwaptionVolatilityCube with fn cube_volatility_date_tenor(
  self,
  option_date,
  swap_tenor,
  strike,
) raise @base.QlError {
  let smile = self.smile_section_impl_date_tenor(option_date, swap_tenor)
  @volatility.SmileSection::volatility(smile, strike)
}

///|
pub impl SwaptionVolatilityCube for InterpolatedSwaptionVolatilityCube with fn cube_shift_time_length(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::shift_time_length(
    SwaptionVolatilityCube::atm_vol(self).get(),
    option_time,
    swap_length,
    extrapolate=true,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn swaption_base(
  self,
) {
  self.cube_.discrete_.swaption_base()
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn as_swaption_volatility_discrete(
  self,
) {
  Some(self)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn max_swap_tenor_parts(
  self,
) {
  let maximum_tenor = SwaptionVolatilityCubeBase::max_swap_tenor(self.cube_)
  (maximum_tenor.length(), maximum_tenor.units())
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn volatility_type(
  self,
) {
  SwaptionVolatilityCube::cube_volatility_type(self)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  SwaptionVolatilityCube::cube_volatility_time_length(
    self, option_time, swap_length, strike,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  SwaptionVolatilityCube::cube_shift_time_length(self, option_time, swap_length)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.smile_section_impl_time_length(option_time, swap_length)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for InterpolatedSwaptionVolatilityCube with fn smile_section_impl_date_tenor(
  self,
  option_date,
  swap_tenor,
) raise @base.QlError {
  self.smile_section_impl_date_tenor(option_date, swap_tenor)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn discrete_base(
  self,
) {
  self.cube_.discrete_
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn refresh_grid(
  self,
) raise @base.QlError {
  self.perform_calculations()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn option_tenors(
  self,
) {
  self.cube_.discrete_.option_tenors()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn option_dates(
  self,
) {
  self.cube_.discrete_.option_dates()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn option_times(
  self,
) {
  self.cube_.discrete_.option_times()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn swap_tenors(
  self,
) {
  self.cube_.discrete_.swap_tenors()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn swap_lengths(
  self,
) {
  self.cube_.discrete_.swap_lengths()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for InterpolatedSwaptionVolatilityCube with fn option_date_from_time(
  self,
  option_time,
) raise @base.QlError {
  self.cube_.discrete_.option_date_from_time(option_time)
}
