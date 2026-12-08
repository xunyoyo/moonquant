// Ported from QuantLib v1.44 ql/models/marketmodels/models/ctsmmcapletcalibration.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/ctsmmcapletcalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
/// State corresponding to the protected members of the C++ calibrator (K0016).
pub struct CTSMMCapletCalibrationBase {
  priv mut evolution_ : @marketmodels.EvolutionDescription
  priv mut correlation_ : &@marketmodels.PiecewiseConstantCorrelation
  priv mut displaced_swap_variances_ : Array[&PiecewiseConstantVariance]
  priv mut market_caplet_volatilities_ : Array[Double]
  priv mut model_caplet_volatilities_ : Array[Double]
  priv mut market_swaption_volatilities_ : Array[Double]
  priv mut model_swaption_volatilities_ : Array[Double]
  priv mut time_dependent_calibrated_swaption_volatilities_ : Array[
    Array[Double],
  ]
  priv mut curve_state_ : &@marketmodels.CurveState
  priv mut displacement_ : Double
  priv mut number_of_rates_ : Int32
  priv mut used_caplet_volatilities_ : Array[Double]
  priv mut calibrated_ : Bool
  priv mut failures_ : @base.Natural
  priv mut deformation_size_ : Double
  priv mut caplet_rms_error_ : Double
  priv mut caplet_max_error_ : Double
  priv mut swaption_rms_error_ : Double
  priv mut swaption_max_error_ : Double
  priv mut swap_covariance_pseudo_roots_ : Array[@linear_algebra.Matrix]
}

///|
/// Protected C++ calibration inputs exposed through the base state (K0016).
pub fn CTSMMCapletCalibrationBase::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription raise @base.QlError {
  copy_evolution_description(self.evolution_)
}

///|
pub fn CTSMMCapletCalibrationBase::correlation(
  self : Self,
) -> &@marketmodels.PiecewiseConstantCorrelation {
  self.correlation_
}

///|
pub fn CTSMMCapletCalibrationBase::displaced_swap_variances(
  self : Self,
) -> Array[&PiecewiseConstantVariance] {
  self.displaced_swap_variances_.copy()
}

///|
pub fn CTSMMCapletCalibrationBase::curve_state(
  self : Self,
) -> &@marketmodels.CurveState {
  self.curve_state_
}

///|
pub fn CTSMMCapletCalibrationBase::displacement(self : Self) -> Double {
  self.displacement_
}

///|
pub fn CTSMMCapletCalibrationBase::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates_
}

///|
pub fn CTSMMCapletCalibrationBase::used_caplet_volatilities(
  self : Self,
) -> Array[Double] {
  // This is a writable C++ protected working vector, not a const-reference inspector.
  self.used_caplet_volatilities_
}

///|
/// Reads the current C++ protected failure count during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::failures(self : Self) -> @base.Natural {
  self.failures_
}

///|
/// Reads the current C++ protected deformation size during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::deformation_size(self : Self) -> Double {
  self.deformation_size_
}

///|
/// Reads the current C++ protected caplet RMS error during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::caplet_rms_error(self : Self) -> Double {
  self.caplet_rms_error_
}

///|
/// Reads the current C++ protected caplet maximum error during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::caplet_max_error(self : Self) -> Double {
  self.caplet_max_error_
}

///|
/// Reads the current C++ protected swaption RMS error during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::swaption_rms_error(self : Self) -> Double {
  self.swaption_rms_error_
}

///|
/// Reads the current C++ protected swaption maximum error during or after calibration (K0016).
pub fn CTSMMCapletCalibrationBase::swaption_max_error(self : Self) -> Double {
  self.swaption_max_error_
}

///|
/// Reads the current C++ protected model caplet volatilities during calibration (K0016).
pub fn CTSMMCapletCalibrationBase::model_caplet_volatilities(
  self : Self,
) -> Array[Double] {
  self.model_caplet_volatilities_.copy()
}

///|
/// Reads the current C++ protected model swaption volatilities during calibration (K0016).
pub fn CTSMMCapletCalibrationBase::model_swaption_volatilities(
  self : Self,
) -> Array[Double] {
  self.model_swaption_volatilities_.copy()
}

///|
/// Reads the current C++ protected pseudo-roots during calibration (K0016).
pub fn CTSMMCapletCalibrationBase::swap_covariance_pseudo_roots(
  self : Self,
) -> Array[@linear_algebra.Matrix] {
  self.swap_covariance_pseudo_roots_.map(root => root.copy())
}

///|
/// Reads one current C++ protected pseudo-root during calibration (K0016).
pub fn CTSMMCapletCalibrationBase::swap_covariance_pseudo_root(
  self : Self,
  i : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.swap_covariance_pseudo_roots_.length(),
    "\{i}is an invalid index, must be less than \{self.swap_covariance_pseudo_roots_.length()}",
  )
  self.swap_covariance_pseudo_roots_[i].copy()
}

