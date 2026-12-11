// Ported from QuantLib v1.44 ql/experimental/volatility/sviinterpolatedsmilesection.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/sviinterpolatedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct SviInterpolatedSmileSection {
  priv base_ : @vol_base.SmileSectionBase
  priv lazy_base_ : @observe.LazyObjectBase
  priv forward_ : @observe.Handle[&@quotes.Quote]
  priv atm_volatility_ : @observe.Handle[&@quotes.Quote]
  priv vol_handles_ : Array[@observe.Handle[&@quotes.Quote]]
  priv strikes_ : Array[Double]
  pub mut actual_strikes_ : Array[Double]
  priv has_floating_strikes_ : Bool
  pub mut forward_value_ : Double
  pub mut vols_ : Array[Double]
  priv mut a_ : Double
  priv mut b_ : Double
  priv mut sigma_ : Double
  priv mut rho_ : Double
  priv mut m_ : Double
  priv mut a_fixed_ : Bool
  priv mut b_fixed_ : Bool
  priv mut sigma_fixed_ : Bool
  priv mut rho_fixed_ : Bool
  priv mut m_fixed_ : Bool
  pub mut vega_weighted_ : Bool
  pub end_criteria_ : @optimization.EndCriteria?
  pub method_ : &@optimization.OptimizationMethod?
  pub mut interpolation_ : SviInterpolation?
  priv mut revisions_ : Array[UInt64]
}

