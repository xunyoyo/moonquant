// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrswaptionvolatilitycube.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2023 Ignacio Anguita
// Copyright (C) 2026 Aaditya Panikath

///|
/// Four-parameter no-arbitrage SABR model specialization for XABR cubes.
pub struct SwaptionVolCubeNoArbSabrModel(Unit)

///|
pub fn SwaptionVolCubeNoArbSabrModel::new() -> SwaptionVolCubeNoArbSabrModel {
  SwaptionVolCubeNoArbSabrModel(())
}

///|
priv struct NoArbCubeInterpolation(NoArbSabrInterpolation)

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn update(
  self,
) raise @base.QlError {
  self.0.update()
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn as_interpolation(
  self,
) {
  self.0.as_interpolation()
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn parameters(
  self,
) {
  [self.0.alpha(), self.0.beta(), self.0.nu(), self.0.rho()]
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn weights(
  self,
) {
  self.0.interpolation_weights()
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn rms_error(
  self,
) {
  self.0.rms_error()
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn max_error(
  self,
) {
  self.0.max_error()
}

///|
impl @swaption_cube.XabrCubeInterpolation for NoArbCubeInterpolation with fn end_criteria(
  self,
) {
  self.0.end_criteria()
}

///|
/// NoArbSabrInterpolation has four fitted parameters and no gamma parameter.
pub impl @swaption_cube.XabrModelTraits for SwaptionVolCubeNoArbSabrModel with fn n_params(
  _self,
) {
  4
}

///|
/// Create the no-arbitrage interpolation using the model's fixed-parameter flags.
pub fn SwaptionVolCubeNoArbSabrModel::create_interpolation(
  _self : SwaptionVolCubeNoArbSabrModel,
  strikes : Array[Double],
  volatilities : Array[Double],
  option_time : Double,
  forward : Double,
  parameters : Array[Double],
  fixed : Array[Bool],
  settings : @swaption_cube.XabrFitSettings,
) -> NoArbSabrInterpolation raise @base.QlError {
  @base.ql_require(
    parameters.length() >= 4,
    "NoArbSabr requires four parameters",
  )
  @base.ql_require(fixed.length() >= 4, "NoArbSabr requires four fixed flags")
  NoArbSabrInterpolation::new(
    strikes,
    volatilities,
    option_time,
    @ref.Ref(forward),
    parameters[0],
    parameters[1],
    parameters[2],
    parameters[3],
    fixed[0],
    fixed[1],
    fixed[2],
    fixed[3],
    vega_weighted=settings.vega_weighted,
    end_criteria?=settings.end_criteria,
    optimization_method?=settings.optimization_method,
    error_accept=settings.error_accept,
    use_max_error=settings.use_max_error,
    max_guesses=settings.max_guesses,
    shift=settings.shift,
  )
}

///|
pub impl @swaption_cube.XabrModelTraits for SwaptionVolCubeNoArbSabrModel with fn create_interpolation(
  self,
  strikes,
  vols,
  option_time,
  forward,
  parameters,
  fixed,
  settings,
) raise @base.QlError {
  NoArbCubeInterpolation(
    self.create_interpolation(
      strikes, vols, option_time, forward, parameters, fixed, settings,
    ),
  )
}

///|
/// Gamma is not part of the four-parameter no-arbitrage SABR model.
pub fn SwaptionVolCubeNoArbSabrModel::extract_gamma(
  _self : SwaptionVolCubeNoArbSabrModel,
  _interpolation : &@swaption_cube.XabrCubeInterpolation,
) -> Double {
  0.0
}

///|
pub impl @swaption_cube.XabrModelTraits for SwaptionVolCubeNoArbSabrModel with fn extract_gamma(
  self,
  _interpolation,
) {
  0.0
}

///|
/// Construct the corresponding no-arbitrage SABR smile section.
pub fn SwaptionVolCubeNoArbSabrModel::create_smile_section(
  _self : SwaptionVolCubeNoArbSabrModel,
  option_time : Double,
  forward : Double,
  parameters : Array[Double],
  shift : Double,
  volatility_type : @vol_base.VolatilityType,
) -> NoArbSabrSmileSection raise @base.QlError {
  @base.ql_require(
    parameters.length() >= 4,
    "NoArbSabr requires four parameters",
  )
  @base.ql_require(
    shift == 0.0,
    "shift must be zero, other shifts are not implemented yet",
  )
  @base.ql_wrap(() => {
    NoArbSabrSmileSection::with_exercise_time(
      option_time,
      forward,
      parameters,
      shift~,
      volatility_type~,
    )
  })
}

///|
pub impl @swaption_cube.XabrModelTraits for SwaptionVolCubeNoArbSabrModel with fn create_smile_section(
  self,
  option_time,
  forward,
  parameters,
  shift,
  volatility_type,
) raise @base.QlError {
  self.create_smile_section(
    option_time, forward, parameters, shift, volatility_type,
  )
}
