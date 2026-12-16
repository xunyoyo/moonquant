// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/localvolrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/localvolrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Risk-neutral density obtained by evolving the local-volatility forward equation.
pub struct LocalVolRNDCalculator {
  priv x_grid : Int32
  priv t_grid : Int32
  priv x0_density : Double
  priv local_vol_prob_eps : Double
  priv max_iter : Int32
  priv gaussian_step_size : Double
  priv spot : &@quotes.Quote
  priv local_vol : &@equityfx.LocalVolTermStructure
  priv r_ts : &@yield.YieldTermStructure
  priv q_ts : &@yield.YieldTermStructure
  priv time_grid : @lattice.TimeGrid
  priv meshers : Array[&@grid.Fdm1dMesher]
  priv probabilities : @linear_algebra.Matrix
  priv mut rescaled_time_steps : Array[Int32]
  priv probability_functions : Array[@interpolations.Interpolation]
  priv lazy_base : @observe.LazyObjectBase
}

///|
/// Creates a regular time grid ending at the local-volatility structure's maximum time.
pub fn LocalVolRNDCalculator::new(
  spot : &@quotes.Quote,
  r_ts : &@yield.YieldTermStructure,
  q_ts : &@yield.YieldTermStructure,
  local_vol : &@equityfx.LocalVolTermStructure,
  x_grid~ : Int32 = 101,
  t_grid~ : Int32 = 51,
  x0_density~ : Double = 0.1,
  local_vol_prob_eps~ : Double = 1.0e-6,
  max_iter~ : Int32 = 10000,
  gaussian_step_size~ : Double = -@base.null(),
) -> Self raise @base.QlError {
  let time_grid = @lattice.TimeGrid::new(
    @curvebase.TermStructure::max_time(local_vol),
    t_grid,
  )
  LocalVolRNDCalculator::with_time_grid(
    spot,
    r_ts,
    q_ts,
    local_vol,
    time_grid,
    x_grid~,
    x0_density~,
    eps=local_vol_prob_eps,
    max_iter~,
    gaussian_step_size~,
  )
}

///|
/// Creates a calculator using the supplied time grid.
pub fn LocalVolRNDCalculator::with_time_grid(
  spot : &@quotes.Quote,
  r_ts : &@yield.YieldTermStructure,
  q_ts : &@yield.YieldTermStructure,
  local_vol : &@equityfx.LocalVolTermStructure,
  time_grid : @lattice.TimeGrid,
  x_grid~ : Int32 = 101,
  x0_density~ : Double = 0.1,
  eps~ : Double = 1.0e-6,
  max_iter~ : Int32 = 10000,
  gaussian_step_size~ : Double = -@base.null(),
) -> Self raise @base.QlError {
  let t_grid = time_grid.size() - 1
  let lazy_base = @observe.LazyObjectBase::new()
  let node = lazy_base.node()
  node.register_with(@observe.Observable::node(spot))
  node.register_with(@observe.Observable::node(r_ts))
  node.register_with(@observe.Observable::node(q_ts))
  node.register_with(@observe.Observable::node(local_vol))
  {
    x_grid,
    t_grid,
    x0_density,
    local_vol_prob_eps: eps,
    max_iter,
    gaussian_step_size,
    spot,
    local_vol,
    r_ts,
    q_ts,
    time_grid,
    meshers: Array::make(
      t_grid,
      @grid.Predefined1dMesher::new(Array::make(x_grid, 0.0)),
    ),
    probabilities: @linear_algebra.Matrix::new(t_grid, x_grid),
    rescaled_time_steps: [],
    probability_functions: Array::make(
      t_grid,
      @interpolations.Interpolation::new(),
    ),
    lazy_base,
  }
}

///|
fn ensure_local_vol_calculated(
  calculator : LocalVolRNDCalculator,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(calculator))
}