///|
pub fn CTSMMCapletCalibrationBase::is_calibrated(self : Self) -> Bool {
  self.calibrated_
}

///|
pub fn CTSMMCapletCalibrationBase::new(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  market_caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
) -> Self raise @base.QlError {
  CTSMMCapletCalibrationBase::perform_checks(
    evolution, correlation, displaced_swap_variances, market_caplet_volatilities,
    curve_state,
  )
  let number_of_rates = evolution.number_of_rates()
  {
    evolution_: copy_evolution_description(evolution),
    correlation_: correlation,
    displaced_swap_variances_: displaced_swap_variances.copy(),
    market_caplet_volatilities_: market_caplet_volatilities.copy(),
    model_caplet_volatilities_: Array::make(number_of_rates, 0.0),
    market_swaption_volatilities_: Array::make(number_of_rates, 0.0),
    model_swaption_volatilities_: Array::make(number_of_rates, 0.0),
    time_dependent_calibrated_swaption_volatilities_: [],
    curve_state_: curve_state,
    displacement_: displacement,
    number_of_rates_: number_of_rates,
    used_caplet_volatilities_: [],
    calibrated_: false,
    failures_: 0U,
    deformation_size_: 0.0,
    caplet_rms_error_: 0.0,
    caplet_max_error_: 0.0,
    swaption_rms_error_: 0.0,
    swaption_max_error_: 0.0,
    swap_covariance_pseudo_roots_: [],
  }
}

///|
/// Sets the protected C++ calibration result from an implementation (K0016).
/// Mutating methods keep C++ protected state encapsulated from callers.
pub fn CTSMMCapletCalibrationBase::set_deformation_size(
  self : Self,
  deformation_size : Double,
) -> Unit {
  self.deformation_size_ = deformation_size
}

///|
/// Sets the protected C++ pseudo-root result from an implementation (K0016).
/// Mutating methods keep C++ protected state encapsulated from callers.
pub fn CTSMMCapletCalibrationBase::set_swap_covariance_pseudo_roots(
  self : Self,
  roots : Array[@linear_algebra.Matrix],
) -> Unit {
  self.swap_covariance_pseudo_roots_ = roots.map(root => root.copy())
}

///|
/// Public static validation from the C++ calibrator.
pub fn CTSMMCapletCalibrationBase::perform_checks(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  market_caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
) -> Unit raise @base.QlError {
  let evolution_times = evolution.evolution_times()
  let correlation_times = correlation.times()
  @base.ql_require(
    evolution_times == correlation_times,
    "evolutionTimes \{@base.sequence(evolution_times)} not equal to correlation times \{@base.sequence(correlation_times)}",
  )
  let rate_times = evolution.rate_times()
  @base.ql_require(
    rate_times == curve_state.rate_times(),
    "mismatch between EvolutionDescription and CurveState rate times",
  )
  let number_of_rates = evolution.number_of_rates()
  @base.ql_require(
    number_of_rates == displaced_swap_variances.length(),
    "mismatch between EvolutionDescription number of rates (\{number_of_rates}) and displacedSwapVariances size (\{displaced_swap_variances.length()})",
  )
  let correlation_rates = correlation.number_of_rates()
  @base.ql_require(
    number_of_rates == correlation_rates,
    "mismatch between EvolutionDescription number of rates (\{number_of_rates}) and corr number of rates (\{correlation_rates})",
  )
  @base.ql_require(
    number_of_rates == market_caplet_volatilities.length(),
    "mismatch between EvolutionDescription number of rates (\{number_of_rates}) and mktCapletVols size (\{market_caplet_volatilities.length()})",
  )
  let curve_rates = curve_state.number_of_rates()
  @base.ql_require(
    number_of_rates == curve_rates,
    "mismatch between EvolutionDescription number of rates (\{number_of_rates}) and CurveState  number of rates (\{curve_rates})",
  )
  @base.ql_require(
    rate_times.length() > 0 &&
    rate_times.length() - 1 == evolution_times.length(),
    "mismatch between evolutionTimes and rateTimes",
  )
  for i in 0..<evolution_times.length() {
    @base.ql_require(
      rate_times[i] == evolution_times[i],
      "mismatch between evolutionTimes and rateTimes",
    )
  }
  let last_swaption_volatility = displaced_swap_variances[number_of_rates - 1].total_volatility(
    number_of_rates - 1,
  )
  let last_caplet_volatility = market_caplet_volatilities[number_of_rates - 1]
  @base.ql_require(
    @math.close(last_swaption_volatility, last_caplet_volatility),
    "last caplet vol (\{last_caplet_volatility}) must be equal to last swaption vol (\{last_swaption_volatility}); discrepancy is \{last_swaption_volatility - last_caplet_volatility}",
  )
}

