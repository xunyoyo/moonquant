// Ported from QuantLib v1.44 ql/models/equity/hestonslvfdmmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/hestonslvfdmmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Parameters controlling the finite-difference calibration of a Heston SLV
/// leverage surface.
pub(all) struct HestonSLVFokkerPlanckFdmParams {
  x_grid : Int32
  v_grid : Int32
  t_max_steps_per_year : Int32
  t_min_steps_per_year : Int32
  t_step_number_decay : Double
  n_rannacher_time_steps : Int32
  prediction_corretion_steps : Int32
  x0_density : Double
  local_vol_eps_prob : Double
  max_integration_iterations : Int32
  v_lower_eps : Double
  v_upper_eps : Double
  v_min : Double
  v0_density : Double
  v_lower_bound_density : Double
  v_upper_bound_density : Double
  leverage_fct_prop_eps : Double
  greens_algorithm : @fdmodels.Algorithm
  trafo_type : @fdmodels.TransformationType
  scheme_desc : @fdsolvers.FdmSchemeDesc
}

///|
/// A probability density snapshot produced by the forward solver.
pub(all) struct LogEntry {
  t : Double
  prob : @linear_algebra.QlArray
  mesher : @fdgrid.FdmMesherComposite
}

///|
/// Shared state corresponding to the protected members of QuantLib's model.
pub struct HestonSLVFDMModelBase {
  pub local_vol : @observe.Handle[&@equityfx.LocalVolTermStructure]
  pub heston_model : @observe.Handle[HestonModel]
  pub end_date : @time.Date
  pub params : HestonSLVFokkerPlanckFdmParams
  pub mandatory_dates : Array[@time.Date]
  pub mixing_factor : Double
  pub mut leverage_function : &@equityfx.LocalVolTermStructure?
  pub logging : Bool
  pub mut log_entries : Array[LogEntry]
}

///|
pub struct HestonSLVFDMModel {
  lazy_base : @observe.LazyObjectBase
  model_base : HestonSLVFDMModelBase
}

///|
fn heston_min(left : Double, right : Double) -> Double {
  if right < left {
    right
  } else {
    left
  }
}

