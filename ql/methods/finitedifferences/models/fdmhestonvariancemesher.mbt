// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmhestonvariancemesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmhestonvariancemesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2019 Klaus Spanderen

///|
/// Linear interpolation of variance samples followed by a square root.
priv struct InterpolatedVolatility {
  variance : @interpolations.Interpolation
}

///|
fn InterpolatedVolatility::new(
  probability_grid : Array[Double],
  variance_grid : Array[Double],
) -> InterpolatedVolatility raise @base.QlError {
  {
    variance: @interpolations.LinearInterpolation::new(
      probability_grid, variance_grid,
    ),
  }
}

///|
fn InterpolatedVolatility::call(
  self : InterpolatedVolatility,
  probability : Double,
) -> Double raise {
  self.variance.call(probability, allow_extrapolation=true).sqrt()
}

///|
fn fdm_heston_max(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
fn fdm_heston_min(left : Double, right : Double) -> Double {
  if left < right {
    left
  } else {
    right
  }
}

///|
/// One-dimensional variance grid for the Heston stochastic-volatility model.
pub struct FdmHestonVarianceMesher {
  priv base : @grid.Fdm1dMesherBase
  priv vola_estimate : Double
}

///|
pub fn FdmHestonVarianceMesher::new(
  size : Int32,
  process : @heston.HestonProcess,
  maturity : Double,
  t_avg_steps~ : Int32 = 10,
  epsilon~ : Double = 0.0001,
  mixing_factor~ : Double = 1.0,
) -> FdmHestonVarianceMesher raise {
  let v_grid = Array::make(size, 0.0)
  let p_grid = Array::make(size, 0.0)
  let mixed_sigma = process.sigma() * mixing_factor
  let df = 4.0 * process.theta() * process.kappa() / (mixed_sigma * mixed_sigma)
  try {
    let grid : Array[(Double, Double)] = []
    for l in 1..<=t_avg_steps {
      let t = maturity * l.to_double() / t_avg_steps.to_double()
      let exp_kt = @math.exp(-process.kappa() * t)
      let one_minus_exp_kt = 1.0 - exp_kt
      let ncp = 4.0 *
        process.kappa() *
        exp_kt /
        (mixed_sigma * mixed_sigma * one_minus_exp_kt) *
        process.v0()
      let k = mixed_sigma *
        mixed_sigma *
        one_minus_exp_kt /
        (4.0 * process.kappa())
      let q_min = 0.0
      let inverse = @distributions.InverseNonCentralCumulativeChiSquareDistribution::new(
        df,
        ncp,
        max_evaluations=100,
        accuracy=1.0e-8,
      )
      let q_max = fdm_heston_max(
        process.v0(),
        k * inverse.evaluate(1.0 - epsilon),
      )
      let min_v_step = (q_max - q_min) / (50.0 * size.to_double())
      let mut p = 0.0
      let mut v_tmp = q_min
      grid.push((q_min, epsilon))
      for i in 1..<size {
        let ps = (1.0 - epsilon - p) / (size - i).to_double()
        p += ps
        let tmp = k * inverse.evaluate(p)
        let vx = fdm_heston_max(v_tmp + min_v_step, tmp)
        p = @distributions.NonCentralCumulativeChiSquareDistribution::new(
          df, ncp,
        ).evaluate(vx / k)
        v_tmp = vx
        grid.push((vx, p))
      }
    }
    @base.ql_require(
      grid.length() == size * t_avg_steps,
      "something wrong with the grid size",
    )
    grid.sort_by((left, right) => {
      if left.0 < right.0 {
        -1
      } else if left.0 > right.0 {
        1
      } else if left.1 < right.1 {
        -1
      } else if left.1 > right.1 {
        1
      } else {
        0
      }
    })
    for i in 0..<size {
      let b = i * grid.length() / size
      let e = (i + 1) * grid.length() / size
      for j in b..<e {
        v_grid[i] += grid[j].0 / (e - b).to_double()
        p_grid[i] += grid[j].1 / (e - b).to_double()
      }
    }
  } catch {
    _ => {
      // Use the default grid when the noncentral chi-square quantile fails.
      let vol = mixed_sigma * (process.theta() / (2.0 * process.kappa())).sqrt()
      let mean = process.theta()
      let upper_bound = fdm_heston_max(
        process.v0() + 4.0 * vol,
        mean + 4.0 * vol,
      )
      let lower_bound = fdm_heston_max(
        0.0,
        fdm_heston_min(process.v0() - 4.0 * vol, mean - 4.0 * vol),
      )
      for i in 0..<size {
        p_grid[i] = i.to_double() / (size - 1).to_double()
        v_grid[i] = lower_bound +
          i.to_double() * (upper_bound - lower_bound) / (size - 1).to_double()
      }
    }
  }
  let skew_hint = if process.kappa() != 0.0 {
    fdm_heston_max(1.0, mixed_sigma / process.kappa())
  } else {
    1.0
  }
  p_grid.sort()
  let volatility = InterpolatedVolatility::new(p_grid, v_grid)
  let integrator = @integrals.GaussLobattoIntegral::new(100000, 1.0e-4)
  let vola_estimate = @integrals.Integrator::integrate(
      integrator,
      x => volatility.call(x),
      p_grid[0],
      p_grid[size - 1],
    ) *
    @math.pow(skew_hint, 1.5)
  let v0 = process.v0()
  for i in 1..<size {
    if v_grid[i - 1] <= v0 && v_grid[i] >= v0 {
      if (v_grid[i - 1] - v0).abs() < (v_grid[i] - v0).abs() {
        v_grid[i - 1] = v0
      } else {
        v_grid[i] = v0
      }
    }
  }
  let base = @grid.Fdm1dMesherBase::new(size)
  for i in 0..<size {
    base.set_location(i, v_grid[i])
  }
  for i in 0..<(size - 1) {
    let spacing = v_grid[i + 1] - v_grid[i]
    base.set_dminus(i + 1, spacing)
    base.set_dplus(i, spacing)
  }
  base.set_dplus(size - 1, @base.null())
  base.set_dminus(0, @base.null())
  { base, vola_estimate, }
}

///|
pub fn FdmHestonVarianceMesher::vola_estimate(
  self : FdmHestonVarianceMesher,
) -> Double {
  self.vola_estimate
}

///|
pub impl @grid.Fdm1dMesher for FdmHestonVarianceMesher with fn base(self) {
  self.base
}

///|
/// Variance grid adjusted by the average local-volatility leverage.
pub struct FdmHestonLocalVolatilityVarianceMesher {
  priv base : @grid.Fdm1dMesherBase
  priv vola_estimate : Double
}

///|
pub fn FdmHestonLocalVolatilityVarianceMesher::new(
  size : Int32,
  process : @heston.HestonProcess,
  leverage_fct : &@equityfx.LocalVolTermStructure?,
  maturity : Double,
  t_avg_steps~ : Int32 = 10,
  epsilon~ : Double = 0.0001,
  mixing_factor~ : Double = 1.0,
) -> FdmHestonLocalVolatilityVarianceMesher raise {
  let mesher = FdmHestonVarianceMesher::new(
    size,
    process,
    maturity,
    t_avg_steps~,
    epsilon~,
    mixing_factor~,
  )
  let base = @grid.Fdm1dMesherBase::new(size)
  for i in 0..<size {
    base.set_dplus(i, @grid.Fdm1dMesher::dplus(mesher, i))
    base.set_dminus(i, @grid.Fdm1dMesher::dminus(mesher, i))
    base.set_location(i, @grid.Fdm1dMesher::location(mesher, i))
  }
  let mut vola_estimate = mesher.vola_estimate()
  match leverage_fct {
    Some(leverage) => {
      let s0 = process.s0().get().value()
      let mut leverage_sum = @equityfx.LocalVolTermStructure::local_vol_time(
        leverage,
        0.0,
        s0,
        extrapolate=true,
      )
      let risk_free = process.risk_free_rate().get()
      let dividend = process.dividend_yield().get()
      for l in 1..<=t_avg_steps {
        let t = maturity * l.to_double() / t_avg_steps.to_double()
        let vol = vola_estimate * leverage_sum / l.to_double()
        let fwd = s0 * dividend.discount_time(t) / risk_free.discount_time(t)
        let s_avg_steps = 50
        let u = Array::make(s_avg_steps, 0.0)
        let sig = Array::make(s_avg_steps, 0.0)
        for i in 0..<s_avg_steps {
          u[i] = epsilon +
            (1.0 - 2.0 * epsilon) /
            (s_avg_steps - 1).to_double() *
            i.to_double()
          let x = @distributions.InverseCumulativeNormal::standard_value(u[i])
          let gf = x * vol * t.sqrt()
          let f = fwd * @math.exp(gf)
          let local_vol = @equityfx.LocalVolTermStructure::local_vol_time(
            leverage,
            t,
            f,
            extrapolate=true,
          )
          sig[i] = local_vol * local_vol
        }
        let leverage_volatility = InterpolatedVolatility::new(u, sig)
        let integrator = @integrals.GaussLobattoIntegral::new(10000, 1.0e-4)
        let leverage_avg = @integrals.Integrator::integrate(
            integrator,
            x => leverage_volatility.call(x),
            u[0],
            u[s_avg_steps - 1],
          ) /
          (1.0 - 2.0 * epsilon)
        leverage_sum += leverage_avg
      }
      vola_estimate *= leverage_sum / (t_avg_steps + 1).to_double()
    }
    None => ()
  }
  { base, vola_estimate, }
}

///|
pub fn FdmHestonLocalVolatilityVarianceMesher::vola_estimate(
  self : FdmHestonLocalVolatilityVarianceMesher,
) -> Double {
  self.vola_estimate
}

///|
pub impl @grid.Fdm1dMesher for FdmHestonLocalVolatilityVarianceMesher with fn base(
  self,
) {
  self.base
}