///|
/// The implementation hook corresponds to the C++ protected calibrationImpl_.
/// Array and matrix inspectors return copies of C++ const-reference results (K0033).
pub(open) trait CTSMMCapletCalibration {
  fn base(Self) -> CTSMMCapletCalibrationBase
  fn calibration_impl(Self, @base.Natural, @base.Natural, Double) -> @base.Natural raise @base.QlError
  fn calibrate(
    Self,
    @base.Natural,
    @base.Natural,
    Double,
    inner_max_iterations? : @base.Natural,
    inner_tolerance? : Double,
  ) -> Bool raise @base.QlError = _
  fn failures(Self) -> @base.Natural raise @base.QlError = _
  fn deformation_size(Self) -> Double raise @base.QlError = _
  fn caplet_rms_error(Self) -> Double raise @base.QlError = _
  fn caplet_max_error(Self) -> Double raise @base.QlError = _
  fn swaption_rms_error(Self) -> Double raise @base.QlError = _
  fn swaption_max_error(Self) -> Double raise @base.QlError = _
  fn swap_pseudo_roots(Self) -> Array[@linear_algebra.Matrix] raise @base.QlError = _
  fn swap_pseudo_root(Self, Int32) -> @linear_algebra.Matrix raise @base.QlError = _
  fn market_caplet_volatilities(Self) -> Array[Double] = _
  fn model_caplet_volatilities(Self) -> Array[Double] raise @base.QlError = _
  fn market_swaption_volatilities(Self) -> Array[Double] = _
  fn model_swaption_volatilities(Self) -> Array[Double] raise @base.QlError = _
  fn time_dependent_calibrated_swaption_volatilities(Self, Int32) -> Array[
    Double,
  ] raise @base.QlError = _
  fn time_dependent_uncalibrated_swaption_volatilities(Self, Int32) -> Array[
    Double,
  ] raise @base.QlError = _
  fn curve_state(Self) -> &@marketmodels.CurveState = _
  fn displacements(Self) -> Array[Double] = _
}

///|
impl CTSMMCapletCalibration with fn calibrate(
  self,
  number_of_factors,
  max_iterations,
  caplet_volatility_tolerance,
  inner_max_iterations?,
  inner_tolerance?,
) raise @base.QlError {
  let inner_max_iterations = inner_max_iterations.unwrap_or(100U)
  let inner_tolerance = inner_tolerance.unwrap_or(1.0e-8)
  let state = self.base()
  state.calibrated_ = false
  state.failures_ = 987654321U
  state.deformation_size_ = 987654321.0
  state.caplet_rms_error_ = 987654321.0
  state.swaption_rms_error_ = 987654321.0
  state.caplet_max_error_ = 987654321.0
  state.swaption_max_error_ = 987654321.0
  state.used_caplet_volatilities_.clear()
  for volatility in state.market_caplet_volatilities_ {
    state.used_caplet_volatilities_.push(volatility)
  }
  for i in 0..<state.number_of_rates_ {
    state.market_swaption_volatilities_[i] = state.displaced_swap_variances_[i].total_volatility(
      i,
    )
  }
  let displacements = Array::make(state.number_of_rates_, state.displacement_)
  let rate_times = state.evolution_.rate_times()
  let mut iterations = 0U
  for ;; {
    state.failures_ = self.calibration_impl(
      number_of_factors, inner_max_iterations, inner_tolerance,
    )
    let swap_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
      state.swap_covariance_pseudo_roots_,
      rate_times,
      state.curve_state_.coterminal_swap_rates(),
      displacements,
    )
    let swaption_covariance = swap_model.total_covariance(
      state.number_of_rates_ - 1,
    )
    let forward_model : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(
      swap_model,
    )
    let caplet_covariance = forward_model.total_covariance(
      state.number_of_rates_ - 1,
    )
    state.caplet_rms_error_ = 0.0
    state.swaption_rms_error_ = 0.0
    state.caplet_max_error_ = -1.0
    state.swaption_max_error_ = -1.0
    for i in 0..<state.number_of_rates_ {
      state.model_swaption_volatilities_[i] = (swaption_covariance[(i, i)] /
      rate_times[i]).sqrt()
      let swaption_error = (state.market_swaption_volatilities_[i] -
      state.model_swaption_volatilities_[i]).abs()
      state.swaption_rms_error_ += swaption_error * swaption_error
      if state.swaption_max_error_ < swaption_error {
        state.swaption_max_error_ = swaption_error
      }
      state.model_caplet_volatilities_[i] = (caplet_covariance[(i, i)] /
      rate_times[i]).sqrt()
      let caplet_error = (state.market_caplet_volatilities_[i] -
      state.model_caplet_volatilities_[i]).abs()
      state.caplet_rms_error_ += caplet_error * caplet_error
      if state.caplet_max_error_ < caplet_error {
        state.caplet_max_error_ = caplet_error
      }
      if i < state.number_of_rates_ - 1 {
        state.used_caplet_volatilities_[i] *= state.market_caplet_volatilities_[i] /
          state.model_caplet_volatilities_[i]
      }
    }
    state.swaption_rms_error_ = (state.swaption_rms_error_ /
    state.number_of_rates_.to_double()).sqrt()
    state.caplet_rms_error_ = (state.caplet_rms_error_ /
    state.number_of_rates_.to_double()).sqrt()
    iterations += 1U
    if !(iterations < max_iterations &&
      state.caplet_rms_error_ > caplet_volatility_tolerance) {
      break
    }
  }
  let final_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
    state.swap_covariance_pseudo_roots_,
    rate_times,
    state.curve_state_.coterminal_swap_rates(),
    displacements,
  )
  state.time_dependent_calibrated_swaption_volatilities_ = []
  for i in 0..<state.number_of_rates_ {
    state.time_dependent_calibrated_swaption_volatilities_.push(
      final_model.time_dependent_volatility(i),
    )
  }
  // The C++ base leaves deformationSize_ to the calibration implementation.
  state.calibrated_ = true
  state.failures_ == 0U
}

