// Ported from QuantLib v1.44 ql/instruments/bonds/btp.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/btp.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Ferdinando Ametrano

///|
fn italian_treasury_schedule(
  start_date : @time.Date,
  maturity_date : @time.Date,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::new(
    start_date,
    maturity_date,
    @time.Period::new(6, @time.Months),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    true,
  )
}

///|
fn btp_day_counter() -> @time.DayCounter {
  @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
}

///|
/// Italian Treasury floating-rate bond indexed to six-month Euribor.
pub struct CCTEU {
  priv bond : @bonds.FloatingRateBond
}

///|
pub fn CCTEU::new(
  maturity_date : @time.Date,
  spread : Double,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  start_date~ : @time.Date = @base.null(),
  issue_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let schedule = italian_treasury_schedule(start_date, maturity_date)
  let index = @ibor.Euribor6M::new(forwarding?).as_ibor_index()
  let bond = @bonds.FloatingRateBond::new(
    2,
    100.0,
    schedule,
    index,
    @daycounters.Actual360::new().to_day_counter(),
    payment_convention=@time.Following,
    fixing_days=@indexes.InterestRateIndex::fixing_days(index),
    spreads=[spread],
    issue_date~,
  )
  { bond, }
}

///|
pub fn CCTEU::accruedAmount(
  self : Self,
  date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  @bonds.Bond::accrued_amount(self, date~)
}

///|
pub impl @bonds.Bond for CCTEU with fn bond_base(self) {
  @bonds.Bond::bond_base(self.bond)
}

///|
pub impl @bonds.Bond for CCTEU with fn accrued_amount(
  self,
  date~ = @base.null(),
) {
  @math.closest_rounding(5).round(
    @bonds.BondBase::accrued_amount_for(self, date~),
  )
}

///|
pub impl @observe.Observable for CCTEU with fn node(self) {
  @observe.Observable::node(self.bond)
}

///|
pub impl @valuation.Instrument for CCTEU with fn base(self) {
  @valuation.Instrument::base(self.bond)
}

///|
pub impl @valuation.Instrument for CCTEU with fn is_expired(self) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for CCTEU with fn setup_expired(self) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for CCTEU with fn deep_update(self) {
  @bonds.Bond::deep_update_bond(self)
}

///|
/// Italian Treasury fixed-rate bond with semiannual coupons.
pub struct BTP {
  priv bond : @bonds.FixedRateBond
}

///|
pub fn BTP::new(
  maturity_date : @time.Date,
  fixed_rate : Double,
  start_date~ : @time.Date = @base.null(),
  issue_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  BTP::with_redemption(
    maturity_date,
    fixed_rate,
    100.0,
    start_date~,
    issue_date~,
  )
}

///|
/// Constructs a legacy BTP with the specified redemption per 100 of face value.
pub fn BTP::with_redemption(
  maturity_date : @time.Date,
  fixed_rate : Double,
  redemption : Double,
  start_date~ : @time.Date = @base.null(),
  issue_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let bond = @bonds.FixedRateBond::new(
    2,
    100.0,
    italian_treasury_schedule(start_date, maturity_date),
    [fixed_rate],
    btp_day_counter(),
    payment_convention=@time.ModifiedFollowing,
    redemption~,
    issue_date~,
    payment_calendar=@time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    ),
  )
  { bond, }
}

///|
pub fn BTP::frequency(self : Self) -> @time.Frequency {
  self.bond.frequency()
}

///|
pub fn BTP::dayCounter(self : Self) -> @time.DayCounter {
  self.bond.dayCounter()
}

///|
pub fn BTP::firstPeriodDayCounter(self : Self) -> @time.DayCounter {
  self.bond.firstPeriodDayCounter()
}

///|
pub fn BTP::accruedAmount(
  self : Self,
  date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  @bonds.Bond::accrued_amount(self, date~)
}

///|
/// Computes yield from a clean price using Actual/Actual ISMA and annual compounding.
pub fn BTP::yield(
  self : Self,
  clean_price : Double,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-8,
  max_evaluations~ : Int32 = 100,
) -> Double raise @base.QlError {
  let bond : &@bonds.Bond = self
  bond.yield_from_price(
    @bonds.BondPrice::new(clean_price, @bonds.Clean),
    btp_day_counter(),
    @curvebase.Compounded,
    @time.Annual,
    settlement_date~,
    accuracy~,
    max_evaluations~,
  )
}

///|
pub impl @bonds.Bond for BTP with fn bond_base(self) {
  @bonds.Bond::bond_base(self.bond)
}

///|
pub impl @bonds.Bond for BTP with fn accrued_amount(self, date~ = @base.null()) {
  @math.closest_rounding(5).round(
    @bonds.BondBase::accrued_amount_for(self, date~),
  )
}

