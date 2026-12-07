// Ported from QuantLib v1.44 ql/pricingengines/genericmodelengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2009 StatPro Italia srl

///|
/// Shared state for pricing engines tied to a model. `model` corresponds to
/// the C++ protected member `model_`.
pub struct GenericModelEngine[Model, Arguments, Results] {
  priv engine : @valuation.GenericEngine[Arguments, Results]
  priv model : @observe.Handle[Model]
}

///|
/// Constructs the generic engine state and registers its node with the model
/// handle, as in the C++ constructor.
pub fn[Model : @observe.Observable, Arguments, Results] GenericModelEngine::new(
  arguments : Arguments,
  results : Results,
  model? : @observe.Handle[Model],
) -> GenericModelEngine[Model, Arguments, Results] raise @base.QlError {
  let engine = @valuation.GenericEngine::new(arguments, results)
  let model = match model {
    Some(model) => model
    None =>
      @observe.Handle::new(fn(model : Model) {
        @observe.Observable::node(model)
      })
  }
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(model),
  )
  { engine, model, }
}

///|
/// Constructs the base from a model object. The model is wrapped in an
/// observable handle so notifications use the shared handle implementation.
pub fn[Model : @observe.Observable, Arguments, Results] GenericModelEngine::from_model(
  arguments : Arguments,
  results : Results,
  model : Model,
) -> GenericModelEngine[Model, Arguments, Results] raise @base.QlError {
  let handle = @observe.Handle::new(fn(model : Model) {
    @observe.Observable::node(model)
  })
  handle.link_to(Some(model))
  GenericModelEngine::new(arguments, results, model=handle)
}

///|
/// Returns the protected C++ model handle for use by derived engines.
pub fn[Model, Arguments, Results] GenericModelEngine::model(
  self : GenericModelEngine[Model, Arguments, Results],
) -> @observe.Handle[Model] {
  self.model
}

///|
/// Returns the inherited generic engine state.
pub fn[Model, Arguments, Results] GenericModelEngine::engine(
  self : GenericModelEngine[Model, Arguments, Results],
) -> @valuation.GenericEngine[Arguments, Results] {
  self.engine
}

///|
/// Returns the generic engine's observable node.
pub impl[Model, Arguments, Results] @observe.Observable for GenericModelEngine[
  Model,
  Arguments,
  Results,
] with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
/// Returns the inherited engine arguments.
pub fn[Model, Arguments, Results] GenericModelEngine::get_arguments(
  self : GenericModelEngine[Model, Arguments, Results],
) -> Arguments {
  self.engine.get_arguments()
}

///|
/// Returns the inherited engine results.
pub fn[Model, Arguments, Results] GenericModelEngine::get_results(
  self : GenericModelEngine[Model, Arguments, Results],
) -> Results {
  self.engine.get_results()
}

///|
/// Resets the inherited engine results.
pub fn[Model, Arguments, Results : @valuation.PricingEngineResults] GenericModelEngine::reset(
  self : GenericModelEngine[Model, Arguments, Results],
) -> Unit {
  self.engine.reset()
}

///|
/// Touches the inherited engine's observable node.
pub fn[Model, Arguments, Results] GenericModelEngine::update(
  self : GenericModelEngine[Model, Arguments, Results],
) -> Unit {
  self.engine.update()
}

///|