///|
fn heston_max(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
priv enum HestonForwardScheme {
  Douglas(@schemes.DouglasScheme)
  CraigSneyd(@schemes.CraigSneydScheme)
  ModifiedCraigSneyd(@schemes.ModifiedCraigSneydScheme)
  ImplicitEuler(@schemes.ImplicitEulerScheme)
  ExplicitEuler(@schemes.ExplicitEulerScheme)
  Hundsdorfer(@schemes.HundsdorferScheme)
}

///|
fn HestonForwardScheme::set_step(
  self : HestonForwardScheme,
  dt : Double,
) -> Unit {
  match self {
    Douglas(scheme) => scheme.set_step(dt)
    CraigSneyd(scheme) => scheme.set_step(dt)
    ModifiedCraigSneyd(scheme) => scheme.set_step(dt)
    ImplicitEuler(scheme) => scheme.set_step(dt)
    ExplicitEuler(scheme) => scheme.set_step(dt)
    Hundsdorfer(scheme) => scheme.set_step(dt)
  }
}

///|
fn HestonForwardScheme::step(
  self : HestonForwardScheme,
  values : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  match self {
    Douglas(scheme) => scheme.step(values, t)
    CraigSneyd(scheme) => scheme.step(values, t)
    ModifiedCraigSneyd(scheme) => scheme.step(values, t)
    ImplicitEuler(scheme) => scheme.step(values, t)
    ExplicitEuler(scheme) => scheme.step(values, t)
    Hundsdorfer(scheme) => scheme.step(values, t)
  }
}

///|
fn make_heston_forward_scheme(
  desc : @fdsolvers.FdmSchemeDesc,
  op : &@fdgrid.FdmLinearOpComposite,
) -> HestonForwardScheme raise @base.QlError {
  match desc.type_() {
    @fdsolvers.FdmSchemeType::DouglasType =>
      Douglas(@schemes.DouglasScheme::new(desc.theta(), op))
    @fdsolvers.FdmSchemeType::CraigSneydType =>
      CraigSneyd(@schemes.CraigSneydScheme::new(desc.theta(), desc.mu(), op))
    @fdsolvers.FdmSchemeType::ModifiedCraigSneydType =>
      ModifiedCraigSneyd(
        @schemes.ModifiedCraigSneydScheme::new(desc.theta(), desc.mu(), op),
      )
    @fdsolvers.FdmSchemeType::ImplicitEulerType =>
      ImplicitEuler(@schemes.ImplicitEulerScheme::new(op))
    @fdsolvers.FdmSchemeType::ExplicitEulerType =>
      ExplicitEuler(@schemes.ExplicitEulerScheme::new(op))
    @fdsolvers.FdmSchemeType::HundsdorferType =>
      Hundsdorfer(@schemes.HundsdorferScheme::new(desc.theta(), desc.mu(), op))
    _ => @base.ql_fail("Unknown scheme type")
  }
}

///|
fn integrate_heston_density(
  probability : @linear_algebra.QlArray,
  mesher : @fdgrid.FdmMesherComposite,
  trafo_type : @fdmodels.TransformationType,
  alpha : Double,
) -> Double raise {
  let density = if trafo_type == @fdmodels.Power {
    let transformed = probability.copy()
    let layout = mesher.layout()
    let iter = layout.begin()
    let end = layout.end()
    while iter != end {
      let i = iter.index()
      transformed[i] = probability[i] *
        @core_math.pow(mesher.location(iter, 1), alpha - 1.0)
      iter.next()
    }
    transformed
  } else {
    probability
  }
  @fdgrid.FdmMesherIntegral::new(mesher, (x, y) => {
    @integrals.DiscreteSimpsonIntegral::call(
      @integrals.DiscreteSimpsonIntegral::new(),
      x,
      y,
    )
  }).integrate(density)
}

///|
fn rescale_heston_density(
  probability : @linear_algebra.QlArray,
  mesher : @fdgrid.FdmMesherComposite,
  trafo_type : @fdmodels.TransformationType,
  alpha : Double,
) -> @linear_algebra.QlArray raise {
  probability.div_scalar(
    integrate_heston_density(probability, mesher, trafo_type, alpha),
  )
}

///|
fn make_variance_mesher(
  rnd : @densities.SquareRootProcessRNDCalculator,
  t0 : Double,
  t1 : Double,
  grid_size : Int32,
  v0 : Double,
  params : HestonSLVFokkerPlanckFdmParams,
) -> &@fdgrid.Fdm1dMesher raise {
  let mut lower : Double = @base.null()
  let mut upper : Double = -@base.null()
  for i in 0..<=10 {
    let t = t0 + i.to_double() / 10.0 * (t1 - t0)
    lower = heston_min(lower, rnd.invcdf(params.v_lower_eps, t))
    upper = heston_max(upper, rnd.invcdf(1.0 - params.v_upper_eps, t))
  }
  lower = heston_max(lower, params.v_min)
  match params.trafo_type {
    @fdmodels.Log => {
      lower = @core_math.ln(lower)
      upper = @core_math.ln(upper)
      let center = @core_math.ln(v0)
      let points = [
        (lower, params.v_lower_bound_density, false),
        (center, params.v0_density, true),
        (upper, params.v_upper_bound_density, false),
      ]
      @fdgrid.Concentrating1dMesher::with_points(
        lower, upper, grid_size, points,
      )
    }
    @fdmodels.Plain | @fdmodels.Power => {
      let points = [
        (lower, params.v_lower_bound_density, false),
        (v0, params.v0_density, true),
        (upper, params.v_upper_bound_density, false),
      ]
      @fdgrid.Concentrating1dMesher::with_points(
        lower, upper, grid_size, points,
      )
    }
  }
}

///|
fn reshape_heston_density(
  probability : @linear_algebra.QlArray,
  old_mesher : @fdgrid.FdmMesherComposite,
  new_mesher : @fdgrid.FdmMesherComposite,
) -> @linear_algebra.QlArray raise {
  let old_layout = old_mesher.layout()
  let new_layout = new_mesher.layout()
  @base.ql_require(
    old_layout.size() == new_layout.size() &&
    old_layout.size() == probability.length(),
    "inconsistent mesher or vector size given",
  )
  let old_meshers = old_mesher.get_fdm1d_meshers()
  let new_meshers = new_mesher.get_fdm1d_meshers()
  let old_x = old_meshers[0].locations()
  let old_v = old_meshers[1].locations()
  let values = @linear_algebra.Matrix::new(old_v.length(), old_x.length())
  for v_idx in 0..<old_v.length() {
    for x_idx in 0..<old_x.length() {
      values.set((v_idx, x_idx), probability[x_idx + v_idx * old_x.length()])
    }
  }
  let interpolation = @interpolations.BilinearInterpolation::new(
    old_x, old_v, values,
  )
  let result = @linear_algebra.QlArray::new(probability.length())
  let iter = new_layout.begin()
  let end = new_layout.end()
  let new_x = new_meshers[0].locations()
  let new_v = new_meshers[1].locations()
  while iter != end {
    let x_idx = iter.coordinates()[0]
    let v_idx = iter.coordinates()[1]
    let x = new_x[x_idx]
    let v = new_v[v_idx]
    result[iter.index()] = if x < old_x[0] ||
      x > old_x[old_x.length() - 1] ||
      v < old_v[0] ||
      v > old_v[old_v.length() - 1] {
      0.0
    } else {
      interpolation.call(x, v)
    }
    iter.next()
  }
  result
}

///|
pub fn HestonSLVFDMModelBase::new(
  local_vol : @observe.Handle[&@equityfx.LocalVolTermStructure],
  heston_model : @observe.Handle[HestonModel],
  end_date : @time.Date,
  params : HestonSLVFokkerPlanckFdmParams,
  logging : Bool,
  mandatory_dates : Array[@time.Date],
  mixing_factor : Double,
) -> HestonSLVFDMModelBase {
  {
    local_vol,
    heston_model,
    end_date,
    params,
    mandatory_dates,
    mixing_factor,
    leverage_function: None,
    logging,
    log_entries: [],
  }
}

///|
/// Creates a lazy finite-difference leverage calibration model.
pub fn HestonSLVFDMModel::new(
  local_vol : @observe.Handle[&@equityfx.LocalVolTermStructure],
  heston_model : @observe.Handle[HestonModel],
  end_date : @time.Date,
  params : HestonSLVFokkerPlanckFdmParams,
  logging~ : Bool = false,
  mandatory_dates~ : ArrayView[@time.Date] = [],
  mixing_factor~ : Double = 1.0,
) -> HestonSLVFDMModel raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  ignore(lazy_base.node().register_with(@observe.Observable::node(local_vol)))
  ignore(
    lazy_base.node().register_with(@observe.Observable::node(heston_model)),
  )
  {
    lazy_base,
    model_base: HestonSLVFDMModelBase::new(
      local_vol,
      heston_model,
      end_date,
      params,
      logging,
      mandatory_dates.to_owned(),
      mixing_factor,
    ),
  }
}

