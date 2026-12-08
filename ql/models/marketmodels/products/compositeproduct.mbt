// Ported from QuantLib v1.44 ql/models/marketmodels/products/compositeproduct.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/compositeproduct.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// State for a component held by a composite market-model product.
pub struct CompositeSubProduct {
  pub product : &@marketmodels.MarketModelMultiProduct
  pub multiplier : Double
  pub mut number_of_cashflows : Array[Int32]
  pub mut cashflows : Array[Array[@marketmodels.CashFlow]]
  pub mut time_indices : Array[Int32]
  pub mut done : Bool
}

///|
/// Shared state and protected working data for `MarketModelComposite`.
pub struct MarketModelCompositeBase {
  pub mut components : Array[CompositeSubProduct]
  pub mut rate_times : Array[Double]
  pub mut evolution_times : Array[Double]
  pub mut evolution_description : @marketmodels.EvolutionDescription
  pub mut finalized : Bool
  pub mut current_index : Int32
  pub mut cashflow_times : Array[Double]
  pub mut all_evolution_times : Array[Array[Double]]
  pub mut is_in_subset : Array[Array[Bool]]
}

///|
pub fn MarketModelCompositeBase::new() -> Self {
  {
    components: [],
    rate_times: [],
    evolution_times: [],
    evolution_description: @marketmodels.EvolutionDescription::default(),
    finalized: false,
    current_index: 0,
    cashflow_times: [],
    all_evolution_times: [],
    is_in_subset: [],
  }
}

///|
/// Composite product facilities. The C++ class remains abstract because
/// subclasses provide the per-step product interface. Its protected state is
/// available through this base object, as approved by K0016.
pub(open) trait MarketModelComposite: @marketmodels.MarketModelMultiProduct {
  fn base(Self) -> MarketModelCompositeBase
  fn evolution_checked(Self) -> @marketmodels.EvolutionDescription raise @base.QlError = _
  fn suggested_numeraires_checked(Self) -> Array[Int32] raise @base.QlError = _
  fn possible_cash_flow_times_checked(Self) -> Array[Double] raise @base.QlError = _
  fn composite_evolution(Self) -> @marketmodels.EvolutionDescription = _
  fn composite_suggested_numeraires(Self) -> Array[Int32] = _
  fn composite_possible_cash_flow_times(Self) -> Array[Double] = _
  fn composite_reset(Self) -> Unit = _
  fn add(Self, &@marketmodels.MarketModelMultiProduct, multiplier? : Double) -> Unit raise @base.QlError = _
  fn subtract(
    Self,
    &@marketmodels.MarketModelMultiProduct,
    multiplier? : Double,
  ) -> Unit raise @base.QlError = _
  fn finalize(Self) -> Unit raise @base.QlError = _
  fn size(Self) -> Int32 = _
  fn item(Self, Int32) -> &@marketmodels.MarketModelMultiProduct = _
  fn multiplier(Self, Int32) -> Double = _
}

///|
/// The checked accessor preserves the QL_REQUIRE at compositeproduct.cpp:26.
/// Implement MarketModelMultiProduct::evolution by delegating to this helper.
/// The trait adapter aborts on misuse, per D0225, K0054, and K0057.
impl MarketModelComposite with fn composite_evolution(self) {
  self.evolution_checked() catch {
    error => abort(error.message())
  }
}

///|
impl MarketModelComposite with fn evolution_checked(self) raise @base.QlError {
  let base = self.base()
  @base.ql_require(base.finalized, "composite not finalized")
  base.evolution_description
}

///|
/// The checked accessor preserves the QL_REQUIRE at compositeproduct.cpp:31.
/// Implement MarketModelMultiProduct::suggested_numeraires by delegating here.
/// The trait adapter aborts on misuse, per D0225, K0054, and K0057.
impl MarketModelComposite with fn composite_suggested_numeraires(self) {
  self.suggested_numeraires_checked() catch {
    error => abort(error.message())
  }
}

