///|
struct BootstrapHelperDateTestDouble {
  base : BootstrapHelperBase
  relative_base : RelativeDateBootstrapHelperBase
}

///|
impl @observe.Observable for BootstrapHelperDateTestDouble with fn node(self) {
  self.base.node
}

///|
impl BootstrapHelper for BootstrapHelperDateTestDouble with fn base(self) {
  self.base
}

///|
impl BootstrapHelper for BootstrapHelperDateTestDouble with fn implied_quote(
  _self,
) raise {
  0.0
}

///|
impl RelativeDateBootstrapHelper for BootstrapHelperDateTestDouble with fn relative_date_base(
  self,
) {
  self.relative_base
}

///|
fn bootstrap_helper_initialize_test_date(
  base : BootstrapHelperBase,
) -> Unit raise @base.QlError {
  let date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  let maturity = date.add_period(@time.Period::new(1, @time.Months))
  base.set_pillar_date(maturity)
}

///|
struct BootstrapHelperLatestDateTestDouble {
  base : BootstrapHelperBase
}

///|
impl @observe.Observable for BootstrapHelperLatestDateTestDouble with fn node(
  self,
) {
  self.base.node
}

///|
impl BootstrapHelper for BootstrapHelperLatestDateTestDouble with fn base(self) {
  self.base
}

///|
impl BootstrapHelper for BootstrapHelperLatestDateTestDouble with fn implied_quote(
  _self,
) raise {
  0.0
}

///|
impl BootstrapHelper for BootstrapHelperLatestDateTestDouble with fn latest_date(
  _self,
) {
  @time.Date::new(2026, 6, 3) catch {
    _ => @time.Date::min_date()
  }
}

///|
fn bootstrap_helper_test_quote_handle() -> @observe.Handle[&@quotes.Quote] {
  @observe.Handle::new(@observe.Observable::node)
}

///|
test "bootstrap helper preserves empty quote handles" {
  let quote = bootstrap_helper_test_quote_handle()
  let base = BootstrapHelperBase::new(@quotes.ExistingHandle(quote))
  let helper : BootstrapHelperDateTestDouble = {
    base,
    relative_base: RelativeDateBootstrapHelperBase::new(base, fn() raise @base.QlError {
      bootstrap_helper_initialize_test_date(base)
    }),
  }
  let helper_view : &BootstrapHelper = helper
  assert_true(helper_view.quote().empty())
  quote.reset()
  assert_true(helper_view.quote().empty())
}

///|
test "relative bootstrap helper refreshes pillar date on read" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 2, 2)))
    let base = BootstrapHelperBase::new(
      @quotes.ExistingHandle(bootstrap_helper_test_quote_handle()),
    )
    base.set_pillar_date(@time.Date::new(2026, 3, 2))
    let helper : BootstrapHelperDateTestDouble = {
      base,
      relative_base: RelativeDateBootstrapHelperBase::new(base, fn() raise @base.QlError {
        bootstrap_helper_initialize_test_date(base)
      }),
    }
    let helper_view : &BootstrapHelper = helper

    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 2, 3)))

    assert_eq(helper_view.pillar_date(), @time.Date::new(2026, 3, 3))
  })
}

///|
test "pillar date fallback dispatches to overridden latest date" {
  let helper = BootstrapHelperLatestDateTestDouble::{
    base: BootstrapHelperBase::new(
      @quotes.ExistingHandle(bootstrap_helper_test_quote_handle()),
    ),
  }
  let helper_view : &BootstrapHelper = helper
  assert_eq(helper_view.pillar_date(), @time.Date::new(2026, 6, 3))
}

///|
test "bootstrap helper returns null when both latest and pillar dates are unset" {
  let base = BootstrapHelperBase::new(@quotes.Value(0.0))
  let helper : BootstrapHelperDateTestDouble = {
    base,
    relative_base: RelativeDateBootstrapHelperBase::new(
      base,
      () => (),
      update_dates=false,
    ),
  }
  let helper_view : &BootstrapHelper = helper
  assert_true(@base.is_null(helper_view.latest_date()))
  assert_true(@base.is_null(helper_view.pillar_date()))

  let pillar_date = @time.Date::new(2026, 3, 2)
  base.set_pillar_date(pillar_date)
  assert_eq(helper_view.latest_date(), pillar_date)
}

///|
test "relative bootstrap helper explicitly updates dates during deferred notifications" {
  @observe.with_saved_settings(fn() raise {
    @observe.ObservableSettings::enable_updates()
    defer @observe.ObservableSettings::enable_updates()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 2, 2)))
    let base = BootstrapHelperBase::new(@quotes.Value(0.0))
    let helper : BootstrapHelperDateTestDouble = {
      base,
      relative_base: RelativeDateBootstrapHelperBase::new(base, fn() raise @base.QlError {
        bootstrap_helper_initialize_test_date(base)
      }),
    }
    let helper_view : &BootstrapHelper = helper
    bootstrap_helper_initialize_test_date(base)

    @observe.ObservableSettings::disable_updates(deferred=true)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 2, 3)))
    assert_eq(helper_view.pillar_date(), @time.Date::new(2026, 3, 2))

    helper_view.update()

    assert_eq(helper_view.pillar_date(), @time.Date::new(2026, 3, 3))
  })
}

///|
test "relative bootstrap helper keeps dates when the deferred evaluation date returns to its original value" {
  @observe.with_saved_settings(fn() raise {
    @observe.ObservableSettings::enable_updates()
    defer @observe.ObservableSettings::enable_updates()
    let evaluation_date = @time.Date::new(2026, 2, 2)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let base = BootstrapHelperBase::new(@quotes.Value(0.0))
    let initialization_count = Ref(0)
    let initialize_dates = fn() raise @base.QlError {
      initialization_count.val += 1
      bootstrap_helper_initialize_test_date(base)
    }
    let helper : BootstrapHelperDateTestDouble = {
      base,
      relative_base: RelativeDateBootstrapHelperBase::new(
        base, initialize_dates,
      ),
    }
    let helper_view : &BootstrapHelper = helper
    initialize_dates()

    @observe.ObservableSettings::disable_updates(deferred=true)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 2, 3)))
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    @observe.ObservableSettings::enable_updates()

    assert_eq(helper_view.pillar_date(), @time.Date::new(2026, 3, 2))
    assert_eq(initialization_count.val, 1)
  })
}
