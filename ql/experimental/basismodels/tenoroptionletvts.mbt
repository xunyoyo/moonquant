// Ported from QuantLib v1.44 ql/experimental/basismodels/tenoroptionletvts.hpp.
// Ported from QuantLib v1.44 ql/experimental/basismodels/tenoroptionletvts.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Sebastian Schlenkrich

///|
/// Correlation between two FRA start times.
pub(open) trait CorrelationStructure {
  fn call(Self, Double, Double) -> Double raise @base.QlError
}

///|
/// Basic correlation parametrization using long-run correlation and decay.
/// Its interpolations are protected in QuantLib.
pub struct TwoParameterCorrelation {
  rho_inf_ : @interpolations.Interpolation
  beta_ : @interpolations.Interpolation
}

///|
pub fn TwoParameterCorrelation::new(
  rho_inf : @interpolations.Interpolation,
  beta : @interpolations.Interpolation,
) -> TwoParameterCorrelation {
  { rho_inf_: rho_inf, beta_: beta, }
}

///|
pub fn TwoParameterCorrelation::call(
  self : TwoParameterCorrelation,
  start1 : Double,
  start2 : Double,
) -> Double raise @base.QlError {
  let rho_inf = self.rho_inf_.call(start1)
  let beta = self.beta_.call(start1)
  rho_inf + (1.0 - rho_inf) * @math.exp(-beta * (start2 - start1).abs())
}

///|
pub impl CorrelationStructure for TwoParameterCorrelation with fn call(
  self,
  start1,
  start2,
) raise @base.QlError {
  self.call(start1, start2)
}

///|
/// Volatility transformation from a base Ibor tenor to a target tenor.
/// The source handle, indexes and correlation are protected in QuantLib.
pub struct TenorOptionletVTS {
  optionlet_base_ : @optionlet.OptionletVolatilityStructureBase
  base_vts_ : @observe.Handle[&@optionlet.OptionletVolatilityStructure]
  base_index_ : @indexes.IborIndex
  target_index_ : @indexes.IborIndex
  correlation_ : &CorrelationStructure
  priv max_date_fallback_ : @time.Date
  priv min_strike_fallback_ : Double
  priv max_strike_fallback_ : Double
}

///|
pub fn TenorOptionletVTS::new(
  base_vts : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  base_index : @indexes.IborIndex,
  target_index : @indexes.IborIndex,
  correlation : &CorrelationStructure,
) -> TenorOptionletVTS raise @base.QlError {
  let source = base_vts.get()
  let optionlet_base = @optionlet.OptionletVolatilityStructureBase::with_reference_date(
    @curvebase.TermStructure::reference_date(source),
    @curvebase.TermStructure::calendar(source),
    @volatility.VolatilityTermStructure::business_day_convention(source),
    day_counter=@curvebase.TermStructure::day_counter(source),
  )
  let base_frequency = @time.Period::frequency(
    @indexes.InterestRateIndex::tenor(base_index),
  ).to_int()
  let target_frequency = @time.Period::frequency(
    @indexes.InterestRateIndex::tenor(target_index),
  ).to_int()
  @base.ql_require(
    target_frequency != 0 && base_frequency % target_frequency == 0,
    "Base index frequency must be a multiple of target tenor frequency",
  )
  {
    optionlet_base_: optionlet_base,
    base_vts_: base_vts,
    base_index_: base_index,
    target_index_: target_index,
    correlation_: correlation,
    max_date_fallback_: @curvebase.TermStructure::max_date(source),
    min_strike_fallback_: @volatility.VolatilityTermStructure::min_strike(
      source,
    ),
    max_strike_fallback_: @volatility.VolatilityTermStructure::max_strike(
      source,
    ),
  }
}

///|
/// Reads the current maximum date or returns an empty-handle error (K0054).
pub fn TenorOptionletVTS::max_date_checked(
  self : TenorOptionletVTS,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.base_vts_.get())
}

///|
pub fn TenorOptionletVTS::max_date(self : TenorOptionletVTS) -> @time.Date {
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
pub fn TenorOptionletVTS::min_strike(self : TenorOptionletVTS) -> Double {
  self.min_strike_checked() catch {
    _ => self.min_strike_fallback_
  }
}

///|
/// Reads the current minimum strike or returns an empty-handle error (K0054).
pub fn TenorOptionletVTS::min_strike_checked(
  self : TenorOptionletVTS,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.base_vts_.get())
}

