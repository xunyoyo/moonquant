///|
test "maximum homogeneity static and inherited calibration entry points agree" {
  let times = [0.5, 1.0, 1.5, 2.0, 2.5]
  let evolution = @marketmodels.EvolutionDescription::new(times)
  let curve = @curvestates.LMMCurveState::new(times)
  curve.set_on_forward_rates([0.03, 0.035, 0.04, 0.045])
  let correlation = @correlations.ExponentialForwardCorrelation::new(times)
  let variances : Array[&@models.PiecewiseConstantVariance] = Array::makei(4, i => {
    @models.PiecewiseConstantAbcdVariance::new(0.0, 0.0, 1.0, 0.2, i, times)
  })
  let correlation_view : &@marketmodels.PiecewiseConstantCorrelation = correlation
  let uncalibrated_roots = Array::makei(4, step => {
    let root = @optimization.rankReducedSqrt(
      correlation_view.correlation(step),
      4,
      1.0,
    )
    for rate in 0..<4 {
      let coefficient = variances[rate].variance(step).sqrt()
      for factor in 0..<4 {
        root[(rate, factor)] = root[(rate, factor)] * coefficient
      }
    }
    root
  })
  let swaps : &@marketmodels.MarketModel = @models.PseudoRootFacade::new(
    uncalibrated_roots,
    times,
    curve.coterminal_swap_rates(),
    Array::make(4, 0.01),
  )
  let forwards : &@marketmodels.MarketModel = @models.CotSwapToFwdAdapter::new(
    swaps,
  )
  let covariance = forwards.total_covariance(3)
  let caplets = Array::makei(4, i => (covariance[(i, i)] / times[i]).sqrt())
  // Match the base calibrator's exact last-caplet precondition.
  caplets[3] = variances[3].total_volatility(3)

  for iterations in [0, 100] {
    let deformation = @ref.Ref::new(-1.0)
    let swap_error = @ref.Ref::new(-1.0)
    let roots = []
    let failures = @models.CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
      evolution, correlation, variances, caplets, curve, 0.01, 1.0, 4, iterations,
      1.0e-10, deformation, swap_error, roots,
    )
    assert_eq(failures, 0U)
    assert_eq(swap_error.val, 0.0)
    assert_true(deformation.val >= 0.0)
    assert_eq(roots.length(), 4)
    let calibrated : &@marketmodels.MarketModel = @models.PseudoRootFacade::new(
      roots,
      times,
      curve.coterminal_swap_rates(),
      Array::make(4, 0.01),
    )
    let calibrated_swaps = calibrated.total_covariance(3)
    let inverse_zed = @linear_algebra.inverse(
      @curvestates.coterminal_swap_zed_matrix(curve, 0.01),
    )
    for i in 0..<4 {
      if i < 3 {
        // The static solve aggregates later rates into w0. The outer
        // calibration loop subsequently corrects the full forward model fit.
        let mut w0 = inverse_zed[(i, i)]
        let w1 = inverse_zed[(i, i + 1)]
        for j in (i + 2)..<4 {
          w0 += inverse_zed[(i, j)]
        }
        let mut approximate_variance = 0.0
        for step in 0..<(i + 1) {
          for factor in 0..<4 {
            let loading = w0 * roots[step][(i, factor)] +
              w1 * roots[step][(i + 1, factor)]
            approximate_variance += loading * loading
          }
        }
        assert_true(
          (approximate_variance - caplets[i] * caplets[i] * times[i]).abs() <
          1.0e-12,
        )
      }
      assert_true(
        ((calibrated_swaps[(i, i)] / times[i]).sqrt() - 0.2).abs() < 1.0e-10,
      )
      for step in (i + 1)..<4 {
        for factor in 0..<4 {
          assert_eq(roots[step][(i, factor)], 0.0)
        }
      }
    }

    let concrete = @models.CTSMMCapletMaxHomogeneityCalibration::new(
      evolution, correlation, variances, caplets, curve, 0.01,
    )
    let calibrator : &@models.CTSMMCapletCalibration = concrete
    let result = Ok(calibrator.swap_pseudo_roots()) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Requirement(_)))
    for _ in 0..<2 {
      assert_true(
        calibrator.calibrate(
          4U,
          1U,
          1.0e-10,
          inner_max_iterations=iterations.to_uint(),
          inner_tolerance=1.0e-10,
        ),
      )
      assert_eq(calibrator.failures(), 0U)
      assert_true(calibrator.swaption_max_error() < 1.0e-10)
      assert_eq(calibrator.deformation_size(), deformation.val)
      let snapshot = calibrator.swap_pseudo_roots()
      for step in 0..<4 {
        assert_true(snapshot[step] == roots[step])
      }
      snapshot[0][(0, 0)] = 99.0
      assert_true(calibrator.swap_pseudo_root(0) == roots[0])
    }
    let outer_tolerance = 1.0e-8
    assert_true(
      calibrator.calibrate(
        4U,
        40U,
        outer_tolerance,
        inner_max_iterations=iterations.to_uint(),
        inner_tolerance=1.0e-10,
      ),
    )
    // calibrate stops on RMS error. Four rates give max error <= 2 * RMS.
    assert_true(calibrator.caplet_rms_error() <= outer_tolerance)
    assert_true(
      calibrator.caplet_max_error() <= 2.0 * outer_tolerance,
      msg="inner iterations \{iterations}, caplet maximum error \{calibrator.caplet_max_error()}, market \{@base.sequence(calibrator.market_caplet_volatilities())}, model \{@base.sequence(calibrator.model_caplet_volatilities())}",
    )
    assert_true(calibrator.swaption_max_error() < 1.0e-10)
  }

  for priority in [-0.01, 1.01] {
    let result = Ok(
      @models.CTSMMCapletMaxHomogeneityCalibration::new(
        evolution,
        correlation,
        variances,
        caplets,
        curve,
        0.01,
        caplet0_swaption1_priority=priority,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Requirement(_)))
  }
}
