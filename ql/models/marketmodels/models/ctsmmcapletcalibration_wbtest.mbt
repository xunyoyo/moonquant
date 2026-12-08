// Regression coverage for protected calibration state across solver iterations.

///|
struct CTSMMCalibrationVariance {
  rate_times : Array[Double]
  variances : Array[Double]
  volatilities : Array[Double]
}

///|
pub impl PiecewiseConstantVariance for CTSMMCalibrationVariance with fn rate_times(
  self,
) {
  self.rate_times
}

///|
pub impl PiecewiseConstantVariance for CTSMMCalibrationVariance with fn variances(
  self,
) {
  self.variances
}

///|
pub impl PiecewiseConstantVariance for CTSMMCalibrationVariance with fn volatilities(
  self,
) {
  self.volatilities
}

///|
struct IterativeCTSMMCalibration {
  state : CTSMMCapletCalibrationBase
  saved_targets : Array[Double]
  mut calls : Int32
  observed_targets : Array[Double]
  second_iteration_states : Array[Array[Double]]
}

///|
pub impl CTSMMCapletCalibration for IterativeCTSMMCalibration with fn base(self) {
  self.state
}

///|
pub impl CTSMMCapletCalibration for IterativeCTSMMCalibration with fn calibration_impl(
  self,
  _number_of_factors,
  _inner_max_iterations,
  _inner_tolerance,
) raise @base.QlError {
  self.calls += 1
  let prior_roots = self.state.swap_covariance_pseudo_roots()
  self.observed_targets.push(self.saved_targets[0])
  if self.calls % 2 == 0 {
    let prior_caplet_volatilities = self.state.model_caplet_volatilities()
    let prior_swaption_volatilities = self.state.model_swaption_volatilities()
    self.second_iteration_states.push([
      self.state.failures().to_double(),
      self.state.deformation_size(),
      self.state.caplet_rms_error(),
      self.state.caplet_max_error(),
      self.state.swaption_rms_error(),
      self.state.swaption_max_error(),
      prior_roots[0][(0, 0)],
      prior_caplet_volatilities[0],
      prior_swaption_volatilities[0],
      self.saved_targets[0],
    ])
  } else {
    self.saved_targets[0] = 0.3
  }
  self.state.set_deformation_size(0.125)
  self.state.set_swap_covariance_pseudo_roots([
    @linear_algebra.Matrix::from_rows([[0.25], [0.0]]),
    @linear_algebra.Matrix::from_rows([[0.0], [0.25]]),
  ])
  if self.calls % 2 == 1 {
    1U
  } else {
    0U
  }
}

///|
test "CTSMM calibration preserves saved working target references across runs" {
  let rate_times = [1.0, 2.0, 3.0]
  let evolution = @marketmodels.EvolutionDescription::new(rate_times)
  let curve_state = @curvestates.LMMCurveState::new(rate_times)
  curve_state.set_on_forward_rates([0.04, 0.04])
  let correlation = @correlations.ExponentialForwardCorrelation::new(rate_times)
  let last_volatility = (0.125 / 2.0).sqrt()
  let variance : &PiecewiseConstantVariance = CTSMMCalibrationVariance::{
    rate_times,
    variances: [0.0625, 0.0625],
    volatilities: [0.25, 0.25],
  }
  let state = CTSMMCapletCalibrationBase::new(
    evolution,
    correlation,
    [variance, variance],
    [0.5, last_volatility],
    curve_state,
    0.0,
  )
  let saved_targets = state.used_caplet_volatilities()
  let concrete = IterativeCTSMMCalibration::{
    state,
    saved_targets,
    calls: 0,
    observed_targets: [],
    second_iteration_states: [],
  }
  let calibration : &CTSMMCapletCalibration = concrete
  assert_true(calibration.calibrate(1U, 2U, 0.0))
  assert_eq(concrete.calls, 2)
  assert_eq(concrete.second_iteration_states.length(), 1)
  assert_eq(concrete.second_iteration_states[0][0], 1.0)
  assert_eq(concrete.second_iteration_states[0][1], 0.125)
  assert_eq(concrete.second_iteration_states[0][6], 0.25)
  assert_true(concrete.second_iteration_states[0][2] < 1.0e300)
  assert_true(concrete.second_iteration_states[0][3] < 1.0e300)
  assert_true(concrete.second_iteration_states[0][4] < 1.0e300)
  assert_true(concrete.second_iteration_states[0][5] < 1.0e300)
  assert_true(
    (concrete.second_iteration_states[0][9] -
    0.3 * 0.5 / concrete.second_iteration_states[0][7]).abs() <
    1.0e-14,
  )

  assert_true(calibration.calibrate(1U, 2U, 0.0))
  assert_eq(concrete.calls, 4)
  assert_eq(concrete.second_iteration_states.length(), 2)
  assert_eq(concrete.observed_targets[0], 0.5)
  assert_eq(concrete.observed_targets[2], 0.5)
  assert_true(
    (concrete.observed_targets[1] -
    0.3 * 0.5 / concrete.second_iteration_states[0][7]).abs() <
    1.0e-14,
  )
  assert_true(
    (concrete.observed_targets[3] -
    0.3 * 0.5 / concrete.second_iteration_states[1][7]).abs() <
    1.0e-14,
  )
}