///|
pub fn HestonSLVFDMModel::heston_process(
  self : HestonSLVFDMModel,
) -> @heston.HestonProcess raise @base.QlError {
  self.model_base.heston_model.get().process()
}

///|
pub fn HestonSLVFDMModel::local_vol(
  self : HestonSLVFDMModel,
) -> &@equityfx.LocalVolTermStructure raise @base.QlError {
  self.model_base.local_vol.get()
}

///|
pub fn HestonSLVFDMModel::leverage_function(
  self : HestonSLVFDMModel,
) -> &@equityfx.LocalVolTermStructure? raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.model_base.leverage_function
}

///|
fn snapshot_heston_mesher(
  mesher : @fdgrid.FdmMesherComposite,
) -> @fdgrid.FdmMesherComposite {
  let source_meshers = mesher.get_fdm1d_meshers()
  let snapshots : Array[&@fdgrid.Fdm1dMesher] = []
  for source in source_meshers {
    let snapshot = @fdgrid.Fdm1dMesherBase::new(source.size())
    for i in 0..<source.size() {
      snapshot.set_location(i, source.location(i))
      snapshot.set_dplus(i, source.dplus(i))
      snapshot.set_dminus(i, source.dminus(i))
    }
    let snapshot_mesher : &@fdgrid.Fdm1dMesher = snapshot
    snapshots.push(snapshot_mesher)
  }
  @fdgrid.FdmMesherComposite::new(snapshots)
}