///|
impl CTSMMCapletCalibration with fn failures(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.failures_
}

///|
impl CTSMMCapletCalibration with fn deformation_size(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.deformation_size_
}

///|
impl CTSMMCapletCalibration with fn caplet_rms_error(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.caplet_rms_error_
}

///|
impl CTSMMCapletCalibration with fn caplet_max_error(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.caplet_max_error_
}

///|
impl CTSMMCapletCalibration with fn swaption_rms_error(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.swaption_rms_error_
}

///|
impl CTSMMCapletCalibration with fn swaption_max_error(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.swaption_max_error_
}

///|
impl CTSMMCapletCalibration with fn swap_pseudo_roots(self) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  state.swap_covariance_pseudo_roots_.map(root => root.copy())
}

///|
impl CTSMMCapletCalibration with fn swap_pseudo_root(self, i) raise @base.QlError {
  let state = self.base()
  @base.ql_require(state.calibrated_, "not successfully calibrated yet")
  @base.ql_require(
    i >= 0 && i < state.swap_covariance_pseudo_roots_.length(),
    "\{i}is an invalid index, must be less than \{state.swap_covariance_pseudo_roots_.length()}",
  )
  state.swap_covariance_pseudo_roots_[i].copy()
}

///|
impl CTSMMCapletCalibration with fn market_caplet_volatilities(self) {
  self.base().market_caplet_volatilities_.copy()
}

///|
impl CTSMMCapletCalibration with fn model_caplet_volatilities(self) raise @base.QlError {
  @base.ql_require(self.base().calibrated_, "not successfully calibrated yet")
  self.base().model_caplet_volatilities_.copy()
}

///|
impl CTSMMCapletCalibration with fn market_swaption_volatilities(self) {
  self.base().market_swaption_volatilities_.copy()
}

///|
impl CTSMMCapletCalibration with fn model_swaption_volatilities(self) raise @base.QlError {
  @base.ql_require(self.base().calibrated_, "not successfully calibrated yet")
  self.base().model_swaption_volatilities_.copy()
}

///|
impl CTSMMCapletCalibration with fn time_dependent_calibrated_swaption_volatilities(
  self,
  i,
) raise @base.QlError {
  let state = self.base()
  @base.ql_require(
    i >= 0 && i < state.number_of_rates_,
    "index (\{i}) must less than number of rates (\{state.number_of_rates_})",
  )
  // C++ indexes the row directly. Only guard against an absent row.
  @base.ql_require(
    i < state.time_dependent_calibrated_swaption_volatilities_.length(),
    "not successfully calibrated yet",
  )
  state.time_dependent_calibrated_swaption_volatilities_[i].copy()
}

///|
impl CTSMMCapletCalibration with fn time_dependent_uncalibrated_swaption_volatilities(
  self,
  i,
) raise @base.QlError {
  let state = self.base()
  @base.ql_require(
    i >= 0 && i < state.number_of_rates_,
    "index (\{i}) must less than number of rates (\{state.number_of_rates_})",
  )
  state.displaced_swap_variances_[i].volatilities().copy()
}

///|
impl CTSMMCapletCalibration with fn curve_state(self) {
  self.base().curve_state_
}

///|
impl CTSMMCapletCalibration with fn displacements(self) {
  Array::make(self.base().number_of_rates_, self.base().displacement_)
}
