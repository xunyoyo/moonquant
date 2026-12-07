// Ported from QuantLib v1.44 ql/termstructures/volatility/sabrinterpolatedsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/sabrinterpolatedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2015 Peter Caspers

///|
/// Smile section calibrated from SABR parameters and observed market quotes.
pub struct SabrInterpolatedSmileSection {
  priv base_ : @volatility.SmileSectionBase
  priv lazy_ : @observe.LazyObject[SABRInterpolation]
  priv strike_bounds_ : @ref.Ref[(Double, Double)]
}

///|
/// Creates a section from quote handles. A null reference date uses the
/// current evaluation date, matching the floating-date C++ constructor.
pub fn SabrInterpolatedSmileSection::with_handles(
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
  shift~ : Double = 0.0,
) -> SabrInterpolatedSmileSection raise @base.QlError {
  let day_counter = day_counter.unwrap_or(
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let base = @volatility.SmileSectionBase::with_exercise_date(
    option_date,
    day_counter~,
    reference_date=@base.null(),
    volatility_type=@volatility.ShiftedLognormal,
    shift~,
  )
  let strikes = strikes.copy()
  let vol_handles = vol_handles.copy()
  @base.ql_require(
    strikes.length() >= vol_handles.length(),
    "strike and volatility sizes do not match",
  )
  // The non-raising SmileSection bounds need a valid range before the first fit.
  let (_, initial_strikes) = current_sabr_strikes(
    forward, strikes, has_floating_strikes, vol_handles,
  )
  let bounds = @ref.Ref(
    (initial_strikes[0], initial_strikes[initial_strikes.length() - 1]),
  )
  let lazy_object = @observe.LazyObject::new(fn() raise {
    base.refresh()
    let vols = []
    let (forward_value, actual_strikes) = current_sabr_strikes(
      forward,
      strikes,
      has_floating_strikes,
      vol_handles,
      collect_volatility=fn(quote) raise @base.QlError {
        let vol = if has_floating_strikes {
          @quotes.Quote::value(atm_volatility.get()) +
          @quotes.Quote::value(quote)
        } else {
          @quotes.Quote::value(quote)
        }
        vols.push(vol)
      },
    )
    let interpolation = SABRInterpolation::new(
      actual_strikes,
      vols,
      base.exercise_time(),
      @ref.Ref(forward_value),
      alpha,
      beta,
      nu,
      rho,
      is_alpha_fixed,
      is_beta_fixed,
      is_nu_fixed,
      is_rho_fixed,
      vega_weighted~,
      end_criteria?,
      optimization_method?,
      error_accept=0.0020,
      use_max_error=false,
      max_guesses=50,
      shift~,
    )
    interpolation.update()
    bounds.val = (
      actual_strikes[0],
      actual_strikes[actual_strikes.length() - 1],
    )
    interpolation
  })
  let node = @observe.Observable::node(lazy_object)
  node.register_with(base.node())
  node.register_with(@observe.Observable::node(forward))
  node.register_with(@observe.Observable::node(atm_volatility))
  for handle in vol_handles {
    node.register_with(@observe.Observable::node(handle))
  }
  { base_: base, lazy_: lazy_object, strike_bounds_: bounds, }
}

///|
/// Creates a section from values, wrapping them as simple quotes.
pub fn SabrInterpolatedSmileSection::new(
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
  shift~ : Double = 0.0,
) -> SabrInterpolatedSmileSection raise @base.QlError {
  let vol_handles = vols.map(vol => @quotes.make_quote_handle(vol))
  SabrInterpolatedSmileSection::with_handles(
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
    is_alpha_fixed~,
    is_beta_fixed~,
    is_nu_fixed~,
    is_rho_fixed~,
    vega_weighted~,
    end_criteria?,
    optimization_method?,
    day_counter?,
    shift~,
  )
}

///|
fn current_sabr_strikes(
  forward : @observe.Handle[&@quotes.Quote],
  strikes : Array[Double],
  has_floating_strikes : Bool,
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  collect_volatility? : (&@quotes.Quote) -> Unit raise @base.QlError,
) -> (Double, Array[Double]) raise @base.QlError {
  let forward_value = @quotes.Quote::value(forward.get())
  let actual_strikes = []
  for i in 0..<vol_handles.length() {
    let quote = vol_handles[i].get()
    if @quotes.Quote::is_valid(quote) {
      let strike = if has_floating_strikes {
        forward_value + strikes[i]
      } else {
        strikes[i]
      }
      actual_strikes.push(strike)
      if collect_volatility is Some(collect) {
        collect(quote)
      }
    }
  }
  @base.ql_require(
    !actual_strikes.is_empty(),
    "not enough points to interpolate: at least 1 required, 0 provided",
  )
  (forward_value, actual_strikes)
}

///|
pub fn SabrInterpolatedSmileSection::perform_calculations(
  self : SabrInterpolatedSmileSection,
) -> Unit raise {
  @observe.LazyObjectBehavior::perform_calculations(self.lazy_)
}

///|
/// Invalidates cached calibration data and refreshes the smile section.
pub fn SabrInterpolatedSmileSection::update(
  self : SabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  @observe.LazyObject::update(self.lazy_)
  self.base_.refresh()
}

///|
/// The calibration and LazyObject only raise QlError. Narrow the open error
/// signature of LazyObject::get at the SmileSection trait boundary.
fn SabrInterpolatedSmileSection::interpolation_for_smile(
  self : SabrInterpolatedSmileSection,
) -> SABRInterpolation raise @base.QlError {
  self.lazy_.get() catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
}

///|
pub fn SabrInterpolatedSmileSection::variance_impl(
  self : SabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise {
  let volatility = self.lazy_.get().call(strike, allow_extrapolation=true)
  volatility * volatility * self.base_.exercise_time()
}

///|
pub fn SabrInterpolatedSmileSection::volatility_impl(
  self : SabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise {
  self.lazy_.get().call(strike, allow_extrapolation=true)
}

///|
pub fn SabrInterpolatedSmileSection::alpha(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().alpha()
}

///|
pub fn SabrInterpolatedSmileSection::beta(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().beta()
}

///|
pub fn SabrInterpolatedSmileSection::nu(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().nu()
}

///|
pub fn SabrInterpolatedSmileSection::rho(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().rho()
}

///|
pub fn SabrInterpolatedSmileSection::rms_error(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().rms_error()
}

///|
pub fn SabrInterpolatedSmileSection::max_error(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().max_error()
}

///|
pub fn SabrInterpolatedSmileSection::end_criteria(
  self : SabrInterpolatedSmileSection,
) -> @optimization.Type raise {
  self.lazy_.get().end_criteria()
}

///|
pub fn SabrInterpolatedSmileSection::min_strike(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().x_min()
}

///|
pub fn SabrInterpolatedSmileSection::max_strike(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().x_max()
}

///|
pub fn SabrInterpolatedSmileSection::atm_level(
  self : SabrInterpolatedSmileSection,
) -> Double raise {
  self.lazy_.get().forward()
}

///|
pub fn SabrInterpolatedSmileSection::base(
  self : SabrInterpolatedSmileSection,
) -> @volatility.SmileSectionBase {
  self.base_
}

///|
pub impl @observe.Observable for SabrInterpolatedSmileSection with fn node(self) {
  @observe.Observable::node(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for SabrInterpolatedSmileSection with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.lazy_)
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn min_strike(
  self,
) {
  self.strike_bounds_.val.0
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn max_strike(
  self,
) {
  self.strike_bounds_.val.1
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn update(
  self,
) {
  self.update()
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  self.interpolation_for_smile().forward()
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.interpolation_for_smile().call(strike, allow_extrapolation=true)
}

///|
pub impl @volatility.SmileSection for SabrInterpolatedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  let volatility = self
    .interpolation_for_smile()
    .call(strike, allow_extrapolation=true)
  volatility * volatility * self.base_.exercise_time()
}

///|
pub impl @observe.LazyObjectBehavior for SabrInterpolatedSmileSection with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for SabrInterpolatedSmileSection with fn calculate(
  self,
) raise {
  @observe.LazyObject::calculate(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for SabrInterpolatedSmileSection with fn update(
  self,
) {
  @observe.LazyObject::update(self.lazy_)
}
