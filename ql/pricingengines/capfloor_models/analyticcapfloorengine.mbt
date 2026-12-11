// Ported from QuantLib v1.44 ql/pricingengines/capfloor/analyticcapfloorengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/analyticcapfloorengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb

///|
/// Analytic pricing using an affine model's discount-bond options.
pub struct AnalyticCapFloorEngine {
  priv engine : @framework.GenericModelEngine[
    &@models.AffineModel,
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
/// The optional curve supplies dates when the model has no term structure.
pub fn AnalyticCapFloorEngine::new(
  model : &@models.AffineModel,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> AnalyticCapFloorEngine raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @capfloor.CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
  )
  let term_structure = match term_structure {
    Some(curve) => curve
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(term_structure),
  )
  { engine, term_structure, }
}

///|
/// Inherited protected model handle, exposed for derived engines (K0016).
pub fn AnalyticCapFloorEngine::model(
  self : AnalyticCapFloorEngine,
) -> @observe.Handle[&@models.AffineModel] {
  self.engine.model()
}

///|
pub fn AnalyticCapFloorEngine::calculate(
  self : AnalyticCapFloorEngine,
) -> Unit raise {
  @base.ql_require(!self.engine.model().empty(), "null model")
  let model = self.engine.model().get()
  // D0293 preserves the C++ dynamic_pointer_cast from AffineModel.
  let curve = match
    @models.AffineModel::as_term_structure_consistent_model(model) {
    Some(tsmodel) =>
      @models.TermStructureConsistentModel::term_structure(tsmodel).get()
    None => self.term_structure.get()
  }
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let arguments = self.engine.get_arguments()
  let type_ = match arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let settings = @observe.Settings::current()
  let mut include_reference_date_payments = settings.include_reference_date_events()
  if settings.evaluation_date() == Some(reference_date) {
    if settings.include_todays_cash_flows() is Some(include) {
      include_reference_date_payments = include
    }
  }
  let mut value = 0.0
  for i in 0..<arguments.end_dates.length() {
    let fixing_time = day_counter.year_fraction(
      reference_date,
      arguments.fixing_dates[i],
    )
    let payment_time = day_counter.year_fraction(
      reference_date,
      arguments.end_dates[i],
    )
    let not_expired = if include_reference_date_payments {
      payment_time >= 0.0
    } else {
      payment_time > 0.0
    }
    if not_expired {
      let tenor = arguments.accrual_times[i]
      let fixing = arguments.forwards[i]
      if fixing_time <= 0.0 {
        if type_ == @capfloor.Cap || type_ == @capfloor.Collar {
          let discount = @models.AffineModel::discount(model, payment_time)
          value += discount *
            arguments.nominals[i] *
            tenor *
            arguments.gearings[i] *
            (fixing - arguments.cap_rates[i]).max(0.0)
        }
        if type_ == @capfloor.Floor || type_ == @capfloor.Collar {
          let discount = @models.AffineModel::discount(model, payment_time)
          let mult = if type_ == @capfloor.Floor { 1.0 } else { -1.0 }
          value += discount *
            arguments.nominals[i] *
            tenor *
            mult *
            arguments.gearings[i] *
            (arguments.floor_rates[i] - fixing).max(0.0)
        }
      } else {
        let maturity = day_counter.year_fraction(
          reference_date,
          arguments.start_dates[i],
        )
        if type_ == @capfloor.Cap || type_ == @capfloor.Collar {
          let temp = 1.0 + arguments.cap_rates[i] * tenor
          value += arguments.nominals[i] *
            arguments.gearings[i] *
            temp *
            @models.AffineModel::discount_bond_option(
              model,
              @valuation.Put,
              1.0 / temp,
              maturity,
              payment_time,
            )
        }
        if type_ == @capfloor.Floor || type_ == @capfloor.Collar {
          let temp = 1.0 + arguments.floor_rates[i] * tenor
          let mult = if type_ == @capfloor.Floor { 1.0 } else { -1.0 }
          value += arguments.nominals[i] *
            arguments.gearings[i] *
            temp *
            mult *
            @models.AffineModel::discount_bond_option(
              model,
              @valuation.Call,
              1.0 / temp,
              maturity,
              payment_time,
            )
        }
      }
    }
  }
  let results = self.engine.get_results()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
pub impl @observe.Observable for AnalyticCapFloorEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCapFloorEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCapFloorEngine with fn publish_self(
  self,
) {
  @capfloor.publish_cap_floor_engine(self)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCapFloorEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @capfloor.CapFloorEngine for AnalyticCapFloorEngine with fn core(self) {
  self.engine.engine()
}