///|
pub fn SviInterpolatedSmileSection::new(
  exercise_date : @time.Date,
  forward : Double,
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : Double,
  volatilities : Array[Double],
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_fixed : Bool,
  b_fixed : Bool,
  sigma_fixed : Bool,
  rho_fixed : Bool,
  m_fixed : Bool,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> SviInterpolatedSmileSection raise @base.QlError {
  let forward_handle = @quotes.make_quote_handle(forward)
  let atm_handle = @quotes.make_quote_handle(atm_volatility)
  let vol_handles = volatilities.map(vol => @quotes.make_quote_handle(vol))
  SviInterpolatedSmileSection::build(
    exercise_date, forward_handle, strikes, has_floating_strikes, atm_handle, vol_handles,
    a, b, sigma, rho, m, a_fixed, b_fixed, sigma_fixed, rho_fixed, m_fixed, vega_weighted,
    end_criteria, optimization_method, day_counter,
  )
}

///|
pub fn SviInterpolatedSmileSection::with_handles(
  exercise_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : @observe.Handle[&@quotes.Quote],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_fixed : Bool,
  b_fixed : Bool,
  sigma_fixed : Bool,
  rho_fixed : Bool,
  m_fixed : Bool,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> SviInterpolatedSmileSection raise @base.QlError {
  SviInterpolatedSmileSection::build(
    exercise_date, forward, strikes, has_floating_strikes, atm_volatility, vol_handles,
    a, b, sigma, rho, m, a_fixed, b_fixed, sigma_fixed, rho_fixed, m_fixed, vega_weighted,
    end_criteria, optimization_method, day_counter,
  )
}

///|
fn SviInterpolatedSmileSection::build(
  exercise_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
  strikes : Array[Double],
  has_floating_strikes : Bool,
  atm_volatility : @observe.Handle[&@quotes.Quote],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_fixed : Bool,
  b_fixed : Bool,
  sigma_fixed : Bool,
  rho_fixed : Bool,
  m_fixed : Bool,
  vega_weighted : Bool,
  end_criteria : @optimization.EndCriteria?,
  method_arg : &@optimization.OptimizationMethod?,
  day_counter : @time.DayCounter?,
) -> SviInterpolatedSmileSection raise @base.QlError {
  @base.ql_require(
    strikes.length() == vol_handles.length(),
    "size mismatch between strikes and volatilities",
  )
  let dc = day_counter.unwrap_or(
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let base = @vol_base.SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter=dc,
  )
  let nodes = [forward].map(h => @observe.Observable::node(h))
  nodes.push(@observe.Observable::node(atm_volatility))
  for quote in vol_handles {
    nodes.push(@observe.Observable::node(quote))
  }
  for node in nodes {
    base.node().register_with(node)
  }
  let revisions = nodes.map(node => node.verify())
  let section = {
    base_: base,
    lazy_base_: @observe.LazyObjectBase::new(),
    forward_: forward,
    atm_volatility_: atm_volatility,
    vol_handles_: vol_handles.copy(),
    strikes_: strikes.copy(),
    actual_strikes_: strikes.copy(),
    has_floating_strikes_: has_floating_strikes,
    forward_value_: 0.0,
    vols_: [],
    a_: a,
    b_: b,
    sigma_: sigma,
    rho_: rho,
    m_: m,
    a_fixed_: a_fixed,
    b_fixed_: b_fixed,
    sigma_fixed_: sigma_fixed,
    rho_fixed_: rho_fixed,
    m_fixed_: m_fixed,
    vega_weighted_: vega_weighted,
    end_criteria_: end_criteria,
    method_: method_arg,
    interpolation_: None,
    revisions_: revisions,
  }
  for node in nodes {
    section.lazy_base_.node().register_with(node)
  }
  // A floating exercise date is an input to the lazy interpolation too.
  section.lazy_base_.node().register_with(section.base_.node())
  section
}

///|
fn SviInterpolatedSmileSection::refresh(
  self : SviInterpolatedSmileSection,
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
  @base.ql_require(
    actual_strikes.length() >= 2,
    "not enough valid points to interpolate",
  )
  self.forward_value_ = forward
  self.actual_strikes_ = actual_strikes
  self.vols_ = vols
  self.create_interpolation_from(actual_strikes, vols, forward)
  self.revisions_ = self.quote_nodes().map(node => node.verify())
}

///| Build the mutable interpolation from the current market-data arrays.

///| This is the protected C++ createInterpolation hook made available to

///|
/// downstream MoonBit implementations.
pub fn SviInterpolatedSmileSection::create_interpolation(
  self : SviInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  self.base_.refresh()
  self.create_interpolation_from(
    self.actual_strikes_.copy(),
    self.vols_.copy(),
    self.forward_value_,
  )
}

///|
/// Sets the weighting mode used by subsequent interpolation rebuilds.
pub fn SviInterpolatedSmileSection::set_vega_weighted(
  self : SviInterpolatedSmileSection,
  enabled : Bool,
) -> Unit {
  self.vega_weighted_ = enabled
}

///|
/// Updates the protected SVI calibration state used by create_interpolation.
pub fn SviInterpolatedSmileSection::set_interpolation_parameters(
  self : SviInterpolatedSmileSection,
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_fixed : Bool,
  b_fixed : Bool,
  sigma_fixed : Bool,
  rho_fixed : Bool,
  m_fixed : Bool,
) -> Unit {
  self.a_ = a
  self.b_ = b
  self.sigma_ = sigma
  self.rho_ = rho
  self.m_ = m
  self.a_fixed_ = a_fixed
  self.b_fixed_ = b_fixed
  self.sigma_fixed_ = sigma_fixed
  self.rho_fixed_ = rho_fixed
  self.m_fixed_ = m_fixed
}

///|
fn SviInterpolatedSmileSection::create_interpolation_from(
  self : SviInterpolatedSmileSection,
  actual_strikes : Array[Double],
  vols : Array[Double],
  forward : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    actual_strikes.length() >= 2,
    "not enough valid points to interpolate",
  )
  self.actual_strikes_ = actual_strikes
  self.vols_ = vols
  self.interpolation_ = Some(
    SviInterpolation::new(
      actual_strikes,
      vols,
      self.base_.exercise_time(),
      @ref.Ref(forward),
      self.a_,
      self.b_,
      self.sigma_,
      self.rho_,
      self.m_,
      self.a_fixed_,
      self.b_fixed_,
      self.sigma_fixed_,
      self.rho_fixed_,
      self.m_fixed_,
      vega_weighted=self.vega_weighted_,
      end_criteria?=self.end_criteria_,
      optimization_method?=self.method_,
    ),
  )
  self.interpolation_.unwrap().update()
}

///|
fn SviInterpolatedSmileSection::quote_nodes(
  self : SviInterpolatedSmileSection,
) -> Array[@observe.Node] {
  let nodes = [self.forward_].map(h => @observe.Observable::node(h))
  nodes.push(@observe.Observable::node(self.atm_volatility_))
  for handle in self.vol_handles_ {
    nodes.push(@observe.Observable::node(handle))
  }
  nodes
}

///|
fn SviInterpolatedSmileSection::ensure_calculated(
  self : SviInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn SviInterpolatedSmileSection::perform_calculations(
  self : SviInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  self.refresh()
}

///|
pub fn SviInterpolatedSmileSection::update(
  self : SviInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  self.base_.refresh()
  self.lazy_base_.update()
}

///|
pub fn SviInterpolatedSmileSection::a(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.a()
    None => self.a_
  }
}

///|
pub fn SviInterpolatedSmileSection::b(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.b()
    None => self.b_
  }
}

