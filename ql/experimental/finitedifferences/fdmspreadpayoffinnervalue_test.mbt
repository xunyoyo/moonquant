///|
struct IncrementedInnerValue {
  parent : &@models.FdmInnerValueCalculator
  average : (
    &@models.FdmInnerValueCalculator,
    @grid.FdmLinearOpIterator,
    Double,
  ) -> Double raise
}

///|
impl @models.FdmInnerValueCalculator for IncrementedInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.parent.innerValue(iter, t) + 1.0
}

///|
impl @models.FdmInnerValueCalculator for IncrementedInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  (self.average)(self, iter, t)
}

///|
test "OU, jump and spread averages use the most derived inner value" {
  let axis = @grid.Uniform1dMesher::new(0.0, 2.0, 3)
  let mesher = @grid.FdmMesherComposite::two(axis, axis)
  let payoff = @instruments.PlainVanillaPayoff::new(Call, 0.0)
  let ou = FdmExpExtOUInnerValueCalculator::new(payoff, mesher)
  let jump = FdmExtOUJumpModelInnerValue::new(payoff, mesher)
  let spread = FdmSpreadPayoffInnerValue::new(
    @options.SpreadBasketPayoff::new(payoff),
    ou,
    jump,
  )
  let iter = mesher.layout().begin()
  fn check_average(
    parent : &@models.FdmInnerValueCalculator,
    average : (
      &@models.FdmInnerValueCalculator,
      @grid.FdmLinearOpIterator,
      Double,
    ) -> Double raise,
    expected : Double,
  ) -> Unit raise {
    assert_eq(parent.avgInnerValue(iter, 0.0), expected)
    let child : &@models.FdmInnerValueCalculator = IncrementedInnerValue::{
      parent,
      average,
    }
    let grandchild : &@models.FdmInnerValueCalculator = IncrementedInnerValue::{
      parent: child,
      average,
    }
    assert_eq(child.avgInnerValue(iter, 0.0), expected + 1.0)
    assert_eq(grandchild.avgInnerValue(iter, 0.0), expected + 2.0)
  }
  check_average(ou, (receiver, i, t) => ou.avgInnerValue(i, t, receiver~), 1.0)
  check_average(
    jump,
    (receiver, i, t) => jump.avgInnerValue(i, t, receiver~),
    1.0,
  )
  check_average(
    spread,
    (receiver, i, t) => spread.avgInnerValue(i, t, receiver~),
    0.0,
  )
}
