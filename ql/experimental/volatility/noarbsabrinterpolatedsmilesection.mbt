// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrinterpolatedsmilesection.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrinterpolatedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
/// Lazy no-arbitrage SABR smile section fitted from current quote values.
pub struct NoArbSabrInterpolatedSmileSection {
  priv base_ : @vol_base.SmileSectionBase
  priv lazy_base_ : @observe.LazyObjectBase
  priv forward_ : @observe.Handle[&@quotes.Quote]
  priv atm_volatility_ : @observe.Handle[&@quotes.Quote]
  priv vol_handles_ : Array[@observe.Handle[&@quotes.Quote]]
  priv strikes_ : Array[Double]
  priv has_floating_strikes_ : Bool
  priv mut forward_value_ : Double
  priv mut actual_strikes_ : Array[Double]
  priv mut vols_ : Array[Double]
  priv alpha_ : Double
  priv beta_ : Double
  priv nu_ : Double
  priv rho_ : Double
  priv alpha_fixed_ : Bool
  priv beta_fixed_ : Bool
  priv nu_fixed_ : Bool
  priv rho_fixed_ : Bool
  priv vega_weighted_ : Bool
  priv end_criteria_ : @optimization.EndCriteria?
  priv method_ : &@optimization.OptimizationMethod?
  priv mut interpolation_ : NoArbSabrInterpolation?
}