///|
pub impl @observe.Observable for BTP with fn node(self) {
  @observe.Observable::node(self.bond)
}

///|
pub impl @valuation.Instrument for BTP with fn base(self) {
  @valuation.Instrument::base(self.bond)
}

///|
pub impl @valuation.Instrument for BTP with fn is_expired(self) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for BTP with fn setup_expired(self) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for BTP with fn deep_update(self) {
  @bonds.Bond::deep_update_bond(self)
}

///|
/// Basket of BTPs weighted by their outstanding amounts.
pub struct RendistatoBasket {
  priv bonds : Array[BTP]
  priv amounts : Array[Double]
  priv quotes : Array[@observe.Handle[&@quotes.Quote]]
  priv total : Double
  priv weights_ : Array[Double]
  priv node_ : @observe.Node
}

///|
pub fn RendistatoBasket::new(
  btps : ArrayView[BTP],
  outstandings : ArrayView[Double],
  clean_price_quotes : ArrayView[@observe.Handle[&@quotes.Quote]],
) -> Self raise @base.QlError {
  let size = btps.length()
  @base.ql_require(size != 0, "empty RendistatoCalculator Basket")
  @base.ql_require(
    outstandings.length() == size,
    "mismatch between number of BTPs (\{size}) and number of outstandings (\{outstandings.length()})",
  )
  @base.ql_require(
    clean_price_quotes.length() == size,
    "mismatch between number of BTPs (\{size}) and number of clean prices quotes (\{clean_price_quotes.length()})",
  )
  for i, amount in outstandings {
    if !(amount >= 0.0) {
      let bond : &@bonds.Bond = btps[i]
      @base.ql_require(
        false,
        "negative outstanding for \{@base.ordinal(i)} bond, maturity \{bond.maturity_date()}",
      )
    }
  }
  let mut total = 0.0
  for amount in outstandings {
    total += amount
  }
  let weights_ = Array::makei(size, i => outstandings[i] / total)
  let node_ = @observe.Node::new()
  for quote in clean_price_quotes {
    node_.register_with(@observe.Observable::node(quote))
  }
  {
    bonds: btps.to_owned(),
    amounts: outstandings.to_owned(),
    quotes: clean_price_quotes.to_owned(),
    total,
    weights_,
    node_,
  }
}

///|
pub fn RendistatoBasket::size(self : Self) -> Int32 {
  self.bonds.length()
}

///|
/// Returns a copy of the constituents (K0033).
pub fn RendistatoBasket::btps(self : Self) -> Array[BTP] {
  self.bonds.copy()
}

///|
/// Returns a copy of the handle array with the original quote links (K0033).
pub fn RendistatoBasket::cleanPriceQuotes(
  self : Self,
) -> Array[@observe.Handle[&@quotes.Quote]] {
  self.quotes.copy()
}

///|
/// Returns a copy of the outstanding amounts (K0033).
pub fn RendistatoBasket::outstandings(self : Self) -> Array[Double] {
  self.amounts.copy()
}

///|
/// Returns a copy of the weights (K0033).
pub fn RendistatoBasket::weights(self : Self) -> Array[Double] {
  self.weights_.copy()
}

///|
pub fn RendistatoBasket::outstanding(self : Self) -> Double {
  self.total
}

///|
pub fn RendistatoBasket::update(self : Self) -> Unit {
  self.node_.touch()
}

///|
pub impl @observe.Observable for RendistatoBasket with fn node(self) {
  self.node_
}

///|
priv struct RendistatoSwap {
  instrument : @coupons.VanillaSwap
  mut rate : Double
  mut yield_ : Double
  mut duration : Double
}

///|
/// Calculates the Rendistato basket yield and its equivalent swap.
pub struct RendistatoCalculator {
  priv lazy_base : @observe.LazyObjectBase
  priv basket : RendistatoBasket
  priv yields_ : Array[Double]
  priv durations_ : Array[Double]
  priv mut duration_ : Double?
  priv swaps : Array[RendistatoSwap]
  priv mut equivalent_swap_index : Int32?
}

///|
/// Pass the Euribor index through its `as_ibor_index` bridge.
pub fn RendistatoCalculator::new(
  basket : RendistatoBasket,
  euribor_index : @indexes.IborIndex,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  let node = lazy_base.node()
  node.register_with(@observe.Observable::node(basket))
  node.register_with(@observe.Observable::node(euribor_index))
  node.register_with(@observe.Observable::node(discount_curve))
  let swaps = []
  for years in 1..<=15 {
    let instrument = @base.ql_wrap(() => {
      @coupons.MakeVanillaSwap::new(
        @time.Period::new(years, @time.Years),
        euribor_index,
      )
      .with_fixed_rate(0.05)
      .with_forward_start(@time.Period::new(1, @time.Days))
      .with_discounting_term_structure(discount_curve)
      .build()
    })
    swaps.push({
      instrument,
      rate: @base.null(),
      yield_: 0.05,
      duration: @base.null(),
    })
  }
  {
    lazy_base,
    basket,
    yields_: Array::make(basket.size(), 0.05),
    durations_: Array::make(basket.size(), 0.0),
    duration_: None,
    swaps,
    equivalent_swap_index: None,
  }
}

