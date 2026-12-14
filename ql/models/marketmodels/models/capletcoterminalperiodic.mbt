// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalperiodic.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalperiodic.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Repeats an unperiodic caplet calibration while scaling the underlying swap
/// variances to fit the periodic coterminal swaption volatilities.
pub fn capletSwaptionPeriodicCalibration(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : &VolatilityInterpolationSpecifier,
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  caplet0_swaption1_priority : Double,
  number_of_factors : Int32,
  period : Int32,
  max_1d_iterations : Int32,
  tolerance_1d : Double,
  max_unperiodic_iterations : Int32,
  tolerance_unperiodic : Double,
  max_period_iterations : Int32,
  period_tolerance : Double,
  deformation_size : @ref.Ref[Double],
  total_swaption_error : @ref.Ref[Double],
  swap_covariance_pseudo_roots : Array[@linear_algebra.Matrix],
  final_scales : Array[Double],
  iterations_done : @ref.Ref[Int32],
  error_improvement : @ref.Ref[Double],
  model_swaption_volatilities : @linear_algebra.Matrix,
) -> Int32 raise @base.QlError {
  let number_of_small_rates = evolution.number_of_rates()
  let number_of_small_steps = evolution.number_of_steps()
  @base.ql_require(
    period > 0,
    "period must be greater than zero in periodic calibration",
  )
  @base.ql_require(
    number_of_small_steps == number_of_small_rates,
    "periodic calibration class requires evolution to the reset of each rate",
  )
  @base.ql_require(
    max_period_iterations > 0,
    "periodic calibration requires at least one period iteration",
  )

  let number_of_big_rates = number_of_small_rates / period
  let offset = number_of_small_rates % period
  @base.ql_require(
    displaced_swap_variances.get_no_big_rates() == number_of_big_rates,
    "mismatch between number of swap variances given and number of rates and period",
  )
  @base.ql_require(
    caplet_volatilities.length() > 0,
    "periodic calibration requires at least one caplet volatility",
  )

  let new_displacements = Array::make(number_of_big_rates, displacement)
  let scaling_factors = Array::make(number_of_big_rates, 1.0)
  displaced_swap_variances.set_last_caplet_vol(
    caplet_volatilities[caplet_volatilities.length() - 1],
  )

  let market_swaption_volatilities = Array::make(number_of_big_rates, 0.0)
  let original_variances = displaced_swap_variances.original_variances()
  for i in 0..<number_of_big_rates {
    market_swaption_volatilities[i] = PiecewiseConstantVariance::total_volatility(
      original_variances[i],
      i,
    )
  }
  let model_swaption_volatilities_values = Array::make(number_of_big_rates, 0.0)
  let mut period_swaption_rms_error = 0.0
  iterations_done.val = 0
  let mut previous_error = 1.0e+10
  let model_swaption_volatilities_matrix = @linear_algebra.Matrix::new(
    max_period_iterations, number_of_big_rates,
  )

  let mut calibration_result = 0
  let mut continue_calibration = true
  while continue_calibration {
    displaced_swap_variances.set_scaling_factors(scaling_factors)
    let unperiodic_calibrator = CTSMMCapletMaxHomogeneityCalibration::new(
      evolution,
      correlation,
      displaced_swap_variances.interpolated_variances(),
      caplet_volatilities,
      curve_state,
      displacement,
      caplet0_swaption1_priority~,
    )
    let calibration_succeeded = CTSMMCapletCalibration::calibrate(
      unperiodic_calibrator,
      number_of_factors.to_uint(),
      max_unperiodic_iterations.to_uint(),
      tolerance_unperiodic,
      inner_max_iterations=max_1d_iterations.to_uint(),
      inner_tolerance=tolerance_1d,
    )
    calibration_result = if calibration_succeeded { 1 } else { 0 }
    let roots = CTSMMCapletCalibration::swap_pseudo_roots(unperiodic_calibrator)
    resize_calibration_output(swap_covariance_pseudo_roots, roots.length())
    for i in 0..<roots.length() {
      swap_covariance_pseudo_roots[i] = roots[i]
    }

    let swap_model = PseudoRootFacade::new(
      swap_covariance_pseudo_roots,
      evolution.rate_times(),
      curve_state.coterminal_swap_rates(),
      Array::make(number_of_small_rates, displacement),
    )
    let forward_model = CotSwapToFwdAdapter::new(swap_model)
    let caplet_total_covariance = @marketmodels.MarketModel::total_covariance(
      forward_model,
      number_of_small_rates - 1,
    )
    ignore(caplet_total_covariance)
    let period_forward_model = FwdPeriodAdapter::new(
      forward_model, period, offset, new_displacements,
    )
    let period_swap_model = FwdToCotSwapAdapter::new(period_forward_model)
    let period_covariance = @marketmodels.MarketModel::total_covariance(
      period_swap_model,
      @marketmodels.MarketModel::number_of_steps(period_swap_model) - 1,
    )

    total_swaption_error.val = 0.0
    for i in 0..<number_of_big_rates {
      let period_evolution = @marketmodels.MarketModel::evolution(
        period_swap_model,
      )
      let period_rate_times = period_evolution.rate_times()
      model_swaption_volatilities_values[i] = (period_covariance[(i, i)] /
      period_rate_times[i]).sqrt()
      let scale = market_swaption_volatilities[i] /
        model_swaption_volatilities_values[i]
      scaling_factors[i] *= scale
      let difference = market_swaption_volatilities[i] -
        model_swaption_volatilities_values[i]
      total_swaption_error.val += difference * difference
    }

    for i in 0..<number_of_big_rates {
      model_swaption_volatilities_matrix.set(
        (iterations_done.val, i),
        model_swaption_volatilities_values[i],
      )
    }
    period_swaption_rms_error = (total_swaption_error.val /
    number_of_big_rates.to_double()).sqrt()
    error_improvement.val = previous_error - period_swaption_rms_error
    previous_error = period_swaption_rms_error

    if error_improvement.val > period_tolerance / 10.0 &&
      period_swaption_rms_error > period_tolerance {
      iterations_done.val += 1
      continue_calibration = iterations_done.val < max_period_iterations
    } else {
      continue_calibration = false
    }
  }

  resize_calibration_output(final_scales, scaling_factors.length())
  for i in 0..<scaling_factors.length() {
    final_scales[i] = scaling_factors[i]
  }
  model_swaption_volatilities.assign(model_swaption_volatilities_matrix)
  ignore(deformation_size)
  calibration_result
}
