// Ported from QuantLib v1.44 ql/termstructures/multicurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/multicurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Eugene Toder
// Copyright (C) 2025 Peter Caspers

///|
/// Statically typed provider for a joint bootstrap (D0233).
/// D0261 preserves the nullable contributor returned by QuantLib.
pub(open) trait MultiCurveBootstrapProvider: @yield.YieldTermStructure {
  fn multi_curve_bootstrap_contributor(Self) -> &MultiCurveBootstrapContributor?
}

///|
/// Owns a group of curves that share a multi-curve bootstrap.
pub struct MultiCurve {
  bootstrapper : MultiCurveBootstrap
  curves : Array[&@yield.YieldTermStructure]
}

///|
/// Creates a multi-curve manager using the requested optimizer configuration.
pub fn MultiCurve::new(
  accuracy? : Double,
  optimizer? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
) -> MultiCurve raise @base.QlError {
  let bootstrapper = match accuracy {
    Some(value) => MultiCurveBootstrap::with_accuracy(value)
    None => {
      let tolerance = 1.0e-10
      let default_optimizer = @optimization.LevenbergMarquardt::new(
        epsfcn=tolerance,
        xtol=tolerance,
        gtol=tolerance,
      )
      let optimizer : &@optimization.OptimizationMethod = match optimizer {
        Some(value) => value
        None => default_optimizer
      }
      let end_criteria = end_criteria.unwrap_or(
        @optimization.EndCriteria::new(
          1000, 10, tolerance, tolerance, tolerance,
        ),
      )
      MultiCurveBootstrap::new(optimizer~, end_criteria~)
    }
  }
  { bootstrapper, curves: [], }
}

///|
/// Adds a curve whose global bootstrap participates in the joint optimizer.
pub fn MultiCurve::add_bootstrapped_curve(
  self : MultiCurve,
  internal_handle : @observe.RelinkableHandle[&@yield.YieldTermStructure],
  curve : &MultiCurveBootstrapProvider,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  @base.ql_require(
    internal_handle.empty(),
    "internal handle must be empty; was the curve added already?",
  )
  let contributor = curve.multi_curve_bootstrap_contributor()
  @base.ql_require(
    contributor is Some(_),
    "curve does not provide a valid multi curve bootstrap contributor",
  )
  self.bootstrapper.add(contributor.unwrap())
  self.add_curve(internal_handle, curve)
}

///|
/// Adds a curve whose value is observed by the joint bootstrap.
pub fn MultiCurve::add_non_bootstrapped_curve(
  self : MultiCurve,
  internal_handle : @observe.RelinkableHandle[&@yield.YieldTermStructure],
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  @base.ql_require(
    internal_handle.empty(),
    "internal handle must be empty; was the curve added already?",
  )
  self.bootstrapper.add_observer(@observe.Observable::node(curve))
  self.add_curve(internal_handle, curve)
}

///|
/// Installs both handles and connects the curves' input revisions.
fn MultiCurve::add_curve(
  self : MultiCurve,
  internal_handle : @observe.RelinkableHandle[&@yield.YieldTermStructure],
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let node = @observe.Observable::node(curve)
  // The observe package propagates revisions by pulling dependencies. Copying
  // each curve's input dependencies to its peers gives every curve the same
  // invalidation set without adding edges between curve nodes. This is the
  // pull-based equivalent of C++ MultiCurve::update forwarding.
  for existing in self.curves {
    let existing_node = @observe.Observable::node(existing)
    existing_node.register_with_observables(node)
    node.register_with_observables(existing_node)
  }

  // Internal handles intentionally do not observe their curve. This is the
  // cycle break used by C++ Handle::linkTo(..., false).
  internal_handle.link_to(Some(curve), register_as_observer=false)
  let external_handle = @observe.Handle::new(fn(
    value : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(value)
  })
  external_handle.link_to(Some(curve))
  self.curves.push(curve)
  external_handle
}