///|
/// Scalar inputs are wrapped in observable quote handles.
pub fn NoArbSabrInterpolatedSmileSection::new(
  option_date : @time.Date,
  forward : Double,
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : Double,
  vols : Array[Double],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  is_alpha_fixed~ : Bool = false,
  is_beta_fixed~ : Bool = false,
  is_nu_fixed~ : Bool = false,
  is_rho_fixed~ : Bool = false,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> NoArbSabrInterpolatedSmileSection raise @base.QlError {
  @base.ql_require(
    strikes.length() == vols.length(),
    "size mismatch between strikes and volatilities",
  )
  let vol_handles = vols.map(vol => @quotes.make_quote_handle(vol))
  NoArbSabrInterpolatedSmileSection::build(
    option_date,
    @quotes.make_quote_handle(forward),
    strikes,
    has_floating_strikes,
    @quotes.make_quote_handle(atm_volatility),
    vol_handles,
    alpha,
    beta,
    nu,
    rho,
    is_alpha_fixed,
    is_beta_fixed,
    is_nu_fixed,
    is_rho_fixed,
    vega_weighted,
    end_criteria,
    optimization_method,
    day_counter,
  )
}

///|
/// Handle inputs remain observable and trigger recalculation when quotes change.
pub fn NoArbSabrInterpolatedSmileSection::with_handles(
  option_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : @observe.Handle[&@quotes.Quote],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  is_alpha_fixed~ : Bool = false,
  is_beta_fixed~ : Bool = false,
  is_nu_fixed~ : Bool = false,
  is_rho_fixed~ : Bool = false,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> NoArbSabrInterpolatedSmileSection raise @base.QlError {
  NoArbSabrInterpolatedSmileSection::build(
    option_date, forward, strikes, has_floating_strikes, atm_volatility, vol_handles,
    alpha, beta, nu, rho, is_alpha_fixed, is_beta_fixed, is_nu_fixed, is_rho_fixed,
    vega_weighted, end_criteria, optimization_method, day_counter,
  )
}

///|
fn NoArbSabrInterpolatedSmileSection::build(
  option_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : @observe.Handle[&@quotes.Quote],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  alpha_fixed : Bool,
  beta_fixed : Bool,
  nu_fixed : Bool,
  rho_fixed : Bool,
  vega_weighted : Bool,
  end_criteria : @optimization.EndCriteria?,
  method : &@optimization.OptimizationMethod?,
  day_counter : @time.DayCounter?,
) -> NoArbSabrInterpolatedSmileSection raise @base.QlError {
  @base.ql_require(
    strikes.length() == vol_handles.length(),
    "size mismatch between strikes and volatilities",
  )
  let dc = day_counter.unwrap_or(
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let base = @vol_base.SmileSectionBase::with_exercise_date(
    option_date,
    day_counter=dc,
  )
  let nodes = [forward].map(h => @observe.Observable::node(h))
  nodes.push(@observe.Observable::node(atm_volatility))
  for handle in vol_handles {
    nodes.push(@observe.Observable::node(handle))
  }
  for node in nodes {
    base.node().register_with(node)
  }
  let section = {
    base_: base,
    lazy_base_: @observe.LazyObjectBase::new(),
    forward_: forward,
    atm_volatility_: atm_volatility,
    vol_handles_: vol_handles.copy(),
    strikes_: strikes.copy(),
    has_floating_strikes_: has_floating_strikes,
    forward_value_: 0.0,
    actual_strikes_: strikes.copy(),
    vols_: [],
    alpha_: alpha,
    beta_: beta,
    nu_: nu,
    rho_: rho,
    alpha_fixed_: alpha_fixed,
    beta_fixed_: beta_fixed,
    nu_fixed_: nu_fixed,
    rho_fixed_: rho_fixed,
    vega_weighted_: vega_weighted,
    end_criteria_: end_criteria,
    method_: method,
    interpolation_: None,
  }
  for node in nodes {
    section.lazy_base_.node().register_with(node)
  }
  section.lazy_base_.node().register_with(base.node())
  section
}

///|
/// Recreate the interpolator from valid quotes, preserving floating strikes.
pub fn NoArbSabrInterpolatedSmileSection::perform_calculations(
  self : NoArbSabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  self.base_.refresh()
  let forward = @quotes.Quote::value(self.forward_.get())
  let atm_vol = if self.has_floating_strikes_ {
    @quotes.Quote::value(self.atm_volatility_.get())
  } else {
    0.0
  }
  let actual_strikes = []
  let vols = []
  for i in 0..<self.vol_handles_.length() {
    let quote = self.vol_handles_[i].get()
    if @quotes.Quote::is_valid(quote) {
      actual_strikes.push(
        if self.has_floating_strikes_ {
          forward + self.strikes_[i]
        } else {
          self.strikes_[i]
        },
      )
      vols.push(
        if self.has_floating_strikes_ {
          atm_vol + @quotes.Quote::value(quote)
        } else {
          @quotes.Quote::value(quote)
        },
      )
    }
  }
  self.forward_value_ = forward
  self.actual_strikes_ = actual_strikes
  self.vols_ = vols
  self.create_interpolation()
  self.interpolation_.unwrap().update()
}

///|
/// Rebuild the calibration object using current stored fit inputs.
pub fn NoArbSabrInterpolatedSmileSection::create_interpolation(
  self : NoArbSabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.actual_strikes_.length() >= 2,
    "not enough valid points to interpolate",
  )
  self.interpolation_ = Some(
    NoArbSabrInterpolation::new(
      self.actual_strikes_.copy(),
      self.vols_.copy(),
      self.base_.exercise_time(),
      @ref.Ref(self.forward_value_),
      self.alpha_,
      self.beta_,
      self.nu_,
      self.rho_,
      self.alpha_fixed_,
      self.beta_fixed_,
      self.nu_fixed_,
      self.rho_fixed_,
      vega_weighted=self.vega_weighted_,
      end_criteria?=self.end_criteria_,
      optimization_method?=self.method_,
    ),
  )
}

///|
fn NoArbSabrInterpolatedSmileSection::ensure_calculated(
  self : NoArbSabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn NoArbSabrInterpolatedSmileSection::alpha(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().alpha()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::beta(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().beta()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::nu(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().nu()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::rho(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().rho()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::rms_error(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().rms_error()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::max_error(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().max_error()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::end_criteria(
  self : NoArbSabrInterpolatedSmileSection,
) -> @optimization.Type raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().end_criteria()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::min_strike(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double {
  self.min_strike_checked() catch {
    e => abort(e.message())
  }
}

///|
pub fn NoArbSabrInterpolatedSmileSection::min_strike_checked(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.actual_strikes_[0]
}

///|
pub fn NoArbSabrInterpolatedSmileSection::max_strike(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double {
  self.max_strike_checked() catch {
    e => abort(e.message())
  }
}

///|
pub fn NoArbSabrInterpolatedSmileSection::max_strike_checked(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.actual_strikes_[self.actual_strikes_.length() - 1]
}

///|
pub fn NoArbSabrInterpolatedSmileSection::atm_level(
  self : NoArbSabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.forward_value_
}

///|
pub fn NoArbSabrInterpolatedSmileSection::variance_impl(
  self : NoArbSabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let vol = self.volatility_impl(strike)
  vol * vol * self.base_.exercise_time()
}

///|
pub fn NoArbSabrInterpolatedSmileSection::volatility_impl(
  self : NoArbSabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.unwrap().call(strike, allow_extrapolation=true)
}

///|
/// The derived and inherited updates invalidate quote-dependent calculations.
pub fn NoArbSabrInterpolatedSmileSection::update(
  self : NoArbSabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  self.base_.refresh()
  self.lazy_base_.update()
}

///|
pub impl @observe.Observable for NoArbSabrInterpolatedSmileSection with fn node(
  self,
) {
  self.lazy_base_.node()
}

///|
pub impl @observe.LazyObjectBehavior for NoArbSabrInterpolatedSmileSection with fn base(
  self,
) {
  self.lazy_base_
}

///|
pub impl @observe.LazyObjectBehavior for NoArbSabrInterpolatedSmileSection with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for NoArbSabrInterpolatedSmileSection with fn update(
  self,
) {
  self.update() catch {
    e => abort(e.message())
  }
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn base(
  self,
) {
  self.base_
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  self.atm_level()
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  self.variance_impl(strike)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrInterpolatedSmileSection with fn update(
  self,
) {
  self.update() catch {
    e => abort(e.message())
  }
}