///|
/// Evaluates the density at log-price x and time t.
pub fn LocalVolRNDCalculator::pdf(
  self : Self,
  x : Double,
  t : Double,
) -> Double raise @base.QlError {
  ensure_local_vol_calculated(self)
  @base.ql_require(t > 0.0, "positive time expected")
  @base.ql_require(
    t <= self.time_grid.back(),
    "given time exceeds local vol time grid",
  )
  let t_min = self.time_grid.at(1).min(1.0 / 365.0)
  if t <= t_min {
    let vol = @equityfx.LocalVolTermStructure::local_vol_time(
      self.local_vol,
      0.0,
      self.spot.value(),
    )
    let std_dev = vol * t.sqrt()
    let mean = -0.5 * std_dev * std_dev +
      @math.ln(
        self.spot.value() *
        @yield.YieldTermStructure::discount_time(self.q_ts, t) /
        @yield.YieldTermStructure::discount_time(self.r_ts, t),
      )
    @distributions.GaussianDistribution::new(average=mean, sigma=std_dev).evaluate(
      x,
    )
  } else if t <= self.time_grid.at(1) {
    let vol = @equityfx.LocalVolTermStructure::local_vol_time(
      self.local_vol,
      0.0,
      self.spot.value(),
    )
    let std_dev = vol * t_min.sqrt()
    let mean = -0.5 * std_dev * std_dev +
      @math.ln(
        self.spot.value() *
        @yield.YieldTermStructure::discount_time(self.q_ts, t_min) /
        @yield.YieldTermStructure::discount_time(self.r_ts, t_min),
      )
    let gaussian = @distributions.GaussianDistribution::new(
      average=mean,
      sigma=std_dev,
    )
    let delta_t = self.time_grid.at(1) - t_min
    gaussian.evaluate(x) * (self.time_grid.at(1) - t) / delta_t +
    self.probability_interpolation(0, x) * (t - t_min) / delta_t
  } else {
    let closest = self.time_grid.closest_index(t)
    let lb_index = if self.time_grid.get(closest) < t {
      closest + 1
    } else {
      closest
    }
    let idx = lb_index - 1
    let lb = self.time_grid.get(lb_index)
    let llb = self.time_grid.get(lb_index - 1)
    self.probability_interpolation(idx - 1, x) * (lb - t) / (lb - llb) +
    self.probability_interpolation(idx, x) * (t - llb) / (lb - llb)
  }
}

///|
/// Integrates the density up to log-price x at time t.
pub fn LocalVolRNDCalculator::cdf(
  self : Self,
  x : Double,
  t : Double,
) -> Double raise @base.QlError {
  ensure_local_vol_calculated(self)
  let closest = self.time_grid.closest_time(t)
  let idx = if closest > t {
    self.time_grid.index(closest) - 1
  } else {
    (self.meshers.length() - 1).min(self.time_grid.index(closest))
  }
  let locations = @grid.Fdm1dMesher::locations(self.meshers[idx])
  let mut xl = locations[0]
  let mut xr = locations[locations.length() - 1]
  if x < xl {
    return 0.0
  }
  if x > xr {
    return 1.0
  }
  let mut addition = 0.1 * (xr - xl)
  let integrator = @integrals.GaussLobattoIntegral::new(
    self.max_iter,
    0.1 * self.local_vol_prob_eps,
  )
  if x > 0.5 * (xr + xl) {
    while self.pdf(xr, t) > 0.01 * self.local_vol_prob_eps {
      addition *= 1.1
      xr += addition
    }
    1.0 -
    @base.ql_wrap(() => {
      @integrals.Integrator::call(integrator, v => self.pdf(v, t), x, xr)
    })
  } else {
    while self.pdf(xl, t) > 0.01 * self.local_vol_prob_eps {
      addition *= 1.1
      xl -= addition
    }
    @base.ql_wrap(() => {
      @integrals.Integrator::call(integrator, v => self.pdf(v, t), xl, x)
    })
  }
}

///|
/// Returns the log-price quantile for probability p at time t.
pub fn LocalVolRNDCalculator::invcdf(
  self : Self,
  p : Double,
  t : Double,
) -> Double raise @base.QlError {
  ensure_local_vol_calculated(self)
  let close_grid_time = self.time_grid.closest_time(t)
  if close_grid_time == 0.0 {
    let locations = @grid.Fdm1dMesher::locations(self.meshers[0])
    let step_size = 0.02 * (locations[locations.length() - 1] - locations[0])
    @base.ql_wrap(() => {
      @densities.InvCDFHelper::new(
        self,
        @math.ln(self.spot.value()),
        0.1 * self.local_vol_prob_eps,
        self.max_iter,
        step_size~,
      ).inverse_cdf(p, t)
    })
  } else {
    let idx = self.time_grid.index(close_grid_time) - 1
    let x = @grid.Fdm1dMesher::locations(self.meshers[idx])
    let row = self.probabilities.row(idx)
    let xp = @linear_algebra.QlArray::new(self.x_grid)
    for i in 0..<self.x_grid {
      xp[i] = x[i] * row[i]
    }
    let x_values = @linear_algebra.QlArray::from_iter(x.iter())
    let mean = @integrals.DiscreteSimpsonIntegral::call(
      @integrals.DiscreteSimpsonIntegral::new(),
      x_values,
      xp,
    )
    let step_size = 0.005 * (x[x.length() - 1] - x[0])
    @base.ql_wrap(() => {
      @densities.InvCDFHelper::new(
        self,
        mean,
        0.1 * self.local_vol_prob_eps,
        self.max_iter,
        step_size~,
      ).inverse_cdf(p, t)
    })
  }
}