///|
pub fn SviInterpolatedSmileSection::sigma(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.sigma()
    None => self.sigma_
  }
}

///|
pub fn SviInterpolatedSmileSection::rho(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.rho()
    None => self.rho_
  }
}

///|
pub fn SviInterpolatedSmileSection::m(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.m()
    None => self.m_
  }
}

///|
pub fn SviInterpolatedSmileSection::rms_error(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.rms_error()
    None => @base.ql_fail("SVI interpolation has not been fitted")
  }
}

///|
pub fn SviInterpolatedSmileSection::max_error(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.max_error()
    None => @base.ql_fail("SVI interpolation has not been fitted")
  }
}

///|
pub fn SviInterpolatedSmileSection::end_criteria(
  self : SviInterpolatedSmileSection,
) -> @optimization.Type raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.end_criteria()
    None => @base.ql_fail("SVI interpolation has not been fitted")
  }
}

///|
pub fn SviInterpolatedSmileSection::min_strike(
  self : SviInterpolatedSmileSection,
) -> Double {
  self.min_strike_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn SviInterpolatedSmileSection::min_strike_checked(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.actual_strikes_[0]
}

///|
pub fn SviInterpolatedSmileSection::max_strike(
  self : SviInterpolatedSmileSection,
) -> Double {
  self.max_strike_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn SviInterpolatedSmileSection::max_strike_checked(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  self.actual_strikes_[self.actual_strikes_.length() - 1]
}

///|
pub fn SviInterpolatedSmileSection::atm_level(
  self : SviInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(_) => self.forward_value_
    None => @quotes.Quote::value(self.forward_.get())
  }
}

///|
pub fn SviInterpolatedSmileSection::variance_impl(
  self : SviInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let vol = self.volatility_impl(strike)
  vol * vol * self.base_.exercise_time()
}

///|
pub fn SviInterpolatedSmileSection::volatility_impl(
  self : SviInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  match self.interpolation_ {
    Some(interpolation) => interpolation.call(strike, allow_extrapolation=true)
    None => @base.ql_fail("SVI interpolation has not been fitted")
  }
}

///|
pub impl @observe.Observable for SviInterpolatedSmileSection with fn node(self) {
  self.lazy_base_.node()
}

///|
pub impl @observe.LazyObjectBehavior for SviInterpolatedSmileSection with fn base(
  self,
) {
  self.lazy_base_
}

///|
pub impl @observe.LazyObjectBehavior for SviInterpolatedSmileSection with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for SviInterpolatedSmileSection with fn update(
  self,
) {
  SviInterpolatedSmileSection::update(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn update(
  self,
) {
  SviInterpolatedSmileSection::update(self)
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn base(
  self,
) {
  self.base_
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn min_strike(
  self,
) {
  // K0059: C++ calculates lazily here, but this trait slot cannot raise.
  SviInterpolatedSmileSection::min_strike(self)
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn max_strike(
  self,
) {
  // K0059: C++ calculates lazily here, but this trait slot cannot raise.
  SviInterpolatedSmileSection::max_strike(self)
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  SviInterpolatedSmileSection::atm_level(self)
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  SviInterpolatedSmileSection::volatility_impl(self, strike)
}

///|
pub impl @vol_base.SmileSection for SviInterpolatedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  SviInterpolatedSmileSection::variance_impl(self, strike)
}
