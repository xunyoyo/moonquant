// Ported from QuantLib v1.44 ql/termstructures/yield/overnightindexfutureratehelper.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/overnightindexfutureratehelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Roy Zywina
// Copyright (C) 2019 Eisuke Tani
// Copyright (C) 2019, 2020 Eisuke Tani

///|
/// Rate helper for bootstrapping from an overnight index futures price.
pub struct OvernightIndexFutureRateHelper {
  priv helper_base : @termstructures.BootstrapHelperBase
  priv term_structure_handle : @observe.Handle[&@yield.YieldTermStructure]
  priv future_ : @forwards.OvernightIndexFuture
}

///|
pub fn OvernightIndexFutureRateHelper::new(
  price : @observe.Handle[&@quotes.Quote],
  value_date : @time.Date,
  maturity_date : @time.Date,
  overnight_index : @indexes.OvernightIndex,
  convexity_adjustment? : @observe.Handle[&@quotes.Quote],
  averaging_method~ : @core.RateAveraging = @core.Compound,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(
    @quotes.ExistingHandle(price),
  )
  let term_structure_handle = new_yield_term_structure_handle()
  let index = overnight_index.clone(term_structure_handle)
  let _ = @observe.Observable::node(index).unregister_with(
    @observe.Observable::node(term_structure_handle),
  )
  let future_ = @forwards.OvernightIndexFuture::new(
    index,
    value_date,
    maturity_date,
    convexity_adjustment?,
    averaging_method~,
  )
  // Subscribe to the future's inputs so forced repricing during bootstrap
  // does not invalidate the helper.
  helper_base.node.register_with_observables(@observe.Observable::node(future_))
  helper_base.set_earliest_date(value_date)
  helper_base.set_latest_date(maturity_date)
  let pillar_date = match pillar {
    @termstructures.MaturityDate | @termstructures.LastRelevantDate =>
      maturity_date
    @termstructures.CustomDate => {
      @base.ql_require(
        !@base.is_null(custom_pillar_date),
        "custom pillar date must be provided",
      )
      @base.ql_require(
        custom_pillar_date >= value_date,
        "custom pillar date before start of reference period",
      )
      @base.ql_require(
        custom_pillar_date <= maturity_date,
        "custom pillar date after end of reference period",
      )
      custom_pillar_date
    }
  }
  helper_base.set_pillar_date(pillar_date)
  { helper_base, term_structure_handle, future_, }
}

///|
pub fn OvernightIndexFutureRateHelper::future(
  self : Self,
) -> @forwards.OvernightIndexFuture {
  self.future_
}

///|
pub fn OvernightIndexFutureRateHelper::convexityAdjustment(
  self : Self,
) -> Double raise @base.QlError {
  self.future_.convexity_adjustment()
}

///|
pub fn OvernightIndexFutureRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => {
    @valuation.Instrument::recalculate(self.future_)
    @valuation.Instrument::npv(self.future_)
  })
}

///|
pub fn OvernightIndexFutureRateHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  link_rate_helper_curve(
    self.helper_base,
    self.term_structure_handle,
    term_structure,
  )
}

///|
/// The typed visitor replaces the C++ acyclic visitor cross-cast (K0001).
pub fn OvernightIndexFutureRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[OvernightIndexFutureRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for OvernightIndexFutureRateHelper with fn node(
  self,
) {
  self.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for OvernightIndexFutureRateHelper with fn base(
  self,
) {
  self.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for OvernightIndexFutureRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for OvernightIndexFutureRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  self.setTermStructure(Some(yield_term_structure_from(term_structure)))
}

///|
/// CME SOFR futures use simple averaging for calendar months and compounding
/// for quarters bounded by the third Wednesday of each reference month.
pub struct SofrFutureRateHelper {
  priv overnight_helper : OvernightIndexFutureRateHelper
}

///|
pub fn SofrFutureRateHelper::new(
  price : @quotes.QuoteHandleInput,
  reference_month : @time.Month,
  reference_year : Int32,
  reference_freq : @time.Frequency,
  convexity_adjustment~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let (value_date, maturity_date) = if reference_freq == @time.Monthly {
    let start = @time.Date::from_month(reference_year, reference_month, 1)
    (start, start.end_of_month().add_days(1))
  } else {
    let start = @time.Date::nth_weekday(
      3, @time.wed, reference_month, reference_year,
    )
    let end_month = start.add_period(
      @time.Period::from_frequency(reference_freq),
    )
    (
      start,
      @time.Date::nth_weekday(
        3,
        @time.wed,
        end_month.calendar_month(),
        end_month.year(),
      ),
    )
  }
  let averaging_method = if reference_freq == @time.Quarterly {
    @core.Compound
  } else {
    @core.Simple
  }
  let overnight_helper = OvernightIndexFutureRateHelper::new(
    @quotes.handle_from_variant(price),
    value_date,
    maturity_date,
    @ibor.Sofr::new().as_overnight_index(),
    convexity_adjustment=@quotes.handle_from_variant(convexity_adjustment),
    averaging_method~,
    pillar~,
    custom_pillar_date~,
  )
  @base.ql_require(
    reference_freq == @time.Quarterly || reference_freq == @time.Monthly,
    "only monthly and quarterly SOFR futures accepted",
  )
  { overnight_helper, }
}

///|
pub fn SofrFutureRateHelper::future(
  self : Self,
) -> @forwards.OvernightIndexFuture {
  self.overnight_helper.future()
}

///|
pub fn SofrFutureRateHelper::convexityAdjustment(
  self : Self,
) -> Double raise @base.QlError {
  self.overnight_helper.convexityAdjustment()
}

///|
pub fn SofrFutureRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  self.overnight_helper.impliedQuote()
}

///|
pub fn SofrFutureRateHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  self.overnight_helper.setTermStructure(term_structure)
}

///|
/// SOFR inherits the overnight helper's typed visitor (K0001).
pub fn SofrFutureRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[OvernightIndexFutureRateHelper],
) -> Unit raise {
  self.overnight_helper.accept(visitor)
}

///|
pub impl @observe.Observable for SofrFutureRateHelper with fn node(self) {
  @observe.Observable::node(self.overnight_helper)
}

///|
pub impl @termstructures.BootstrapHelper for SofrFutureRateHelper with fn base(
  self,
) {
  self.overnight_helper.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for SofrFutureRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for SofrFutureRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  self.setTermStructure(Some(yield_term_structure_from(term_structure)))
}
