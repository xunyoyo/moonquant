// Ported from QuantLib v1.44 ql/models/equity/hestonslvfdmmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/hestonslvfdmmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
fn fdm_test_params(
  transform : @fdmodels.TransformationType,
) -> HestonSLVFokkerPlanckFdmParams {
  {
    x_grid: 101,
    v_grid: 21,
    t_max_steps_per_year: 365,
    t_min_steps_per_year: 365,
    t_step_number_decay: 3.0,
    n_rannacher_time_steps: 2,
    prediction_corretion_steps: 2,
    x0_density: 0.1,
    local_vol_eps_prob: 1.0e-4,
    max_integration_iterations: 10000,
    v_lower_eps: 1.0e-5,
    v_upper_eps: 1.0e-5,
    v_min: 0.0000025,
    v0_density: 1.0,
    v_lower_bound_density: 0.1,
    v_upper_bound_density: 0.9,
    leverage_fct_prop_eps: 1.0e-5,
    greens_algorithm: @fdmodels.Gaussian,
    trafo_type: transform,
    scheme_desc: @fdsolvers.FdmSchemeDesc::modified_craig_sneyd(),
  }
}

///|
fn fdm_test_model(
  params : HestonSLVFokkerPlanckFdmParams,
  days~ : Int32 = 2,
  mandatory_dates~ : ArrayView[@time.Date] = [],
  logging~ : Bool = true,
) -> HestonSLVFDMModel raise {
  let today = @time.Date::new(2025, 1, 1)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    @quotes.make_quote_handle(0.01),
  )
  let rates : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(c => {
      @observe.Observable::node(c)
    },
  )
  rates.link_to(Some(curve))
  let heston_model = HestonModel::new(
    @heston.HestonProcess::new(
      rates,
      rates,
      @quotes.make_quote_handle(100.0),
      0.04,
      2.0,
      0.04,
      0.3,
      -0.5,
    ),
  )
  let models : @observe.Handle[HestonModel] = @observe.Handle::new(m => {
    @observe.Observable::node(m)
  })
  models.link_to(Some(heston_model))
  let local_vol : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::new(
    today,
    0.2,
    @curvebase.TermStructure::day_counter(curve),
  )
  let vols : @observe.Handle[&@equityfx.LocalVolTermStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  vols.link_to(Some(local_vol))
  HestonSLVFDMModel::new(
    vols,
    models,
    today.add_days(days),
    params,
    logging~,
    mandatory_dates~,
    mixing_factor=0.75,
  )
}

///|
test "Heston FDM corrections evolve one interval from the original density" {
  for transform in [@fdmodels.Plain, @fdmodels.Log, @fdmodels.Power] {
    let params = fdm_test_params(transform)
    let model = fdm_test_model(params)
    let entries = model.log_entries() catch {
      @base.QlError::Requirement(message) => fail(message)
      _ => fail("unexpected calculation error")
    }
    assert_eq(entries.length(), 2)
    assert_true(entries[1].t > entries[0].t)
    let surface = model.model_base.leverage_function.unwrap()
    let initial_surface_leverage = @equityfx.LocalVolTermStructure::local_vol_time(
      surface, 0.0, 100.0,
    ) catch {
      @base.QlError::Requirement(message) => fail(message)
      _ => fail("unexpected surface query error")
    }
    assert_true((initial_surface_leverage - 1.0).abs() < 1.0e-14)
  }
}

