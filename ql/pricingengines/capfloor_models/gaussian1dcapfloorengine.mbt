// Ported from QuantLib v1.44 ql/pricingengines/capfloor/gaussian1dcapfloorengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/gaussian1dcapfloorengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
/// Gaussian one-factor cap/floor engine.
pub struct Gaussian1dCapFloorEngine {
  priv engine : @framework.GenericModelEngine[
    &@onefactor.Gaussian1dModel,
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv integration_points : Int32
  priv stddevs : Double
  priv extrapolate_payoff : Bool
  priv flat_payoff_extrapolation : Bool
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn empty_gaussian_discount_curve() -> @observe.Handle[
  &@yield.YieldTermStructure,
] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
/// Builds an engine with QuantLib's default integration and extrapolation settings.
pub fn Gaussian1dCapFloorEngine::new(
  model : &@onefactor.Gaussian1dModel,
  integration_points~ : Int32 = 64,
  stddevs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @capfloor.CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
  )
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None => empty_gaussian_discount_curve()
  }
  {
    engine,
    integration_points,
    stddevs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    discount_curve,
  }
}

///|
fn gaussian_capfloor_optionlet_price(
  model : &@onefactor.Gaussian1dModel,
  grid : @linear_algebra.QlArray,
  probabilities : Array[Double],
  fixing_date : @time.Date,
  value_date : @time.Date,
  payment_date : @time.Date,
  accrual_time : Double,
  strike : Double,
  is_cap : Bool,
  ibor_index : @indexes.IborIndex?,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  fixing_time : Double,
  extrapolate_payoff : Bool,
  flat_payoff_extrapolation : Bool,
) -> Double raise {
  for j in 0..<grid.length() {
    let floating_leg_npv = match ibor_index {
      Some(index) =>
        accrual_time *
        model.forward_rate(
          fixing_date,
          reference_date=fixing_date,
          y=grid[j],
          ibor_index?=Some(index),
        ) *
        model.zerobond_date(
          payment_date,
          reference_date=fixing_date,
          y=grid[j],
          yts=discount_curve,
        )
      None =>
        model.zerobond_date(value_date, reference_date=fixing_date, y=grid[j]) -
        model.zerobond_date(payment_date, reference_date=fixing_date, y=grid[j])
    }
    let fixing_bond = model.zerobond_date(
      payment_date,
      reference_date=fixing_date,
      y=grid[j],
    )
    let fixed_leg_npv = strike * accrual_time * fixing_bond
    let intrinsic = if is_cap {
      floating_leg_npv - fixed_leg_npv
    } else {
      -(floating_leg_npv - fixed_leg_npv)
    }
    probabilities[j] = intrinsic.max(0.0) /
      model.numeraire(fixing_time, y=grid[j], yts=discount_curve)
  }
  let values = probabilities
  let payoff = @interpolations.CubicInterpolation::new(
    Array::from_iter(grid.iter()),
    values,
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    left_condition_value=0.0,
    right_condition=@interpolations.Lagrange,
    right_condition_value=0.0,
  )
  let a = @interpolations.Interpolation::a_coefficients(payoff)
  let b = @interpolations.Interpolation::b_coefficients(payoff)
  let c = @interpolations.Interpolation::c_coefficients(payoff)
  let mut price = 0.0
  for j in 0..<(grid.length() - 1) {
    price += @onefactor.gaussian_shifted_polynomial_integral(
      0.0,
      c[j],
      b[j],
      a[j],
      values[j],
      grid[j],
      grid[j],
      grid[j + 1],
    )
  }
  if extrapolate_payoff {
    if flat_payoff_extrapolation {
      price += @onefactor.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        values[grid.length() - 2],
        grid[grid.length() - 2],
        grid[grid.length() - 1],
        100.0,
      )
      price += @onefactor.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        values[0],
        grid[0],
        -100.0,
        grid[0],
      )
    } else if is_cap {
      price += @onefactor.gaussian_shifted_polynomial_integral(
        0.0,
        c[grid.length() - 2],
        b[grid.length() - 2],
        a[grid.length() - 2],
        values[grid.length() - 2],
        grid[grid.length() - 2],
        grid[grid.length() - 1],
        100.0,
      )
    } else {
      price += @onefactor.gaussian_shifted_polynomial_integral(
        0.0,
        c[0],
        b[0],
        a[0],
        values[0],
        grid[0],
        -100.0,
        grid[0],
      )
    }
  }
  price
}

