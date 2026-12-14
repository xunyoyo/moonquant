// Ported from QuantLib v1.44 ql/termstructures/volatility/zabrinterpolatedsmilesection.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// Smile section calibrated from observed market quotes with the ZABR model.
pub struct ZabrInterpolatedSmileSection {
  priv base_ : @volatility.SmileSectionBase
  priv lazy_ : @observe.LazyObject[ZabrInterpolation]
  priv initial_strike_bounds_ : (Double, Double)
}

///|
/// Creates a section from quote handles.
pub fn ZabrInterpolatedSmileSection::with_handles(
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
  gamma : Double,
  evaluation~ : ZabrEvaluation = ZabrShortMaturityLognormal,
  is_alpha_fixed~ : Bool = false,
  is_beta_fixed~ : Bool = false,
  is_nu_fixed~ : Bool = false,
  is_rho_fixed~ : Bool = false,
  is_gamma_fixed~ : Bool = false,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> ZabrInterpolatedSmileSection raise @base.QlError {
  let day_counter = day_counter.unwrap_or(
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let base = @volatility.SmileSectionBase::with_exercise_date(
    option_date,
    day_counter~,
    reference_date=@base.null(),
    volatility_type=@volatility.ShiftedLognormal,
  )
  let strikes = strikes.copy()
  let vol_handles = vol_handles.copy()
  fn calibrate() -> ZabrInterpolation raise {
    base.refresh()
    let forward_value = @quotes.Quote::value(forward.get())
    let actual_strikes = []
    let vols = []
    for i, handle in vol_handles {
      let quote = handle.get()
      if @quotes.Quote::is_valid(quote) {
        // The original indexes strikes[i] only for valid quotes.
        @base.ql_require(
          i < strikes.length(),
          "missing strike for volatility quote at index \{i}",
        )
        let strike = strikes[i]
        if has_floating_strikes {
          actual_strikes.push(forward_value + strike)
          vols.push(
            @quotes.Quote::value(atm_volatility.get()) +
            @quotes.Quote::value(quote),
          )
        } else {
          actual_strikes.push(strike)
          vols.push(@quotes.Quote::value(quote))
        }
      }
    }
    let interpolation = ZabrInterpolation::new(
      actual_strikes,
      vols,
      base.exercise_time(),
      @ref.Ref(forward_value),
      alpha,
      beta,
      nu,
      rho,
      gamma,
      is_alpha_fixed,
      is_beta_fixed,
      is_nu_fixed,
      is_rho_fixed,
      is_gamma_fixed,
      evaluation,
      vega_weighted~,
      end_criteria?,
      optimization_method?,
    )
    interpolation.update()
    interpolation
  }
  // K0054: obtain both fallbacks from the same fit as a checked query.
  // Keep this snapshot independent of the section's lazy calculation state.
  let initial_bounds = try {
    let initial = calibrate()
    (initial.x_min(), initial.x_max())
  } catch {
    _ => (0.0, 0.0)
  }
  let lazy_object = @observe.LazyObject::new(calibrate)
  let node = @observe.Observable::node(lazy_object)
  node.register_with(base.node())
  node.register_with(@observe.Observable::node(forward))
  node.register_with(@observe.Observable::node(atm_volatility))
  for handle in vol_handles {
    node.register_with(@observe.Observable::node(handle))
  }
  { base_: base, lazy_: lazy_object, initial_strike_bounds_: initial_bounds, }
}

///|
/// Creates a section from values wrapped as simple quotes.
pub fn ZabrInterpolatedSmileSection::new(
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
  gamma : Double,
  evaluation~ : ZabrEvaluation = ZabrShortMaturityLognormal,
  is_alpha_fixed~ : Bool = false,
  is_beta_fixed~ : Bool = false,
  is_nu_fixed~ : Bool = false,
  is_rho_fixed~ : Bool = false,
  is_gamma_fixed~ : Bool = false,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  day_counter? : @time.DayCounter,
) -> ZabrInterpolatedSmileSection raise @base.QlError {
  let vol_handles = vols.map(vol => @quotes.make_quote_handle(vol))
  ZabrInterpolatedSmileSection::with_handles(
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
    gamma,
    evaluation~,
    is_alpha_fixed~,
    is_beta_fixed~,
    is_nu_fixed~,
    is_rho_fixed~,
    is_gamma_fixed~,
    vega_weighted~,
    end_criteria?,
    optimization_method?,
    day_counter?,
  )
}

///|
pub fn ZabrInterpolatedSmileSection::perform_calculations(
  self : ZabrInterpolatedSmileSection,
) -> Unit raise {
  @observe.LazyObjectBehavior::perform_calculations(self.lazy_)
}

///|
pub fn ZabrInterpolatedSmileSection::update(
  self : ZabrInterpolatedSmileSection,
) -> Unit raise @base.QlError {
  @observe.LazyObject::update(self.lazy_)
  self.base_.refresh()
}

///|
fn ZabrInterpolatedSmileSection::zabr_interpolation_for_smile(
  self : ZabrInterpolatedSmileSection,
) -> ZabrInterpolation raise @base.QlError {
  self.lazy_.get() catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
}

///|
pub fn ZabrInterpolatedSmileSection::variance_impl(
  self : ZabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let volatility = self.volatility_impl(strike)
  // K0046: pull the floating exercise time even while calibration is frozen.
  volatility * volatility * @volatility.SmileSection::exercise_time(self)
}

///|
pub fn ZabrInterpolatedSmileSection::volatility_impl(
  self : ZabrInterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.zabr_interpolation_for_smile().call(strike, allow_extrapolation=true)
}

///|
pub fn ZabrInterpolatedSmileSection::alpha(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().alpha()
}

///|
pub fn ZabrInterpolatedSmileSection::beta(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().beta()
}

///|
pub fn ZabrInterpolatedSmileSection::nu(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().nu()
}

///|
pub fn ZabrInterpolatedSmileSection::rho(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().rho()
}

///|
pub fn ZabrInterpolatedSmileSection::gamma(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().gamma()
}

///|
pub fn ZabrInterpolatedSmileSection::rms_error(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().rms_error()
}

///|
pub fn ZabrInterpolatedSmileSection::max_error(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().max_error()
}

///|
pub fn ZabrInterpolatedSmileSection::end_criteria(
  self : ZabrInterpolatedSmileSection,
) -> @optimization.Type raise {
  self.zabr_interpolation_for_smile().end_criteria()
}

///|
pub fn ZabrInterpolatedSmileSection::min_strike(
  self : ZabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.zabr_interpolation_for_smile().x_min()
}

///|
pub fn ZabrInterpolatedSmileSection::max_strike(
  self : ZabrInterpolatedSmileSection,
) -> Double raise @base.QlError {
  self.zabr_interpolation_for_smile().x_max()
}

///|
pub fn ZabrInterpolatedSmileSection::atm_level(
  self : ZabrInterpolatedSmileSection,
) -> Double raise {
  self.zabr_interpolation_for_smile().forward()
}

///|
pub fn ZabrInterpolatedSmileSection::base(
  self : ZabrInterpolatedSmileSection,
) -> @volatility.SmileSectionBase {
  self.base_
}

///|
pub impl @observe.Observable for ZabrInterpolatedSmileSection with fn node(self) {
  @observe.Observable::node(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for ZabrInterpolatedSmileSection with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for ZabrInterpolatedSmileSection with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for ZabrInterpolatedSmileSection with fn calculate(
  self,
) raise {
  @observe.LazyObject::calculate(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for ZabrInterpolatedSmileSection with fn update(
  self,
) {
  @observe.LazyObject::update(self.lazy_)
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn min_strike(
  self,
) {
  ZabrInterpolatedSmileSection::min_strike(self) catch {
    _ => self.initial_strike_bounds_.0
  }
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn max_strike(
  self,
) {
  ZabrInterpolatedSmileSection::max_strike(self) catch {
    _ => self.initial_strike_bounds_.1
  }
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn update(
  self,
) {
  self.update()
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  self.zabr_interpolation_for_smile().forward()
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
pub impl @volatility.SmileSection for ZabrInterpolatedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  self.variance_impl(strike)
}
