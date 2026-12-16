// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/smilesectionrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/smilesectionrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
priv struct SmileSectionQuantiles {
  forward : Double
  z_min : Double
  z_max : Double
  spline : @interpolations.Interpolation
}

///|
/// Risk-neutral distribution of log terminal spot at the smile's exercise time.
pub struct SmileSectionRNDCalculator {
  priv smile : &@volatility.SmileSection
  priv n_strikes : Int32
  priv n_std : Double
  priv mut quantiles : SmileSectionQuantiles?
}

///|
pub fn SmileSectionRNDCalculator::new(
  smile : &@volatility.SmileSection,
  n_strikes~ : Int32 = 200,
  n_std~ : Double = 8.0,
) -> Self raise @base.QlError {
  @base.ql_require(
    n_strikes >= 4,
    "at least 4 strikes required, got \{n_strikes}",
  )
  @base.ql_require(n_std > 0.0, "nStd must be positive, got \{n_std}")
  { smile, n_strikes, n_std, quantiles: None, }
}

///|
fn smile_rnd_tail_probability(
  smile : &@volatility.SmileSection,
  strike : Double,
  option_type : @volatility.OptionType,
) -> Double raise @base.QlError {
  let gap = strike.abs().max(@base.QL_EPSILON) * 2.0e-6
  let p = smile.digital_option_price(strike, option_type~, discount=1.0, gap~)
  // Preserve NaN as std::clamp does.
  if p < 0.0 {
    0.0
  } else if p > 1.0 {
    1.0
  } else {
    p
  }
}

///|
fn smile_rnd_normal_quantile(
  smile : &@volatility.SmileSection,
  forward : Double,
  x : Double,
) -> Double? raise @base.QlError {
  let strike = forward * @math.exp(x)
  if !(strike > 0.0 && strike <= @base.QL_MAX_REAL) {
    return None
  }
  let p = if x <= 0.0 {
    smile_rnd_tail_probability(smile, strike, Put)
  } else {
    smile_rnd_tail_probability(smile, strike, Call)
  }
  if !(p > 0.0 && p < 1.0) {
    return None
  }
  let z = @distributions.InverseCumulativeNormal::standard_value(p)
  if z.abs() <= @base.QL_MAX_REAL {
    Some(if x <= 0.0 { z } else { -z })
  } else {
    None
  }
}

///|
fn smile_rnd_edge(
  quantile : (Double) -> Double? raise @base.QlError,
  z_atm : Double,
  first_step : Double,
  target : Double,
) -> Double raise @base.QlError {
  let tolerance = 1.0e-12
  let direction = if target > z_atm { 1.0 } else { -1.0 }
  let mut x = 0.0
  let mut step = first_step
  for _ in 0..<200 {
    let trial = x + direction * step
    guard quantile(trial) is Some(trial_z) else {
      step *= 0.5
      if step < tolerance {
        break
      }
      continue
    }
    let bracketed = if direction > 0.0 {
      trial_z >= target
    } else {
      trial_z <= target
    }
    if bracketed {
      let mut lo = x.min(trial)
      let mut hi = x.max(trial)
      while hi - lo > tolerance {
        let mid = 0.5 * (lo + hi)
        if mid <= lo || mid >= hi {
          break
        }
        let z = quantile(mid).unwrap_or(@base.null())
        @base.ql_require(
          !@base.is_null(z),
          "SmileSectionRNDCalculator: could not refine a tail quantile",
        )
        if z < target {
          lo = mid
        } else {
          hi = mid
        }
      }
      return 0.5 * (lo + hi)
    }
    x = trial
    step *= 2.0
  }
  x
}

///|
fn smile_rnd_linspace(lo : Double, hi : Double, n : Int32) -> Array[Double] {
  Array::makei(n, i => lo + (hi - lo) * i.to_double() / (n - 1).to_double())
}

///|
fn smile_rnd_sample(
  quantile : (Double) -> Double? raise @base.QlError,
  strikes : Array[Double],
) -> (Array[Double], Array[Double]) raise @base.QlError {
  let zs : Array[Double] = []
  let xs : Array[Double] = []
  let mut last_z = -@base.QL_MAX_REAL
  for x in strikes {
    if quantile(x) is Some(z) && z > last_z + 1.0e-12 {
      zs.push(z)
      xs.push(x)
      last_z = z
    }
  }
  (zs, xs)
}

///|
// SmileSection implementations also use QL_MAX_REAL for an absent ATM level.
fn smile_rnd_has_atm(level : Double) -> Bool {
  level != @base.QL_MAX_REAL && !@base.is_null(level)
}