///|
pub fn Gaussian1dCapFloorEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  for spread in arguments.spreads {
    @base.ql_require(
      spread == 0.0,
      "Non zero spreads (" + spread.to_string() + ") are not allowed.",
    )
  }
  let model = self.engine.model().get()
  let model_curve = @models.TermStructureConsistentModel::term_structure(model).get()
  let settlement = @curvebase.TermStructure::reference_date(model_curve)
  let type_ = match arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let grid = model.y_grid(self.stddevs, self.integration_points)
  let probabilities = Array::make(grid.length(), 0.0)
  let optionlets = arguments.start_dates.length()
  let values = Array::make(optionlets, 0.0)
  let forwards = Array::make(optionlets, 0.0)
  let mut value = 0.0
  for i in 0..<optionlets {
    let value_date = arguments.start_dates[i]
    let payment_date = arguments.end_dates[i]
    let ibor_index = match arguments.indexes[i] {
      Some(index) => @indexes.InterestRateIndex::as_ibor_index(index)
      None => None
    }
    if payment_date > settlement {
      let multiplier = arguments.nominals[i] * arguments.gearings[i]
      let fixing_date = arguments.fixing_dates[i]
      let fixing_time = @curvebase.TermStructure::time_from_reference(
        model_curve, fixing_date,
      )
      if type_ == @capfloor.Cap || type_ == @capfloor.Collar {
        let strike = arguments.cap_rates[i]
        if fixing_date <= settlement {
          values[i] = (arguments.forwards[i] - strike).max(0.0) *
            multiplier *
            arguments.accrual_times[i]
        } else {
          values[i] = gaussian_capfloor_optionlet_price(
              model,
              grid,
              probabilities,
              fixing_date,
              value_date,
              payment_date,
              arguments.accrual_times[i],
              strike,
              true,
              ibor_index,
              self.discount_curve,
              fixing_time,
              self.extrapolate_payoff,
              self.flat_payoff_extrapolation,
            ) *
            model.numeraire(0.0, y=0.0, yts=self.discount_curve) *
            multiplier
        }
      }
      if type_ == @capfloor.Floor || type_ == @capfloor.Collar {
        let strike = arguments.floor_rates[i]
        let floorlet = if fixing_date <= settlement {
          (-(arguments.forwards[i] - strike)).max(0.0) *
          multiplier *
          arguments.accrual_times[i]
        } else {
          gaussian_capfloor_optionlet_price(
            model,
            grid,
            probabilities,
            fixing_date,
            value_date,
            payment_date,
            arguments.accrual_times[i],
            strike,
            false,
            ibor_index,
            self.discount_curve,
            fixing_time,
            self.extrapolate_payoff,
            self.flat_payoff_extrapolation,
          ) *
          model.numeraire(0.0, y=0.0, yts=self.discount_curve) *
          multiplier
        }
        if type_ == @capfloor.Floor {
          values[i] = floorlet
        } else {
          values[i] -= floorlet
        }
      }
      value += values[i]
    }
  }
  let results = self.engine.get_results()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  results.additional_results.set("optionletsPrice", @valuation.Vector(values))
  results.additional_results.set(
    "optionletsAtmForward",
    @valuation.Vector(forwards),
  )
}

///|
pub impl @capfloor.CapFloorEngine for Gaussian1dCapFloorEngine with fn core(
  self,
) {
  self.engine.engine()
}

///|
pub impl @observe.Observable for Gaussian1dCapFloorEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dCapFloorEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dCapFloorEngine with fn publish_self(
  self,
) {
  @capfloor.publish_cap_floor_engine(self)
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dCapFloorEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