///|
pub fn TenorOptionletVTS::max_strike(self : TenorOptionletVTS) -> Double {
  self.max_strike_checked() catch {
    _ => self.max_strike_fallback_
  }
}

///|
/// Reads the current maximum strike or returns an empty-handle error (K0054).
pub fn TenorOptionletVTS::max_strike_checked(
  self : TenorOptionletVTS,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.base_vts_.get())
}

///|
pub fn TenorOptionletVTS::volatility_type(
  _self : TenorOptionletVTS,
) -> @volatility.VolatilityType {
  @volatility.Normal
}

///|
/// Transformed smile section for a target optionlet tenor.
/// This nested type is protected in QuantLib.
pub struct TenorOptionletSmileSection {
  smile_base_ : @volatility.SmileSectionBase
  correlation_ : &CorrelationStructure
  base_smiles_ : Array[&@volatility.SmileSection]
  base_start_times_ : FixedArray[Double]
  base_fra_rates_ : FixedArray[Double]
  target_fra_rate_ : Double
  weights_ : FixedArray[Double]
}

///|
pub fn TenorOptionletSmileSection::new(
  vol_ts : TenorOptionletVTS,
  option_time : Double,
) -> TenorOptionletSmileSection raise @base.QlError {
  let base_vts = vol_ts.base_vts_.get()
  let smile_base = @volatility.SmileSectionBase::with_exercise_time(
    option_time,
    day_counter=@curvebase.TermStructure::day_counter(base_vts),
    volatility_type=@volatility.Normal,
  )
  let reference_date = @curvebase.TermStructure::reference_date(vol_ts)
  let day_counter = @curvebase.TermStructure::day_counter(vol_ts)
  let one_day_year = day_counter.year_fraction(
    reference_date,
    reference_date.add_days(1),
  )
  let exercise_days = @ql_math.closest_rounding(0).round(
    option_time / one_day_year,
  )
  let exercise_date = reference_date.add_days(exercise_days.to_int())
  let base_index : &@indexes.InterestRateIndex = vol_ts.base_index_
  let target_index : &@indexes.InterestRateIndex = vol_ts.target_index_
  let effective_date = base_index
    .fixing_calendar()
    .advance(exercise_date, base_index.fixing_days(), @time.Days)
  let maturity_date = base_index
    .fixing_calendar()
    .advance_period(
      effective_date,
      target_index.tenor(),
      convention=@time.Unadjusted,
      end_of_month=false,
    )
  let schedule = @schedules.Schedule::new(
    effective_date,
    maturity_date,
    base_index.tenor(),
    base_index.fixing_calendar(),
    @time.ModifiedFollowing,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let target_rate = target_index.fixing(exercise_date)
  let target_year_fraction = target_index
    .day_counter()
    .year_fraction(effective_date, maturity_date)
  let base_smiles = []
  let count = schedule.size() - 1
  let start_times = FixedArray::make(count, 0.0)
  let base_rates = FixedArray::make(count, 0.0)
  let weights = FixedArray::make(count, 0.0)
  for k = 0; k < count; k = k + 1 {
    let start_date = schedule.date(k)
    let fixing_date = base_index
      .fixing_calendar()
      .advance(start_date, -base_index.fixing_days(), @time.Days)
    let year_fraction = base_index
      .day_counter()
      .year_fraction(start_date, schedule.date(k + 1))
    let source_smile = @optionlet.OptionletVolatilityStructure::smile_section_date(
      vol_ts.base_vts_.get(),
      fixing_date,
      extrapolate=true,
    )
    base_smiles.push(source_smile)
    start_times[k] = day_counter.year_fraction(reference_date, start_date)
    let base_rate = base_index.fixing(fixing_date)
    base_rates[k] = base_rate
    weights[k] = year_fraction /
      target_year_fraction *
      (1.0 + target_year_fraction * target_rate) /
      (1.0 + year_fraction * base_rate)
  }
  {
    smile_base_: smile_base,
    correlation_: vol_ts.correlation_,
    base_smiles_: base_smiles,
    base_start_times_: start_times,
    base_fra_rates_: base_rates,
    target_fra_rate_: target_rate,
    weights_: weights,
  }
}

///|
pub fn TenorOptionletSmileSection::min_strike(
  self : TenorOptionletSmileSection,
) -> Double {
  self.base_smiles_[0].min_strike() +
  self.target_fra_rate_ -
  self.base_fra_rates_[0]
}

///|
pub fn TenorOptionletSmileSection::max_strike(
  self : TenorOptionletSmileSection,
) -> Double {
  self.base_smiles_[0].max_strike() +
  self.target_fra_rate_ -
  self.base_fra_rates_[0]
}

///|
pub fn TenorOptionletSmileSection::atm_level(
  self : TenorOptionletSmileSection,
) -> Double {
  self.target_fra_rate_
}

///|
pub fn TenorOptionletSmileSection::volatility_impl(
  self : TenorOptionletSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let mut total_weight = 0.0
  for weight in self.weights_ {
    total_weight += weight
  }
  let base_vols = FixedArray::make(self.weights_.length(), 0.0)
  for k = 0; k < self.weights_.length(); k = k + 1 {
    let strike_k = (
        strike -
        (self.target_fra_rate_ - total_weight * self.base_fra_rates_[k])
      ) /
      total_weight
    base_vols[k] = self.base_smiles_[k].volatility_as(
      strike_k,
      @volatility.Normal,
    )
  }
  let mut variance = 0.0
  for i = 0; i < base_vols.length(); i = i + 1 {
    let wi = self.weights_[i]
    let vi = base_vols[i]
    variance = variance + wi * wi * vi * vi
    for j = i + 1; j < base_vols.length(); j = j + 1 {
      let corr = self.correlation_.call(
        self.base_start_times_[i],
        self.base_start_times_[j],
      )
      variance = variance +
        2.0 * corr * wi * self.weights_[j] * vi * base_vols[j]
    }
  }
  variance.sqrt()
}

///|
pub impl @volatility.SmileSection for TenorOptionletSmileSection with fn base(
  self,
) {
  self.smile_base_
}

///|
pub impl @volatility.SmileSection for TenorOptionletSmileSection with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.SmileSection for TenorOptionletSmileSection with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @volatility.SmileSection for TenorOptionletSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  self.atm_level()
}

