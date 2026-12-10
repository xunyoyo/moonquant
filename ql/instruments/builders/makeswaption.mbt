// Ported from QuantLib v1.44 ql/instruments/makeswaption.hpp.
// Ported from QuantLib v1.44 ql/instruments/makeswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008, 2014 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti

///|
pub struct MakeSwaption {
  priv swap_index : &@coupons.SwapIndex
  priv mut delivery : @rates_options.SettlementType
  priv mut settlement_method : @rates_options.SettlementMethod
  priv option_tenor : @time.Period
  priv mut option_convention : @time.BusinessDayConvention
  priv mut fixing_date : @time.Date
  priv mut exercise_date : @time.Date
  priv mut exercise_calendar : @time.Calendar
  priv strike : Double
  priv mut underlying_type : @swapbase.SwapType
  priv mut nominal : Double
  priv mut indexed_coupons : Bool?
  priv mut pricing_engine : &@rates_options.SwaptionEngine?
}

///|
pub fn MakeSwaption::new(
  swap_index : &@coupons.SwapIndex,
  option_tenor : @time.Period,
  strike~ : Double = @base.null(),
) -> MakeSwaption {
  {
    swap_index,
    delivery: @rates_options.Physical,
    settlement_method: @rates_options.PhysicalOTC,
    option_tenor: option_tenor.copy(),
    option_convention: @time.ModifiedFollowing,
    fixing_date: @base.null(),
    exercise_date: @base.null(),
    exercise_calendar: @time.Calendar::new(),
    strike,
    underlying_type: @swapbase.Payer,
    nominal: 1.0,
    indexed_coupons: None,
    pricing_engine: None,
  }
}

///|
pub fn MakeSwaption::new_with_fixing_date(
  swap_index : &@coupons.SwapIndex,
  fixing_date : @time.Date,
  strike~ : Double = @base.null(),
) -> MakeSwaption {
  {
    swap_index,
    delivery: @rates_options.Physical,
    settlement_method: @rates_options.PhysicalOTC,
    option_tenor: Default::default(),
    option_convention: @time.ModifiedFollowing,
    fixing_date,
    exercise_date: @base.null(),
    exercise_calendar: @time.Calendar::new(),
    strike,
    underlying_type: @swapbase.Payer,
    nominal: 1.0,
    indexed_coupons: None,
    pricing_engine: None,
  }
}

///|
pub fn MakeSwaption::with_nominal(self : Self, nominal : Double) -> Self {
  self.nominal = nominal
  self
}

///|
pub fn MakeSwaption::with_settlement_type(
  self : Self,
  delivery : @rates_options.SettlementType,
) -> Self {
  self.delivery = delivery
  self
}

///|
pub fn MakeSwaption::with_settlement_method(
  self : Self,
  settlement_method : @rates_options.SettlementMethod,
) -> Self {
  self.settlement_method = settlement_method
  self
}

///|
pub fn MakeSwaption::with_option_convention(
  self : Self,
  convention : @time.BusinessDayConvention,
) -> Self {
  self.option_convention = convention
  self
}

///|
pub fn MakeSwaption::with_exercise_date(
  self : Self,
  exercise_date : @time.Date,
) -> Self {
  self.exercise_date = exercise_date
  self
}

///|
pub fn MakeSwaption::with_exercise_calendar(
  self : Self,
  calendar : @time.Calendar,
) -> Self {
  self.exercise_calendar = calendar
  self
}

///|
pub fn MakeSwaption::with_underlying_type(
  self : Self,
  swap_type : @swapbase.SwapType,
) -> Self {
  self.underlying_type = swap_type
  self
}

///|
pub fn MakeSwaption::with_indexed_coupons(
  self : Self,
  indexed~ : Bool? = Some(true),
) -> Self {
  self.indexed_coupons = indexed
  self
}

///|
pub fn MakeSwaption::with_at_par_coupons(
  self : Self,
  at_par~ : Bool = true,
) -> Self {
  self.indexed_coupons = Some(!at_par)
  self
}

///|
pub fn MakeSwaption::with_pricing_engine(
  self : Self,
  engine : &@rates_options.SwaptionEngine?,
) -> Self {
  self.pricing_engine = engine
  self
}