///|
fn SmileSectionRNDCalculator::initialize(
  self : Self,
) -> SmileSectionQuantiles raise @base.QlError {
  if self.quantiles is Some(table) {
    return table
  }
  let forward = self.smile.atm_level()
  @base.ql_require(
    smile_rnd_has_atm(forward),
    "SmileSectionRNDCalculator: smile->atmLevel() returned Null<Real>(); wrap with AtmSmileSection to supply one",
  )
  let time = self.smile.exercise_time()
  let log_std = self.smile.volatility(forward) * time.sqrt()
  @base.ql_require(
    log_std > 0.0,
    "SmileSectionRNDCalculator: non-positive at-the-money volatility \{log_std}",
  )
  let quantile = fn(x : Double) raise @base.QlError {
    smile_rnd_normal_quantile(self.smile, forward, x)
  }
  let z_atm = quantile(0.0).unwrap_or(@base.null())
  @base.ql_require(
    !@base.is_null(z_atm),
    "SmileSectionRNDCalculator: could not determine the quantile at the forward",
  )
  let x_max = smile_rnd_edge(quantile, z_atm, 0.5 * log_std, self.n_std)
  let x_min = smile_rnd_edge(quantile, z_atm, 0.5 * log_std, -self.n_std)
  @base.ql_require(
    x_max > x_min,
    "SmileSectionRNDCalculator: could not bracket the quantile range; the smile returns no usable tail probability",
  )
  let n_coarse = if self.n_strikes < 100 { self.n_strikes } else { 100 }
  let (z_coarse, x_coarse) = smile_rnd_sample(
    quantile,
    smile_rnd_linspace(x_min, x_max, n_coarse),
  )
  @base.ql_require(
    z_coarse.length() >= 4,
    "SmileSectionRNDCalculator: too few usable quantile points (\{z_coarse.length()}) in the locating pass",
  )
  let coarse = @interpolations.MonotonicCubicNaturalSpline::new(
    z_coarse, x_coarse,
  )
  let targets = smile_rnd_linspace(
    z_coarse[0],
    z_coarse[z_coarse.length() - 1],
    self.n_strikes,
  )
  for i in 0..<targets.length() {
    targets[i] = coarse.call(targets[i])
  }
  let (zs, xs) = smile_rnd_sample(quantile, targets)
  @base.ql_require(
    zs.length() >= 4,
    "SmileSectionRNDCalculator: too few usable quantile points (\{zs.length()}) after deduplication",
  )
  let table = {
    forward,
    z_min: zs[0],
    z_max: zs[zs.length() - 1],
    spline: @interpolations.MonotonicCubicNaturalSpline::new(zs, xs),
  }
  self.quantiles = Some(table)
  table
}

///|
fn SmileSectionRNDCalculator::check_time(
  self : Self,
  t : Double?,
) -> Unit raise @base.QlError {
  // The no-time overload first reads the exercise time to supply the argument.
  let requested = match t {
    Some(t) => t
    None => self.smile.exercise_time()
  }
  let reference = self.smile.exercise_time()
  @base.ql_require(
    @qlmath.close_enough(requested, reference),
    "SmileSectionRNDCalculator: requested t=\{requested} does not match smile exercise time \{reference}",
  )
}

///|
/// Returns the density at log spot x. Omit t to use the smile's exercise time.
pub fn SmileSectionRNDCalculator::pdf(
  self : Self,
  x : Double,
  t? : Double,
) -> Double raise @base.QlError {
  self.check_time(t)
  let spot = @math.exp(x)
  spot * self.smile.density(spot, discount=1.0)
}

///|
/// Returns the cumulative probability at log spot x.
pub fn SmileSectionRNDCalculator::cdf(
  self : Self,
  x : Double,
  t? : Double,
) -> Double raise @base.QlError {
  self.check_time(t)
  let strike = @math.exp(x)
  let atm = self.smile.atm_level()
  if smile_rnd_has_atm(atm) && strike <= atm {
    smile_rnd_tail_probability(self.smile, strike, Put)
  } else {
    1.0 - smile_rnd_tail_probability(self.smile, strike, Call)
  }
}

///|
/// Returns the log spot quantile, saturating at the tabulated endpoints.
pub fn SmileSectionRNDCalculator::invcdf(
  self : Self,
  p : Double,
  t? : Double,
) -> Double raise @base.QlError {
  self.check_time(t)
  let table = self.initialize()
  @base.ql_require(p > 0.0 && p < 1.0, "p must be in (0, 1), got \{p}")
  let z = @distributions.InverseCumulativeNormal::standard_value(p)
  let z = z.max(table.z_min).min(table.z_max)
  @math.ln(table.forward) + table.spline.call(z)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for SmileSectionRNDCalculator with fn pdf(
  self,
  x,
  t,
) {
  self.pdf(x, t~)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for SmileSectionRNDCalculator with fn cdf(
  self,
  x,
  t,
) {
  self.cdf(x, t~)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for SmileSectionRNDCalculator with fn invcdf(
  self,
  p,
  t,
) {
  self.invcdf(p, t~)
}