///|
pub fn HestonSLVFDMModel::log_entries(
  self : HestonSLVFDMModel,
) -> Array[LogEntry] raise {
  // QuantLib calls the calculation hook directly, including on frozen models.
  @observe.LazyObjectBehavior::perform_calculations(self)
  // Return independent snapshots of the list, density, and writable meshers (K0033).
  self.model_base.log_entries.map(entry => {
    t: entry.t,
    prob: entry.prob.copy(),
    mesher: snapshot_heston_mesher(entry.mesher),
  })
}

///|
pub impl @observe.Observable for HestonSLVFDMModel with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for HestonSLVFDMModel with fn base(self) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for HestonSLVFDMModel with fn perform_calculations(
  self,
) raise {
  let model = self.model_base
  model.log_entries = []
  let heston_process = self.heston_process()
  let spot_quote = heston_process.s0().get()
  let spot = spot_quote.value()
  let risk_free = heston_process.risk_free_rate().get()
  let dividend = heston_process.dividend_yield().get()
  let v0 = heston_process.v0()
  let kappa = heston_process.kappa()
  let theta = heston_process.theta()
  let sigma = heston_process.sigma()
  let mixed_sigma = model.mixing_factor * sigma
  let alpha = 2.0 * kappa * theta / (mixed_sigma * mixed_sigma)
  let x_grid = model.params.x_grid
  let v_grid = model.params.v_grid
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let maturity = day_counter.year_fraction(reference_date, model.end_date)
  @base.ql_require(
    reference_date < model.end_date,
    "reference date must be smaller than final calibration date",
  )
  let local_vol = model.local_vol.get()
  @base.ql_require(
    @curvebase.TermStructure::max_time(local_vol) >= maturity,
    "final calibration maturity exceeds local volatility surface",
  )
  @base.ql_require(
    model.params.t_max_steps_per_year > 0,
    "maximum time steps per year must be positive",
  )
  @base.ql_require(
    model.params.t_min_steps_per_year > 0,
    "minimum time steps per year must be positive",
  )
  let max_dt = 1.0 / model.params.t_max_steps_per_year.to_double()
  let min_dt = 1.0 / model.params.t_min_steps_per_year.to_double()
  let times = [0.0]
  let mut t_index = 0.0
  while t_index < maturity {
    let decay = @core_math.exp(-model.params.t_step_number_decay * t_index)
    let dt = max_dt * decay + min_dt * (1.0 - decay)
    t_index = heston_min(t_index + dt, maturity)
    times.push(t_index)
  }
  for mandatory_date in model.mandatory_dates {
    times.push(day_counter.year_fraction(reference_date, mandatory_date))
  }
  let time_grid = @lattice.TimeGrid::from_iter(times.iter())
  let local_vol_rnd = @fdmodels.LocalVolRNDCalculator::with_time_grid(
    spot_quote,
    risk_free,
    dividend,
    local_vol,
    time_grid,
    x_grid~,
    x0_density=model.params.x0_density,
    eps=model.params.local_vol_eps_prob,
    max_iter=model.params.max_integration_iterations,
  )
  let rescale_steps = local_vol_rnd.rescale_time_steps()
  let variance_rnd = @densities.SquareRootProcessRNDCalculator::new(
    v0, kappa, theta, mixed_sigma,
  )
  let x_meshers : Array[&@fdgrid.Fdm1dMesher] = []
  let variance_meshers : Array[&@fdgrid.Fdm1dMesher] = []
  x_meshers.push(local_vol_rnd.mesher(0.0))
  variance_meshers.push(
    @fdgrid.Predefined1dMesher::new(Array::make(v_grid, v0)),
  )
  let mut rescale_index = 0
  for i in 1..<time_grid.size() {
    x_meshers.push(local_vol_rnd.mesher(time_grid.at(i)))
    if rescale_index < rescale_steps.length() &&
      i == rescale_steps[rescale_index] {
      rescale_index += 1
      let lower_time = time_grid.at(rescale_steps[rescale_index - 1])
      let upper_time = if rescale_index < rescale_steps.length() {
        time_grid.at(rescale_steps[rescale_index])
      } else {
        time_grid.back()
      }
      variance_meshers.push(
        make_variance_mesher(
          variance_rnd,
          lower_time,
          upper_time,
          v_grid,
          v0,
          model.params,
        ),
      )
    } else {
      variance_meshers.push(variance_meshers[variance_meshers.length() - 1])
    }
  }
  let mut mesher = @fdgrid.FdmMesherComposite::two(
    x_meshers[1],
    variance_meshers[1],
  )
  let initial_leverage = @equityfx.LocalVolTermStructure::local_vol_time(
      local_vol, 0.0, spot,
    ) /
    v0.sqrt()
  let leverage_values = @linear_algebra.Matrix::new(x_grid, time_grid.size())
  for row in 0..<x_grid {
    leverage_values.set((row, 0), initial_leverage)
    leverage_values.set((row, 1), initial_leverage)
  }
  let strikes = Array(capacity=time_grid.size())
  for i in 0..<time_grid.size() {
    let x = x_meshers[i].locations()
    strikes.push(
      if x[0] == x[x.length() - 1] {
        Array::make(x_grid, @core_math.exp(x[0]))
      } else {
        Array::makei(x_grid, j => @core_math.exp(x[j]))
      },
    )
  }
  let surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date, times, strikes, leverage_values, day_counter,
  )
  let surface_as_local_vol : &@equityfx.LocalVolTermStructure = surface
  let mut op : &@fdgrid.FdmLinearOpComposite = @fdmodels.FdmHestonFwdOp::new(
    mesher,
    heston_process,
    type_=model.params.trafo_type,
    leverage_fct=Some(surface_as_local_vol),
    mixing_factor=model.mixing_factor,
  )
  let mut probability = @fdmodels.FdmHestonGreensFct::new(
    mesher,
    heston_process,
    model.params.trafo_type,
    l0=initial_leverage,
  ).get(time_grid.at(1), model.params.greens_algorithm)
  if model.logging {
    model.log_entries.push({
      t: time_grid.at(1),
      prob: probability.copy(),
      mesher,
    })
  }
  for i in 2..<times.length() {
    let t = time_grid.at(i)
    let dt = t - time_grid.at(i - 1)
    let active_x = mesher.get_fdm1d_meshers()[0]
    let active_v = mesher.get_fdm1d_meshers()[1]
    if !physical_equal(active_x, x_meshers[i]) ||
      !physical_equal(active_v, variance_meshers[i]) {
      let next_mesher = @fdgrid.FdmMesherComposite::two(
        x_meshers[i],
        variance_meshers[i],
      )
      probability = reshape_heston_density(probability, mesher, next_mesher)
      mesher = next_mesher
      probability = rescale_heston_density(
        probability,
        mesher,
        model.params.trafo_type,
        alpha,
      )
      op = @fdmodels.FdmHestonFwdOp::new(
        mesher,
        heston_process,
        type_=model.params.trafo_type,
        leverage_fct=Some(surface_as_local_vol),
        mixing_factor=model.mixing_factor,
      )
    }
    let mut next_probability = probability.copy()
    let x_values = Array::makei(x_grid, j => {
      @core_math.exp(x_meshers[i].location(j))
    })
    let v_values = variance_meshers[i].locations()
    for _ in 0..<model.params.prediction_corretion_steps {
      let scheme_desc = if i < model.params.n_rannacher_time_steps + 2 {
        @fdsolvers.FdmSchemeDesc::implicit_euler()
      } else {
        model.params.scheme_desc
      }
      let scheme = make_heston_forward_scheme(scheme_desc, op)
      let predicted_probability = next_probability
      let linear = @interpolations.InterpolationFactory::with_update_flag(fn(
        x,
        y,
        update,
      ) raise @base.QlError {
        @interpolations.LinearInterpolation::new(x, y, update~)
      })
      for j in 0..<x_grid {
        let slice = @linear_algebra.QlArray::new(v_grid)
        for k in 0..<v_grid {
          slice[k] = predicted_probability[j + k * x_grid]
        }
        let p_integrand = Array::makei(v_grid, k => {
          if model.params.trafo_type == @fdmodels.Power {
            slice[k] * @core_math.pow(v_values[k], alpha - 1.0)
          } else {
            slice[k]
          }
        })
        let vp_integrand = Array::makei(v_grid, k => {
          let variance = if model.params.trafo_type == @fdmodels.Log {
            @core_math.exp(v_values[k])
          } else if model.params.trafo_type == @fdmodels.Power {
            @core_math.pow(v_values[k], alpha)
          } else {
            v_values[k]
          }
          variance * slice[k]
        })
        let variance_axis = @linear_algebra.QlArray::from_iter(v_values.iter())
        let integral = @integrals.DiscreteSimpsonIntegral::new()
        let p_integral = @integrals.DiscreteSimpsonIntegral::call(
          integral,
          variance_axis,
          @linear_algebra.QlArray::from_iter(p_integrand.iter()),
        )
        let vp_integral = @integrals.DiscreteSimpsonIntegral::call(
          integral,
          variance_axis,
          @linear_algebra.QlArray::from_iter(vp_integrand.iter()),
        )
        let scale = p_integral / vp_integral
        let target_vol = @equityfx.LocalVolTermStructure::local_vol_time(
          local_vol,
          t,
          x_values[j],
        )
        let raw_leverage = if scale >= 0.0 {
          target_vol * scale.sqrt()
        } else {
          1.0
        }
        leverage_values.set(
          (j, i),
          heston_min(50.0, heston_max(0.001, raw_leverage)),
        )
        surface.set_interpolation(linear)
      }
      let lower_spot = heston_max(
        x_values[0],
        @core_math.exp(
          local_vol_rnd.invcdf(model.params.leverage_fct_prop_eps, t),
        ),
      )
      let upper_spot = heston_min(
        x_values[x_grid - 1],
        @core_math.exp(
          local_vol_rnd.invcdf(1.0 - model.params.leverage_fct_prop_eps, t),
        ),
      )
      let lower_leverage = @equityfx.LocalVolTermStructure::local_vol_time(
        surface, t, lower_spot,
      )
      let upper_leverage = @equityfx.LocalVolTermStructure::local_vol_time(
        surface, t, upper_spot,
      )
      for j in 0..<x_grid {
        if x_values[j] < lower_spot {
          leverage_values.set((j, i), lower_leverage)
        } else if x_values[j] > upper_spot {
          leverage_values.set((j, i), upper_leverage)
        } else {
          @base.ql_require(
            !@base.is_null(leverage_values[(j, i)]),
            "internal error",
          )
        }
      }
      surface.set_interpolation(linear)
      // Each correction estimates leverage from the latest prediction and
      // evolves the same start-of-step density over exactly one time interval.
      next_probability = probability.copy()
      scheme.set_step(dt)
      scheme.step(next_probability, t)
    }
    probability = next_probability
    probability = rescale_heston_density(
      probability,
      mesher,
      model.params.trafo_type,
      alpha,
    )
    if model.logging {
      model.log_entries.push({ t, prob: probability.copy(), mesher, })
    }
  }
  model.leverage_function = Some(surface_as_local_vol)
}
