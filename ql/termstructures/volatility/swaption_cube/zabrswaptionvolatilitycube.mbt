// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/zabrswaptionvolatilitycube.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// ZABR model specialization used by the generic XABR swaption cube.
pub struct SwaptionVolCubeZabrModel {
  priv evaluation : @zabr.ZabrEvaluation
}

///|
/// The default kernel is the short-maturity lognormal approximation.
pub fn SwaptionVolCubeZabrModel::new(
  evaluation? : @zabr.ZabrEvaluation,
) -> SwaptionVolCubeZabrModel {
  { evaluation: evaluation.unwrap_or(@zabr.ZabrShortMaturityLognormal), }
}

///|
/// Compatibility name for the model specialization's nested Model type.
pub type Model = SwaptionVolCubeZabrModel

///|
pub using @zabr {type ZabrInterpolation, type ZabrSmileSection}

///|
priv struct ZabrCubeInterpolation(@zabr.ZabrInterpolation)

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn update(self) raise @base.QlError {
  self.0.update()
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn as_interpolation(
  self,
) {
  self.0.as_interpolation()
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn parameters(self) {
  [self.0.alpha(), self.0.beta(), self.0.nu(), self.0.rho(), self.0.gamma()]
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn weights(self) {
  self.0.interpolation_weights()
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn rms_error(self) {
  self.0.rms_error()
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn max_error(self) {
  self.0.max_error()
}

///|
impl XabrCubeInterpolation for ZabrCubeInterpolation with fn end_criteria(self) {
  self.0.end_criteria()
}

///|
pub impl XabrModelTraits for SwaptionVolCubeZabrModel with fn n_params(_) {
  5
}

///|
/// Creates the concrete ZABR interpolation with its initial parameters.
pub fn SwaptionVolCubeZabrModel::create_interpolation(
  self : SwaptionVolCubeZabrModel,
  strikes : Array[Double],
  volatilities : Array[Double],
  option_time : Double,
  forward : Ref[Double],
  parameters : Array[Double],
  fixed : Array[Bool],
  settings : XabrFitSettings,
) -> @zabr.ZabrInterpolation raise @base.QlError {
  @base.ql_require(
    parameters.length() >= 5,
    "ZABR model requires 5 parameters, but \{parameters.length()} provided",
  )
  @base.ql_require(
    fixed.length() >= 5,
    "ZABR model requires 5 fixed flags, but \{fixed.length()} provided",
  )
  @zabr.ZabrInterpolation::new(
    strikes,
    volatilities,
    option_time,
    forward,
    parameters[0],
    parameters[1],
    parameters[2],
    parameters[3],
    parameters[4],
    fixed[0],
    fixed[1],
    fixed[2],
    fixed[3],
    fixed[4],
    self.evaluation,
    vega_weighted=settings.vega_weighted,
    end_criteria?=settings.end_criteria,
    optimization_method?=settings.optimization_method,
    error_accept=settings.error_accept,
    use_max_error=settings.use_max_error,
    max_guesses=settings.max_guesses,
  )
}

///|
pub impl XabrModelTraits for SwaptionVolCubeZabrModel with fn create_interpolation(
  self,
  strikes,
  volatilities,
  option_time,
  forward,
  parameters,
  fixed,
  settings,
) raise @base.QlError {
  ZabrCubeInterpolation(
    SwaptionVolCubeZabrModel::create_interpolation(
      self,
      strikes,
      volatilities,
      option_time,
      Ref(forward),
      parameters,
      fixed,
      settings,
    ),
  )
}

///|
pub fn SwaptionVolCubeZabrModel::extract_gamma(
  _self : SwaptionVolCubeZabrModel,
  interpolation : @zabr.ZabrInterpolation,
) -> Double {
  interpolation.gamma()
}

///|
pub impl XabrModelTraits for SwaptionVolCubeZabrModel with fn extract_gamma(
  _,
  interpolation,
) {
  XabrCubeInterpolation::parameters(interpolation).get(4).unwrap_or(0.0)
}

///|
/// Creates the concrete ZABR smile section with the selected kernel.
pub fn SwaptionVolCubeZabrModel::create_smile_section(
  self : SwaptionVolCubeZabrModel,
  option_time : Double,
  forward : Double,
  parameters : Array[Double],
  shift : Double,
  _volatility_type : @volatility.VolatilityType,
) -> @zabr.ZabrSmileSection raise @base.QlError {
  @base.ql_require(
    @math.close(shift, 0.0),
    "ZABR model does not support shifted volatilities; shift = \{shift}",
  )
  @zabr.ZabrSmileSection::with_exercise_time(
    option_time,
    forward,
    parameters,
    self.evaluation,
  )
}

///|
pub impl XabrModelTraits for SwaptionVolCubeZabrModel with fn create_smile_section(
  self,
  option_time,
  forward,
  parameters,
  shift,
  volatility_type,
) raise @base.QlError {
  SwaptionVolCubeZabrModel::create_smile_section(
    self, option_time, forward, parameters, shift, volatility_type,
  )
}

///|
/// XABR swaption cube specialized for the default ZABR kernel.
pub struct ZabrSwaptionVolatilityCube {
  priv cube : XabrSwaptionVolatilityCube
}

///|
pub fn ZabrSwaptionVolatilityCube::new(
  atm_vol_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  strike_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  swap_index_base : &@coupons_swaps.SwapIndex,
  short_swap_index_base : &@coupons_swaps.SwapIndex,
  vega_weighted_smile_fit : Bool,
  parameters_guess : Array[Array[@observe.Handle[&@quotes.Quote]]],
  is_parameter_fixed : Array[Bool],
  is_atm_calibrated : Bool,
  end_criteria? : @optimization.EndCriteria,
  max_error_tolerance~ : Double = @base.null(),
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = @base.null(),
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  backward_flat~ : Bool = false,
  cutoff_strike~ : Double = 0.0001,
  single_pass_calibration~ : Bool = false,
) -> ZabrSwaptionVolatilityCube raise @base.QlError {
  let cube = make_zabr_swaption_volatility_cube(
    atm_vol_structure,
    option_tenors,
    swap_tenors,
    strike_spreads,
    vol_spreads,
    swap_index_base,
    short_swap_index_base,
    vega_weighted_smile_fit,
    parameters_guess,
    is_parameter_fixed,
    is_atm_calibrated,
    end_criteria?,
    max_error_tolerance~,
    optimization_method?,
    error_accept~,
    use_max_error~,
    max_guesses~,
    backward_flat~,
    cutoff_strike~,
    single_pass_calibration~,
  )
  { cube, }
}

///|
/// Returns the shared XABR cube for callers that use its calibration helpers.
pub fn ZabrSwaptionVolatilityCube::as_xabr_cube(
  self : ZabrSwaptionVolatilityCube,
) -> XabrSwaptionVolatilityCube {
  self.cube
}

///|
pub impl @observe.Observable for ZabrSwaptionVolatilityCube with fn node(self) {
  @observe.Observable::node(self.cube)
}

///|
pub impl @observe.LazyObjectBehavior for ZabrSwaptionVolatilityCube with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.cube)
}

///|
pub impl @observe.LazyObjectBehavior for ZabrSwaptionVolatilityCube with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for ZabrSwaptionVolatilityCube with fn update(
  self,
) {
  @observe.LazyObjectBehavior::update(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn base(
  self,
) {
  @curvebase.TermStructure::base(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn publish_self(
  self,
) {
  publish_swaption_volatility_cube(self)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn settlement_days(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn day_counter(
  self,
) {
  @curvebase.TermStructure::day_counter(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn calendar(
  self,
) {
  @curvebase.TermStructure::calendar(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::max_time(self.cube)
}

///|
pub impl @curvebase.TermStructure for ZabrSwaptionVolatilityCube with fn update(
  self,
) {
  @curvebase.TermStructure::update(self.cube)
}

///|
pub impl @volatility.VolatilityTermStructure for ZabrSwaptionVolatilityCube with fn volatility_base(
  self,
) {
  @volatility.VolatilityTermStructure::volatility_base(self.cube)
}

///|
pub impl @volatility.VolatilityTermStructure for ZabrSwaptionVolatilityCube with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.cube)
}

///|
pub impl @volatility.VolatilityTermStructure for ZabrSwaptionVolatilityCube with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn swaption_base(
  self,
) {
  @swaption.SwaptionVolatilityStructure::swaption_base(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn as_swaption_volatility_discrete(
  self,
) {
  Some(self)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn max_swap_tenor_parts(
  self,
) {
  @swaption.SwaptionVolatilityStructure::max_swap_tenor_parts(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn volatility_type(
  self,
) {
  @swaption.SwaptionVolatilityStructure::volatility_type(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::volatility_impl(
    self.cube,
    option_time,
    swap_length,
    strike,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::shift_impl(
    self.cube,
    option_time,
    swap_length,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for ZabrSwaptionVolatilityCube with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.smile_section_impl(option_time, swap_length)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn discrete_base(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::discrete_base(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn refresh_grid(
  self,
) raise @base.QlError {
  @swaption.SwaptionVolatilityDiscrete::refresh_grid(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn option_tenors(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::option_tenors(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn option_dates(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::option_dates(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn option_times(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::option_times(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn swap_tenors(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::swap_tenors(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn swap_lengths(
  self,
) {
  @swaption.SwaptionVolatilityDiscrete::swap_lengths(self.cube)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for ZabrSwaptionVolatilityCube with fn option_date_from_time(
  self,
  option_time,
) raise @base.QlError {
  @swaption.SwaptionVolatilityDiscrete::option_date_from_time(
    self.cube,
    option_time,
  )
}

///|
pub impl SwaptionVolatilityCube for ZabrSwaptionVolatilityCube with fn cube_base(
  self,
) {
  SwaptionVolatilityCube::cube_base(self.cube)
}

///|
pub impl SwaptionVolatilityCube for ZabrSwaptionVolatilityCube with fn required_number_of_strikes(
  self,
) {
  SwaptionVolatilityCube::required_number_of_strikes(self.cube)
}

///|
pub impl SwaptionVolatilityCube for ZabrSwaptionVolatilityCube with fn perform_cube_calculations(
  self,
) raise @base.QlError {
  self.perform_calculations()
}

///|
pub fn ZabrSwaptionVolatilityCube::perform_calculations(
  self : ZabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  self.cube.perform_calculations()
}

///|
pub fn ZabrSwaptionVolatilityCube::smile_section_impl(
  self : ZabrSwaptionVolatilityCube,
  option_time : Double,
  swap_length : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  self.cube.smile_section_impl(option_time, swap_length)
}

///|
pub fn ZabrSwaptionVolatilityCube::sparse_sabr_parameters(
  self : ZabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.cube.sparse_sabr_parameters()
}

///|
pub fn ZabrSwaptionVolatilityCube::dense_sabr_parameters(
  self : ZabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.cube.dense_sabr_parameters()
}

///|
pub fn ZabrSwaptionVolatilityCube::market_vol_cube(
  self : ZabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.cube.market_vol_cube()
}

///|
pub fn ZabrSwaptionVolatilityCube::market_vol_cube_at(
  self : ZabrSwaptionVolatilityCube,
  layer : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.cube.market_vol_cube_at(layer)
}

///|
pub fn ZabrSwaptionVolatilityCube::vol_cube_atm_calibrated(
  self : ZabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.cube.vol_cube_atm_calibrated()
}

///|
pub fn ZabrSwaptionVolatilityCube::sabr_calibration_section(
  self : ZabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  parameters : XabrCalibrationCube,
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  self.cube.sabr_calibration_section(market, parameters, swap_tenor)
}

///|
pub fn ZabrSwaptionVolatilityCube::recalibration(
  self : ZabrSwaptionVolatilityCube,
  beta : Double,
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  self.cube.recalibration(beta, swap_tenor)
}

///|
pub fn ZabrSwaptionVolatilityCube::recalibration_with_betas(
  self : ZabrSwaptionVolatilityCube,
  betas : Array[Double],
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  self.cube.recalibration_with_betas(betas, swap_tenor)
}

///|
pub fn ZabrSwaptionVolatilityCube::recalibration_with_tenors(
  self : ZabrSwaptionVolatilityCube,
  option_tenors : Array[@time.Period],
  betas : Array[Double],
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  self.cube.recalibration_with_tenors(option_tenors, betas, swap_tenor)
}

///|
pub fn ZabrSwaptionVolatilityCube::update_after_recalibration(
  self : ZabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  self.cube.update_after_recalibration()
}

///|
/// Creates the generic cube with the default ZABR kernel selected.
pub fn make_zabr_swaption_volatility_cube(
  atm_vol_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  strike_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  swap_index_base : &@coupons_swaps.SwapIndex,
  short_swap_index_base : &@coupons_swaps.SwapIndex,
  vega_weighted_smile_fit : Bool,
  parameters_guess : Array[Array[@observe.Handle[&@quotes.Quote]]],
  is_parameter_fixed : Array[Bool],
  is_atm_calibrated : Bool,
  end_criteria? : @optimization.EndCriteria,
  max_error_tolerance~ : Double = @base.null(),
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = @base.null(),
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  backward_flat~ : Bool = false,
  cutoff_strike~ : Double = 0.0001,
  single_pass_calibration~ : Bool = false,
) -> XabrSwaptionVolatilityCube raise @base.QlError {
  XabrSwaptionVolatilityCube::new(
    atm_vol_structure,
    option_tenors,
    swap_tenors,
    strike_spreads,
    vol_spreads,
    swap_index_base,
    short_swap_index_base,
    vega_weighted_smile_fit,
    parameters_guess,
    is_parameter_fixed,
    is_atm_calibrated,
    end_criteria?,
    max_error_tolerance~,
    optimization_method?,
    error_accept~,
    use_max_error~,
    max_guesses~,
    backward_flat~,
    cutoff_strike~,
    single_pass_calibration~,
    model=SwaptionVolCubeZabrModel::new(),
  )
}