///|
fn rendistato_weighted_sum(
  weights : Array[Double],
  values : Array[Double],
) -> Double {
  let mut sum = 0.0
  for i, weight in weights {
    sum += weight * values[i]
  }
  sum
}

///|
fn rendistato_yield(
  bond : &@bonds.Bond,
  price : Double,
  settlement_date : @time.Date,
  guess : Double,
) -> Double raise @base.QlError {
  @bonds.BondFunctions::yield_rate(
    bond,
    @bonds.BondPrice::new(price, @bonds.Clean),
    btp_day_counter(),
    @curvebase.Compounded,
    @time.Annual,
    settlement_date~,
    accuracy=1.0e-10,
    max_iterations=100,
    guess~,
  )
}

///|
fn rendistato_duration(
  bond : &@bonds.Bond,
  yield_ : Double,
  settlement_date : @time.Date,
) -> Double raise @base.QlError {
  @bonds.BondFunctions::duration_with_rate(
    bond,
    yield_,
    btp_day_counter(),
    @curvebase.Compounded,
    @time.Annual,
    duration_type=@core.Modified,
    settlement_date~,
  )
}

///|
pub impl @observe.Observable for RendistatoCalculator with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for RendistatoCalculator with fn base(self) {
  self.lazy_base
}

///|
/// Implements the protected QuantLib LazyObject hook through LazyObjectBehavior (K0016).
pub impl @observe.LazyObjectBehavior for RendistatoCalculator with fn perform_calculations(
  self,
) raise {
  let first_bond : &@bonds.Bond = self.basket.bonds[0]
  let settlement_date = first_bond.settlement_date()
  for i, bond in self.basket.bonds {
    let price = @quotes.Quote::value(self.basket.quotes[i].get())
    self.yields_[i] = rendistato_yield(
      bond,
      price,
      settlement_date,
      self.yields_[i],
    )
    self.durations_[i] = rendistato_duration(
      bond,
      self.yields_[i],
      settlement_date,
    )
  }
  let duration = rendistato_weighted_sum(self.basket.weights_, self.durations_)
  self.duration_ = Some(duration)

  let fixed_day_count = @swapbase.FixedVsFloatingSwap::fixed_day_count(
    self.swaps[0].instrument,
  )
  self.equivalent_swap_index = Some(self.swaps.length() - 1)
  for i, swap in self.swaps {
    swap.rate = @swapbase.FixedVsFloatingSwap::fair_rate(swap.instrument)
    let bond = @bonds.FixedRateBond::new(
      2,
      100.0,
      @swapbase.FixedVsFloatingSwap::fixed_schedule(swap.instrument),
      [swap.rate],
      fixed_day_count,
      payment_convention=@time.Following,
    )
    // The par price includes the end payment on the floating leg.
    swap.yield_ = rendistato_yield(bond, 100.0, settlement_date, swap.yield_)
    swap.duration = rendistato_duration(bond, swap.yield_, settlement_date)
    // QuantLib leaves the remaining swap results at their previous values.
    if i > 0 && swap.duration > duration {
      self.equivalent_swap_index = Some(i - 1)
      break
    }
  }
}