///|
impl MarketModelComposite with fn suggested_numeraires_checked(self) raise @base.QlError {
  let evolution = self.evolution_checked()
  @marketmodels.terminalMeasure(evolution)
}

///|
/// The checked accessor preserves the QL_REQUIRE at compositeproduct.cpp:36.
/// Implement MarketModelMultiProduct::possible_cash_flow_times by delegating
/// here. The trait adapter aborts on misuse, per D0225, K0054, and K0057.
impl MarketModelComposite with fn composite_possible_cash_flow_times(self) {
  self.possible_cash_flow_times_checked() catch {
    error => abort(error.message())
  }
}

///|
impl MarketModelComposite with fn possible_cash_flow_times_checked(self) raise @base.QlError {
  let base = self.base()
  @base.ql_require(base.finalized, "composite not finalized")
  base.cashflow_times.copy()
}

///|
/// Implement MarketModelMultiProduct::reset by delegating to this helper.
impl MarketModelComposite with fn composite_reset(self) {
  let base = self.base()
  for component in base.components {
    component.product.reset()
    component.done = false
  }
  base.current_index = 0
}

///|
impl MarketModelComposite with fn add(self, product, multiplier~ = 1.0) raise @base.QlError {
  let base = self.base()
  @base.ql_require(!base.finalized, "product already finalized")
  let description = product.evolution()
  if base.components.length() > 0 {
    let first = base.components[0].product.evolution().rate_times()
    let candidate = description.rate_times()
    @base.ql_require(
      first.length() == candidate.length() && first == candidate,
      "incompatible rate times",
    )
  }
  let copied = product.clone()
  base.components.push({
    product: copied,
    multiplier,
    number_of_cashflows: [],
    cashflows: [],
    time_indices: [],
    done: false,
  })
  base.all_evolution_times.push(description.evolution_times())
}

///|
impl MarketModelComposite with fn subtract(self, product, multiplier~ = 1.0) raise @base.QlError {
  self.add(product, multiplier=-multiplier)
}

///|
impl MarketModelComposite with fn finalize(self) raise @base.QlError {
  let base = self.base()
  @base.ql_require(!base.finalized, "product already finalized")
  @base.ql_require(base.components.length() > 0, "no sub-product provided")

  let first_description = base.components[0].product.evolution()
  base.rate_times = first_description.rate_times()
  @marketmodels.mergeTimes(
    base.all_evolution_times,
    base.evolution_times,
    base.is_in_subset,
  )

  let all_cashflow_times : Array[Double] = []
  for component in base.components {
    let product = component.product
    let times = product.possible_cash_flow_times()
    for time in times {
      all_cashflow_times.push(time)
    }
    component.number_of_cashflows = Array::make(product.number_of_products(), 0)
    component.cashflows = []
    for _ in 0..<product.number_of_products() {
      component.cashflows.push(
        Array::make(
          product.max_number_of_cash_flows_per_product_per_step(),
          @marketmodels.CashFlow::new(0, 0.0),
        ),
      )
    }
  }

  all_cashflow_times.sort()
  let mut previous : Double? = None
  for time in all_cashflow_times {
    if previous != Some(time) {
      base.cashflow_times.push(time)
      previous = Some(time)
    }
  }

  for component in base.components {
    let product_times = component.product.possible_cash_flow_times()
    component.time_indices = Array::make(product_times.length(), 0)
    for j in 0..<product_times.length() {
      let mut found = 0
      while found < base.cashflow_times.length() &&
            base.cashflow_times[found] != product_times[j] {
        found += 1
      }
      component.time_indices[j] = found
    }
  }

  base.evolution_description = @marketmodels.EvolutionDescription::new(
    base.rate_times,
    evolution_times=base.evolution_times,
  )
  base.finalized = true
}

///|
impl MarketModelComposite with fn size(self) {
  self.base().components.length()
}

///|
impl MarketModelComposite with fn item(self, index) {
  self.base().components[index].product
}

///|
impl MarketModelComposite with fn multiplier(self, index) {
  self.base().components[index].multiplier
}
