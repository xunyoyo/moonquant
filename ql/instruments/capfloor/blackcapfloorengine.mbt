// Ported from QuantLib v1.44 ql/pricingengines/capfloor/blackcapfloorengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/blackcapfloorengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006, 2007 StatPro Italia srl
// Copyright (C) 2015 Michael von den Driesch
// Copyright (C) 2019 Wojciech Ślusarski

///|
pub struct BlackCapFloorEngine {
  priv core : @valuation.GenericEngine[
    CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv volatility_ : @observe.Handle[&@optionlet.OptionletVolatilityStructure]
  priv displacement_ : Double
}

///|
fn optionlet_handle(
  value : &@optionlet.OptionletVolatilityStructure,
) -> @observe.Handle[&@optionlet.OptionletVolatilityStructure] raise @base.QlError {
  let handle : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(fn(
      value : &@optionlet.OptionletVolatilityStructure,
    ) {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(Some(value))
  handle
}

///|
pub fn BlackCapFloorEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  displacement? : Double,
) -> Self raise @base.QlError {
  let surface = volatility.get()
  let vol_type = @optionlet.OptionletVolatilityStructure::volatility_type(
    surface,
  )
  @base.ql_require(
    vol_type == @volatility.ShiftedLognormal,
    "BlackCapFloorEngine should only be used for vol surfaces stripped with shifted log normal model. Options were stripped with model \{vol_type}",
  )
  let surface_displacement = @optionlet.OptionletVolatilityStructure::displacement(
    surface,
  )
  let shift = displacement.unwrap_or(@base.null())
  if @base.is_null(shift) {
    return BlackCapFloorEngine::from_inputs(
      discount_curve, volatility, surface_displacement, true,
    )
  }
  @base.ql_require(
    shift == surface_displacement,
    "Displacement used for stripping and provided for pricing differ. Model displacement was : \{surface_displacement}",
  )
  BlackCapFloorEngine::from_inputs(discount_curve, volatility, shift, true)
}

///|
fn BlackCapFloorEngine::from_inputs(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  displacement : Double,
  observe_volatility : Bool,
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(discount_curve))
  if observe_volatility {
    node.register_with(@observe.Observable::node(volatility))
  }
  {
    core,
    discount_curve,
    volatility_: volatility,
    displacement_: displacement,
  }
}

///|
pub fn BlackCapFloorEngine::with_volatility(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : Double,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
) -> Self raise @base.QlError {
  let surface = @optionlet.ConstantOptionletVolatility::with_settlement_days(
    0,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.Following,
    volatility,
    day_counter,
  )
  BlackCapFloorEngine::from_inputs(
    discount_curve,
    optionlet_handle(surface),
    displacement,
    false,
  )
}

///|
pub fn BlackCapFloorEngine::with_quote(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
) -> Self raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let value = @optionlet.ConstantOptionletVolatility::with_settlement_days_quote(
    0,
    calendar,
    @time.Following,
    volatility,
    day_counter,
  )
  BlackCapFloorEngine::from_inputs(
    discount_curve,
    optionlet_handle(value),
    displacement,
    true,
  )
}

///|
pub fn BlackCapFloorEngine::termStructure(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve
}

///|
pub impl CapFloorEngine for BlackCapFloorEngine with fn atm_discount_curve(self) {
  Some(self.termStructure())
}

///|
pub fn BlackCapFloorEngine::volatility(
  self : Self,
) -> @observe.Handle[&@optionlet.OptionletVolatilityStructure] {
  self.volatility_
}

///|
pub fn BlackCapFloorEngine::displacement(self : Self) -> Double {
  self.displacement_
}