///|
/// Returns the mesher associated with time t, or a degenerate spot mesher at zero.
pub fn LocalVolRNDCalculator::mesher(
  self : Self,
  t : Double,
) -> &@grid.Fdm1dMesher raise @base.QlError {
  ensure_local_vol_calculated(self)
  let idx = self.time_grid.index(t)
  @base.ql_require(idx <= self.meshers.length(), "inconsistent time \{t} given")
  if idx > 0 {
    self.meshers[idx - 1]
  } else {
    @grid.Predefined1dMesher::new(
      Array::make(self.x_grid, @math.ln(self.spot.value())),
    )
  }
}

///|
/// Returns the time grid used by the calculator.
pub fn LocalVolRNDCalculator::time_grid(self : Self) -> @lattice.TimeGrid {
  self.time_grid
}

///|
/// Returns the time-step indices at which the probability grid was rescaled.
pub fn LocalVolRNDCalculator::rescale_time_steps(
  self : Self,
) -> Array[Int32] raise @base.QlError {
  ensure_local_vol_calculated(self)
  self.rescaled_time_steps.copy()
}

///|
fn LocalVolRNDCalculator::probability_interpolation(
  self : Self,
  idx : Int32,
  x : Double,
) -> Double raise @base.QlError {
  ensure_local_vol_calculated(self)
  let locations = @grid.Fdm1dMesher::locations(self.meshers[idx])
  if x < locations[0] || x > locations[locations.length() - 1] {
    0.0
  } else {
    self.probability_functions[idx].call(x)
  }
}

///|
fn LocalVolRNDCalculator::rescale_pdf(
  _self : Self,
  x : Array[Double],
  p : Array[Double],
) -> Array[Double] raise @base.QlError {
  let x_values = @linear_algebra.QlArray::from_iter(x.iter())
  let p_values = @linear_algebra.QlArray::from_iter(p.iter())
  let integral = @integrals.DiscreteSimpsonIntegral::call(
    @integrals.DiscreteSimpsonIntegral::new(),
    x_values,
    p_values,
  )
  Array::makei(p.length(), i => p[i] / integral)
}