///|
fn RendistatoCalculator::calculate_checked(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn RendistatoCalculator::update(self : Self) -> Unit {
  @observe.LazyObjectBehavior::update(self)
}

///|
pub fn RendistatoCalculator::yield(self : Self) -> Double raise @base.QlError {
  self.calculate_checked()
  rendistato_weighted_sum(self.basket.weights_, self.yields_)
}

///|
pub fn RendistatoCalculator::duration(
  self : Self,
) -> Double raise @base.QlError {
  self.calculate_checked()
  // A freeze before the first calculation leaves the C++ field uninitialized (D0317).
  match self.duration_ {
    Some(duration) => duration
    None => @base.ql_fail("Rendistato basket duration has not been calculated")
  }
}

///|
/// Returns a copy of the individual bond yields (K0033).
pub fn RendistatoCalculator::yields(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.calculate_checked()
  self.yields_.copy()
}

///|
/// Returns a copy of the individual bond durations (K0033).
pub fn RendistatoCalculator::durations(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.calculate_checked()
  self.durations_.copy()
}

///|
/// Returns a fresh array of swap lengths in years (K0033).
pub fn RendistatoCalculator::swapLengths(self : Self) -> Array[Double] {
  Array::makei(self.swaps.length(), i => (i + 1).to_double())
}

///|
/// Returns a copy of the swap rates (K0033).
pub fn RendistatoCalculator::swapRates(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.calculate_checked()
  self.swaps.map(swap => swap.rate)
}

///|
/// Returns a copy of the swap bond yields (K0033).
pub fn RendistatoCalculator::swapYields(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.calculate_checked()
  self.swaps.map(swap => swap.yield_)
}

///|
/// Returns a copy of the swap bond durations (K0033).
pub fn RendistatoCalculator::swapDurations(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.calculate_checked()
  self.swaps.map(swap => swap.duration)
}

///|
fn RendistatoCalculator::equivalent_index(
  self : Self,
) -> Int32 raise @base.QlError {
  self.calculate_checked()
  // A freeze before the first calculation leaves the C++ index uninitialized (D0317).
  match self.equivalent_swap_index {
    Some(index) => index
    None => @base.ql_fail("Rendistato equivalent swap has not been calculated")
  }
}

///|
pub fn RendistatoCalculator::equivalentSwap(
  self : Self,
) -> @coupons.VanillaSwap raise @base.QlError {
  self.swaps[self.equivalent_index()].instrument
}

///|
pub fn RendistatoCalculator::equivalentSwapRate(
  self : Self,
) -> Double raise @base.QlError {
  self.swaps[self.equivalent_index()].rate
}

///|
pub fn RendistatoCalculator::equivalentSwapYield(
  self : Self,
) -> Double raise @base.QlError {
  self.swaps[self.equivalent_index()].yield_
}

///|
pub fn RendistatoCalculator::equivalentSwapDuration(
  self : Self,
) -> Double raise @base.QlError {
  self.swaps[self.equivalent_index()].duration
}

///|
pub fn RendistatoCalculator::equivalentSwapLength(
  self : Self,
) -> Double raise @base.QlError {
  (self.equivalent_index() + 1).to_double()
}

///|
pub fn RendistatoCalculator::equivalentSwapSpread(
  self : Self,
) -> Double raise @base.QlError {
  self.yield() - self.equivalentSwapRate()
}

///|
pub struct RendistatoEquivalentSwapLengthQuote {
  priv calculator : RendistatoCalculator
  priv node_ : @observe.Node
}

///|
pub fn RendistatoEquivalentSwapLengthQuote::new(
  calculator : RendistatoCalculator,
) -> Self {
  // The QuantLib adapter reads the calculator on demand without observing it.
  { calculator, node_: @observe.Node::new(), }
}

///|
pub fn RendistatoEquivalentSwapLengthQuote::value(
  self : Self,
) -> Double raise @base.QlError {
  self.calculator.equivalentSwapLength()
}

///|
pub fn RendistatoEquivalentSwapLengthQuote::is_valid(self : Self) -> Bool {
  (self.value() |> ignore) catch {
    _ => return false
  }
  true
}

///|
pub impl @observe.Observable for RendistatoEquivalentSwapLengthQuote with fn node(
  self,
) {
  self.node_
}

///|
pub impl @quotes.Quote for RendistatoEquivalentSwapLengthQuote with fn value(
  self,
) {
  self.value()
}

///|
pub impl @quotes.Quote for RendistatoEquivalentSwapLengthQuote with fn is_valid(
  self,
) {
  self.is_valid()
}

///|
pub struct RendistatoEquivalentSwapSpreadQuote {
  priv calculator : RendistatoCalculator
  priv node_ : @observe.Node
}

///|
pub fn RendistatoEquivalentSwapSpreadQuote::new(
  calculator : RendistatoCalculator,
) -> Self {
  // The QuantLib adapter reads the calculator on demand without observing it.
  { calculator, node_: @observe.Node::new(), }
}

///|
pub fn RendistatoEquivalentSwapSpreadQuote::value(
  self : Self,
) -> Double raise @base.QlError {
  self.calculator.equivalentSwapSpread()
}

///|
pub fn RendistatoEquivalentSwapSpreadQuote::is_valid(self : Self) -> Bool {
  (self.value() |> ignore) catch {
    _ => return false
  }
  true
}

///|
pub impl @observe.Observable for RendistatoEquivalentSwapSpreadQuote with fn node(
  self,
) {
  self.node_
}

///|
pub impl @quotes.Quote for RendistatoEquivalentSwapSpreadQuote with fn value(
  self,
) {
  self.value()
}

///|
pub impl @quotes.Quote for RendistatoEquivalentSwapSpreadQuote with fn is_valid(
  self,
) {
  self.is_valid()
}