///|
test "Heston FDM density reshaping preserves bilinear values and normalization" {
  let old = @fdgrid.FdmMesherComposite::two(
    @fdgrid.Predefined1dMesher::new([0.0, 1.0, 2.0]),
    @fdgrid.Predefined1dMesher::new([1.0, 2.0, 3.0]),
  )
  let next = @fdgrid.FdmMesherComposite::two(
    @fdgrid.Predefined1dMesher::new([-0.5, 0.5, 2.5]),
    @fdgrid.Predefined1dMesher::new([0.5, 1.5, 3.5]),
  )
  let density = @linear_algebra.QlArray::from_iter(
    [1.0, 2.0, 3.0, 2.0, 3.0, 4.0, 3.0, 4.0, 5.0].iter(),
  )
  let reshaped = reshape_heston_density(density, old, next)
  for i in 0..<reshaped.length() {
    assert_eq(reshaped[i], if i == 4 { 2.0 } else { 0.0 })
  }
  for transform in [@fdmodels.Plain, @fdmodels.Log, @fdmodels.Power] {
    let scaled = rescale_heston_density(density, old, transform, 1.5)
    assert_true(
      (integrate_heston_density(scaled, old, transform, 1.5) - 1.0).abs() <
      1.0e-14,
    )
    assert_eq(density[0], 1.0)
  }
}

///|
test "Heston FDM log access recalculates frozen models and returns copied data" {
  let model = fdm_test_model(fdm_test_params(@fdmodels.Log))
  @observe.LazyObjectBehavior::freeze(model)
  assert_true(model.leverage_function() is None)
  let first = model.log_entries()
  assert_eq(first.length(), 2)
  assert_true(model.leverage_function() is Some(_))
  assert_false(@observe.LazyObjectBehavior::is_calculated(model))
  let saved = model.model_base.log_entries[0].prob[0]
  first[0].prob[0] = -1000.0
  for i in 0..<first.length() {
    let returned_mesher = first[i].mesher.get_fdm1d_meshers()[0]
    let returned_base = @fdgrid.Fdm1dMesher::base(returned_mesher)
    let original_location = @fdgrid.Fdm1dMesherBase::location(returned_base, 0)
    @fdgrid.Fdm1dMesherBase::set_location(
      returned_base,
      0,
      original_location + 10000.0,
    )
    let internal_mesher = model.model_base.log_entries[i].mesher.get_fdm1d_meshers()[0]
    let internal_base = @fdgrid.Fdm1dMesher::base(internal_mesher)
    assert_eq(
      @fdgrid.Fdm1dMesherBase::location(internal_base, 0),
      original_location,
    )
  }
  first.clear()
  assert_eq(model.model_base.log_entries.length(), 2)
  assert_eq(model.model_base.log_entries[0].prob[0], saved)
  let old_surface = model.model_base.leverage_function.unwrap()
  let second = model.log_entries()
  assert_eq(second.length(), 2)
  assert_false(
    physical_equal(old_surface, model.model_base.leverage_function.unwrap()),
  )
  @observe.LazyObjectBehavior::unfreeze(model)
  let cached = model.leverage_function().unwrap()
  assert_true(physical_equal(cached, model.leverage_function().unwrap()))
  let day_counter = @curvebase.TermStructure::day_counter(model.local_vol())
  model.model_base.local_vol.link_to(
    Some(
      @equityfx.LocalConstantVol::new(
        @time.Date::new(2025, 1, 1),
        0.3,
        day_counter,
      ),
    ),
  )
  let updated = model.leverage_function().unwrap()
  assert_false(physical_equal(cached, updated))
  assert_true(
    (@equityfx.LocalVolTermStructure::local_vol_time(updated, 0.0, 100.0) - 1.5).abs() <
    1.0e-14,
  )
}

///|
test "Heston FDM preserves calibration date and scheme errors" {
  let bad_date = fdm_test_model(fdm_test_params(@fdmodels.Log), days=0)
  let result = Ok(bad_date.leverage_function()) catch { _ => Err(()) }
  assert_true(result is Err(_))
  let mandatory = fdm_test_model(fdm_test_params(@fdmodels.Log), mandatory_dates=[
    @time.Date::new(2025, 1, 2),
  ])
  let result = Ok(mandatory.leverage_function()) catch { _ => Err(()) }
  assert_true(result is Err(_))
  let params = {
    ..fdm_test_params(@fdmodels.Log),
    n_rannacher_time_steps: 0,
    scheme_desc: @fdsolvers.FdmSchemeDesc::crank_nicolson(),
  }
  let unsupported = fdm_test_model(params)
  let result = Ok(unsupported.leverage_function()) catch { _ => Err(()) }
  assert_true(result is Err(_))
}