///|
/// Evolves and caches the density on the configured grids.
fn LocalVolRNDCalculator::perform_calculations(
  self : Self,
) -> Unit raise @base.QlError {
  self.rescaled_time_steps = []
  let first_time = self.time_grid.at(1)
  let mut t = first_time.min(
    if self.gaussian_step_size > 0.0 {
      self.gaussian_step_size
    } else {
      0.5 * first_time
    },
  )
  let vol = @equityfx.LocalVolTermStructure::local_vol_time(
    self.local_vol,
    0.0,
    self.spot.value(),
  )
  let std_dev = vol * t.sqrt()
  let mut mean = -0.5 * std_dev * std_dev +
    @math.ln(
      self.spot.value() *
      @yield.YieldTermStructure::discount_time(self.q_ts, t) /
      @yield.YieldTermStructure::discount_time(self.r_ts, t),
    )
  let first_step_std_dev = vol * first_time.sqrt()
  let norm_inv_eps = @distributions.InverseCumulativeNormal::standard_value(
    1.0 - self.local_vol_prob_eps,
  )
  let mut lower_bound = mean - norm_inv_eps * first_step_std_dev
  let mut upper_bound = mean + norm_inv_eps * first_step_std_dev
  let mut mesher : &@grid.Fdm1dMesher = @base.ql_wrap(() => {
    @grid.Concentrating1dMesher::new(
      lower_bound,
      upper_bound,
      self.x_grid,
      c_point=mean,
      density=self.x0_density,
      require_c_point=true,
    )
  })
  let mut x = @grid.Fdm1dMesher::locations(mesher)
  let mut p = Array::make(self.x_grid, 0.0)
  let gaussian = @distributions.GaussianDistribution::new(
    average=mean,
    sigma=vol * t.sqrt(),
  )
  for i in 0..<p.length() {
    p[i] = gaussian.evaluate(x[i])
  }
  p = self.rescale_pdf(x, p)
  @base.ql_require(
    x.length() > 10,
    "x grid is too small. Minimum size is greater than 10",
  )
  let estimated_boundary_width = (x.length().to_double() * 0.04).to_int()
  let b = if estimated_boundary_width > 1 {
    estimated_boundary_width
  } else {
    1
  }
  let composite = @grid.FdmMesherComposite::one(mesher)
  let op : &@grid.FdmLinearOpComposite = FdmLocalVolFwdOp::new(
    composite,
    self.spot,
    self.r_ts,
    self.q_ts,
    self.local_vol,
  )
  let mut evolver = @schemes.DouglasScheme::new(0.5, op)
  for i in 1..<=self.t_grid {
    let dt = self.time_grid.at(i) - t
    let mut max_left = 0.0
    let mut max_right = 0.0
    for j in 0..<b {
      max_left = max_left.max(p[j].abs())
      max_right = max_right.max(p[p.length() - b + j].abs())
    }
    if max_left.max(max_right) > self.local_vol_prob_eps {
      self.rescaled_time_steps.push(i)
      let old_lower = lower_bound
      let old_upper = upper_bound
      let xv = @linear_algebra.QlArray::from_iter(x.iter())
      let pv = @linear_algebra.QlArray::from_iter(p.iter())
      mean = @integrals.DiscreteSimpsonIntegral::call(
        @integrals.DiscreteSimpsonIntegral::new(),
        xv,
        xv * pv,
      )
      let vols = Array::makei(x.length(), j => {
        @equityfx.LocalVolTermStructure::local_vol_time(
          self.local_vol,
          t + dt,
          @math.exp(x[j]),
          extrapolate=false,
        )
      })
      let average_vol = @integrals.DiscreteSimpsonIntegral::call(
          @integrals.DiscreteSimpsonIntegral::new(),
          xv,
          @linear_algebra.QlArray::from_iter(vols.iter()),
        ) /
        (x[x.length() - 1] - x[0])
      let scaling = average_vol * (0.5 * self.time_grid.back()).sqrt()
      if max_left > self.local_vol_prob_eps {
        lower_bound -= scaling * (old_upper - old_lower)
      }
      if max_right > self.local_vol_prob_eps {
        upper_bound += scaling * (old_upper - old_lower)
      }
      mesher = @base.ql_wrap(() => {
        @grid.Concentrating1dMesher::new(
          lower_bound,
          upper_bound,
          self.x_grid,
          c_point=mean,
          density=0.1,
        )
      })
      let spline = @interpolations.CubicNaturalSpline::new(x, p)
      let xn = @grid.Fdm1dMesher::locations(mesher)
      let pn = Array::make(xn.length(), 0.0)
      for j in 0..<xn.length() {
        if xn[j] >= old_lower && xn[j] <= old_upper {
          pn[j] = spline.call(xn[j])
        }
      }
      x = xn
      p = self.rescale_pdf(xn, pn)
      let composite = @grid.FdmMesherComposite::one(mesher)
      let op : &@grid.FdmLinearOpComposite = FdmLocalVolFwdOp::new(
        composite,
        self.spot,
        self.r_ts,
        self.q_ts,
        self.local_vol,
      )
      evolver = @schemes.DouglasScheme::new(0.5, op)
    }
    evolver.set_step(dt)
    t += dt
    if dt > @base.QL_EPSILON {
      let values = @linear_algebra.QlArray::from_iter(p.iter())
      @base.ql_wrap(() => evolver.step(values, t))
      p = Array::makei(values.length(), j => values[j])
      p = self.rescale_pdf(x, p)
    }
    self.meshers[i - 1] = mesher
    for j in 0..<p.length() {
      self.probabilities.set((i - 1, j), p[j])
    }
    self.probability_functions[i - 1] = @interpolations.CubicNaturalSpline::new(
      @grid.Fdm1dMesher::locations(mesher),
      p,
    )
  }
}

///|
pub fn LocalVolRNDCalculator::update(self : Self) -> Unit {
  self.lazy_base.update()
}

///|
pub impl @observe.Observable for LocalVolRNDCalculator with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for LocalVolRNDCalculator with fn base(
  self,
) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for LocalVolRNDCalculator with fn perform_calculations(
  self,
) raise {
  @base.ql_wrap(() => self.perform_calculations())
}

///|
pub impl @observe.LazyObjectBehavior for LocalVolRNDCalculator with fn update(
  self,
) {
  self.update()
}

///|
pub impl @densities.RiskNeutralDensityCalculator for LocalVolRNDCalculator with fn pdf(
  self,
  x,
  t,
) raise {
  self.pdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for LocalVolRNDCalculator with fn cdf(
  self,
  x,
  t,
) raise {
  self.cdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for LocalVolRNDCalculator with fn invcdf(
  self,
  p,
  t,
) raise {
  self.invcdf(p, t)
}