///|
pub impl @volatility.SmileSection for TenorOptionletSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
pub impl @observe.Observable for TenorOptionletSmileSection with fn node(self) {
  self.smile_base_.node()
}

///|
pub impl @optionlet.OptionletVolatilityStructure for TenorOptionletVTS with fn optionlet_base(
  self,
) {
  self.optionlet_base_
}

///|
pub impl @curvebase.TermStructure for TenorOptionletVTS with fn base(self) {
  self.optionlet_base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for TenorOptionletVTS with fn max_date(self) {
  self.max_date()
}

///|
pub impl @observe.Observable for TenorOptionletVTS with fn node(self) {
  self.optionlet_base_.volatility_base().term_structure().node
}

///|
pub impl @volatility.VolatilityTermStructure for TenorOptionletVTS with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for TenorOptionletVTS with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for TenorOptionletVTS with fn volatility_base(
  self,
) {
  self.optionlet_base_.volatility_base()
}

///|
pub fn TenorOptionletVTS::volatility_impl_time(
  self : TenorOptionletVTS,
  option_time : Double,
  strike : Double,
) -> Double raise @base.QlError {
  let smile = @optionlet.OptionletVolatilityStructure::smile_section_time(
    self, option_time,
  )
  smile.volatility(strike)
}

///|
pub fn TenorOptionletVTS::smile_section_impl_time(
  self : TenorOptionletVTS,
  option_time : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  TenorOptionletSmileSection::new(self, option_time)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for TenorOptionletVTS with fn volatility_impl_time(
  self,
  option_time,
  strike,
) raise @base.QlError {
  self.volatility_impl_time(option_time, strike)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for TenorOptionletVTS with fn smile_section_impl_time(
  self,
  option_time,
) raise @base.QlError {
  self.smile_section_impl_time(option_time)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for TenorOptionletVTS with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
/// Compatibility name from the C++ header.
pub type TenorOptionletVTSCorrelationStructure = &CorrelationStructure