///|
pub impl CapFloorEngine for BlackCapFloorEngine with fn core(self) {
  self.core
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCapFloorEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCapFloorEngine with fn publish_self(
  self,
) {
  publish_cap_floor_engine(self)
}

///|
pub fn BlackCapFloorEngine::calculate(self : Self) -> Unit raise @base.QlError {
  let args = self.core.get_arguments()
  let results = self.core.get_results()
  let type_ = match args.type_ {
    Some(value) => value
    None => @base.ql_fail("null cap/floor type")
  }
  let n = args.start_dates.length()
  let values = Array::make(n, 0.0)
  let deltas = Array::make(n, 0.0)
  let vegas = Array::make(n, 0.0)
  let std_devs = Array::make(n, 0.0)
  let discounts = Array::make(n, 0.0)
  let today = @curvebase.TermStructure::reference_date(self.volatility_.get())
  let settlement = @curvebase.TermStructure::reference_date(
    self.discount_curve.get(),
  )
  let mut value = 0.0
  let mut vega = 0.0
  for i in 0..<n {
    let payment_date = args.end_dates[i]
    if payment_date > settlement {
      let discount = self.discount_curve.get().discount(payment_date)
      discounts[i] = discount
      let accrual_factor = args.nominals[i] *
        args.gearings[i] *
        args.accrual_times[i]
      let discounted_accrual = discount * accrual_factor
      let forward = args.forwards[i]
      let fixing_date = args.fixing_dates[i]
      let sqrt_time = if fixing_date > today {
        @curvebase.TermStructure::time_from_reference(
          self.volatility_.get(),
          fixing_date,
        ).sqrt()
      } else {
        0.0
      }
      if type_ == Cap || type_ == Collar {
        let strike = args.cap_rates[i]
        if sqrt_time > 0.0 {
          std_devs[i] = @optionlet.OptionletVolatilityStructure::black_variance_date(
            self.volatility_.get(),
            fixing_date,
            strike,
          ).sqrt()
          vegas[i] = @formulas.black_formula_std_dev_derivative(
              strike,
              forward,
              std_devs[i],
              discount=discounted_accrual,
              displacement=self.displacement_,
            ) *
            sqrt_time
          deltas[i] = @formulas.black_formula_asset_itm_probability(
            @valuation.Call,
            strike,
            forward,
            std_devs[i],
            displacement=self.displacement_,
          )
        }
        values[i] = @formulas.black_formula(
          @valuation.Call,
          strike,
          forward,
          std_devs[i],
          discount=discounted_accrual,
          displacement=self.displacement_,
        )
      }
      if type_ == Floor || type_ == Collar {
        let strike = args.floor_rates[i]
        let mut floorlet_vega = 0.0
        let mut floorlet_delta = 0.0
        if sqrt_time > 0.0 {
          std_devs[i] = @optionlet.OptionletVolatilityStructure::black_variance_date(
            self.volatility_.get(),
            fixing_date,
            strike,
          ).sqrt()
          floorlet_vega = @formulas.black_formula_std_dev_derivative(
              strike,
              forward,
              std_devs[i],
              discount=discounted_accrual,
              displacement=self.displacement_,
            ) *
            sqrt_time
          floorlet_delta = -@formulas.black_formula_asset_itm_probability(
            @valuation.Put,
            strike,
            forward,
            std_devs[i],
            displacement=self.displacement_,
          )
        }
        let floorlet = @formulas.black_formula(
          @valuation.Put,
          strike,
          forward,
          std_devs[i],
          discount=discounted_accrual,
          displacement=self.displacement_,
        )
        if type_ == Floor {
          values[i] = floorlet
          vegas[i] = floorlet_vega
          deltas[i] = floorlet_delta
        } else {
          values[i] -= floorlet
          vegas[i] -= floorlet_vega
          deltas[i] -= floorlet_delta
        }
      }
      value += values[i]
      vega += vegas[i]
    }
  }
  results.set_values(value~)
  results.additional_results.set("vega", @valuation.Real(vega))
  results.additional_results.set("optionletsPrice", @valuation.Vector(values))
  results.additional_results.set("optionletsVega", @valuation.Vector(vegas))
  results.additional_results.set("optionletsDelta", @valuation.Vector(deltas))
  results.additional_results.set(
    "optionletsDiscountFactor",
    @valuation.Vector(discounts),
  )
  results.additional_results.set(
    "optionletsAtmForward",
    @valuation.Vector(args.forwards.copy()),
  )
  if type_ != Collar {
    results.additional_results.set(
      "optionletsStdDev",
      @valuation.Vector(std_devs),
    )
  }
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCapFloorEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @observe.Observable for BlackCapFloorEngine with fn node(self) {
  @observe.Observable::node(self.core)
}
