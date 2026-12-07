///|
struct BarrierTestEngine {
  core : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
impl @observe.Observable for BarrierTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BarrierTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for BarrierTestEngine with fn calculate(
  self,
) raise {
  let barrier_type = self.core.get_arguments().barrier_type.unwrap()
  assert_false(@options.barrier_triggered(self, 100.0))
  match barrier_type {
    @instruments.DownIn | @instruments.DownOut => {
      assert_true(@options.barrier_triggered(self, 99.0))
      assert_false(@options.barrier_triggered(self, 101.0))
    }
    @instruments.UpIn | @instruments.UpOut => {
      assert_false(@options.barrier_triggered(self, 99.0))
      assert_true(@options.barrier_triggered(self, 101.0))
    }
  }
  let value = self.core.get_arguments().rebate.unwrap()
  self.core.get_results().instrument_results.set_values(value~)
}

///|
impl @options.BarrierOptionEngine for BarrierTestEngine with fn core(self) {
  self.core
}

///|
test "barrier NPV supplies barrier terms and triggers only beyond the barrier" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(10))
    let engine : BarrierTestEngine = {
      core: @valuation.GenericEngine::new(
        @options.BarrierOptionArguments::new(),
        @instruments.OneAssetOptionResults::new(),
      ),
    }
    let barriers : Array[@instruments.Barrier] = [DownIn, DownOut, UpIn, UpOut]
    for barrier_type in barriers {
      let option = @options.BarrierOption::new(
        barrier_type, 100.0, 3.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      assert_eq(@valuation.Instrument::npv(option), 3.0)
    }
  })
}