///|
fn MakeSwaption::used_strike(
  self : Self,
  fixing_date : @time.Date,
  ois_index : @coupons.OvernightIndexedSwapIndex?,
) -> Double raise @base.QlError {
  if !@base.is_null(self.strike) {
    self.strike
  } else {
    let forwarding = @coupons.SwapIndex::forwardingTermStructure(
      self.swap_index,
    )
    @base.ql_require(
      !forwarding.empty(),
      "null term structure set to this instance of " +
      @indexes.InterestRateIndex::name(self.swap_index),
    )
    // makeswaption.cpp:85-106 prices the index's own swap, including its
    // averaging method and telescopic value dates on the overnight branch.
    let temporary_swap : &@swapbase.FixedVsFloatingSwap = match ois_index {
      Some(index) => {
        let swap : &@swapbase.FixedVsFloatingSwap = @base.ql_wrap(() => {
          index.underlying_overnight_swap(fixing_date)
        })
        swap
      }
      None =>
        @coupons.SwapIndex::underlying_vanilla_swap(
          self.swap_index,
          fixing_date,
        )
    }
    let discount_curve = if @coupons.SwapIndex::exogenousDiscount(
        self.swap_index,
      ) {
      @coupons.SwapIndex::discountingTermStructure(self.swap_index)
    } else {
      forwarding
    }
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve~,
      include_settlement_date_flows=false,
    )
    @swapbase.set_swap_pricing_engine(temporary_swap, engine)
    @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::fair_rate(temporary_swap))
  }
}

///|
pub fn MakeSwaption::build(
  self : Self,
) -> @rates_options.Swaption raise @base.QlError {
  let calendar = if self.exercise_calendar.empty() {
    @indexes.InterestRateIndex::fixing_calendar(self.swap_index)
  } else {
    self.exercise_calendar
  }
  let reference_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let reference_date = calendar.adjust(reference_date)
  if @base.is_null(self.fixing_date) {
    self.fixing_date = calendar.advance_period(
      reference_date,
      self.option_tenor,
      convention=self.option_convention,
    )
  }
  let exercise_date = if @base.is_null(self.exercise_date) {
    self.fixing_date
  } else {
    @base.ql_require(
      self.exercise_date <= self.fixing_date,
      "exercise date (" +
      Show::to_string(self.exercise_date) +
      ") must be less than or equal to fixing date (" +
      Show::to_string(self.fixing_date) +
      ")",
    )
    self.exercise_date
  }
  let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
    exercise_date,
  )
  // K0053 maps the dynamic cast in makeswaption.cpp:79 to a typed view.
  let ois_index = @coupons.SwapIndex::as_overnight_indexed_swap_index(
    self.swap_index,
  )
  let used_strike = self.used_strike(self.fixing_date, ois_index)
  let convention = @coupons.SwapIndex::fixedLegConvention(self.swap_index)
  // makeswaption.cpp:113-127 builds the option's OIS with MakeOIS defaults.
  let underlying_swap : &@swapbase.FixedVsFloatingSwap = match ois_index {
    Some(index) => {
      let builder = @coupons.MakeOIS::new(
          @indexes.InterestRateIndex::tenor(self.swap_index),
          index.overnight_index(),
        )
        .with_fixed_rate(used_strike)
        .with_effective_date(
          @indexes.InterestRateIndex::value_date(
            self.swap_index,
            self.fixing_date,
          ),
        )
        .with_payment_calendar(
          @indexes.InterestRateIndex::fixing_calendar(self.swap_index),
        )
        .with_fixed_leg_day_count(
          @indexes.InterestRateIndex::day_counter(self.swap_index),
        )
        .with_payment_adjustment(convention)
        .with_fixed_leg_convention(convention)
        .with_fixed_leg_termination_date_convention(convention)
        .with_type(self.underlying_type)
        .with_nominal(self.nominal)
      let swap = @base.ql_wrap(fn() raise { builder.build() })
      let fixed_swap : &@swapbase.FixedVsFloatingSwap = swap
      fixed_swap
    }
    None => {
      let index = match @coupons.SwapIndex::iborIndex(self.swap_index) {
        Some(index) => index
        None => @base.ql_fail("swap index has no Ibor index")
      }
      let builder = @coupons.MakeVanillaSwap::new(
          @indexes.InterestRateIndex::tenor(self.swap_index),
          index,
        )
        .with_fixed_rate(used_strike)
        .with_effective_date(
          @indexes.InterestRateIndex::value_date(
            self.swap_index,
            self.fixing_date,
          ),
        )
        .with_fixed_leg_calendar(
          @indexes.InterestRateIndex::fixing_calendar(self.swap_index),
        )
        .with_fixed_leg_day_count(
          @indexes.InterestRateIndex::day_counter(self.swap_index),
        )
        .with_fixed_leg_tenor(
          @coupons.SwapIndex::fixedLegTenor(self.swap_index),
        )
        .with_fixed_leg_convention(convention)
        .with_fixed_leg_termination_date_convention(convention)
        .with_type(self.underlying_type)
        .with_nominal(self.nominal)
        .with_indexed_coupons(indexed=self.indexed_coupons)
      let swap = @base.ql_wrap(fn() raise { builder.build() })
      let fixed_swap : &@swapbase.FixedVsFloatingSwap = swap
      fixed_swap
    }
  }
  let swaption = @rates_options.Swaption::new(
    underlying_swap,
    exercise,
    delivery=self.delivery,
    settlement_method=self.settlement_method,
  )
  match self.pricing_engine {
    Some(engine) => swaption.set_pricing_engine(engine)
    None => ()
  }
  swaption
}

///|
pub using @rates_options {type Swaption}
