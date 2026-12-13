// Ported from QuantLib v1.44 ql/models/marketmodels/historicalforwardratesanalysis.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Katiuscia Manzoni

///|
/// Collects relative changes in time-to-go forward rates from historical fixings.
pub fn historicalForwardRatesAnalysis(
  statistics : @statistics.SequenceStatistics,
  skipped_dates : Array[@time.Date],
  skipped_dates_error_message : Array[String],
  failed_dates : Array[@time.Date],
  failed_dates_error_message : Array[String],
  fixing_periods : Array[@time.Period],
  start_date : @time.Date,
  end_date : @time.Date,
  step : @time.Period,
  fwd_index : &@indexes.InterestRateIndex,
  initial_gap : @time.Period,
  horizon : @time.Period,
  ibor_indexes : ArrayView[@indexes.IborIndex],
  swap_indexes : ArrayView[&@coupons_swaps.SwapIndex],
  yield_curve_day_counter : @time.DayCounter,
  yield_curve_accuracy~ : Double = 1.0e-12,
  traits~ : @piecewise.PiecewiseYieldCurveTraits,
  interpolator~ : &@piecewise.BootstrapInterpolator,
) -> Unit raise @base.QlError {
  statistics.reset()
  skipped_dates.clear()
  skipped_dates_error_message.clear()
  failed_dates.clear()
  failed_dates_error_message.clear()
  fixing_periods.clear()

  let saved_settings = @observe.SavedSettings::new()
  defer saved_settings.restore()
  @observe.Settings::set(enforces_todays_historic_fixings=true)

  let rate_helpers : Array[@helpers.RateHelper] = []
  let ibor_quotes = []
  for index in ibor_indexes {
    let quote = @quotes.SimpleQuote::new(None)
    ibor_quotes.push(quote)
    rate_helpers.push(
      @helpers.DepositRateHelper::new(
        @quotes.ExistingHandle(@quotes.quote_handle(quote)),
        @indexes.InterestRateIndex::tenor(index),
        @indexes.InterestRateIndex::fixing_days(index),
        @indexes.InterestRateIndex::fixing_calendar(index),
        index.business_day_convention(),
        index.end_of_month(),
        @indexes.InterestRateIndex::day_counter(index),
      ),
    )
  }

  let swap_quotes = []
  for index in swap_indexes {
    let quote = @quotes.SimpleQuote::new(None)
    swap_quotes.push(quote)
    let tenor = @indexes.InterestRateIndex::tenor(index)
    let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
    let frequency = index.fixedLegTenor().frequency()
    let convention = index.fixedLegConvention()
    let day_counter = @indexes.InterestRateIndex::day_counter(index)
    // D0317: the C++ helper dereferences the swap index's Ibor index.
    guard index.iborIndex() is Some(ibor_index) else {
      @base.ql_fail(
        "historicalForwardRatesAnalysis: swap index has no Ibor index",
      )
    }
    rate_helpers.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.ExistingHandle(@quotes.quote_handle(quote)),
        tenor,
        calendar,
        frequency,
        convention,
        day_counter,
        ibor_index,
      ),
    )
  }

  let index_tenor = fwd_index.tenor()
  for period = initial_gap.copy(); period.less_equal(horizon); {
    fixing_periods.push(period)
    continue period.add_checked(index_tenor)
  }

  let n_rates = fixing_periods.length()
  statistics.reset(dimension=n_rates)
  let mut fwd_rates = Array::make(n_rates, 0.0)
  let mut prev_fwd_rates = Array::make(n_rates, 0.0)
  let fwd_rates_diff = Array::make(n_rates, 0.0)
  let index_day_counter = fwd_index.day_counter()
  let calendar = fwd_index.fixing_calendar()
  let bootstrap = @piecewise.IterativeBootstrap::new(
    accuracy=yield_curve_accuracy,
  )
  let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
    0,
    calendar,
    rate_helpers,
    yield_curve_day_counter,
    traits~,
    interpolator~,
    bootstrap~,
  )

  let first_date = calendar.advance(
    start_date,
    1,
    @time.Days,
    convention=@time.Following,
  )
  let mut is_first = true
  for current_date = first_date
      current_date <= end_date
      current_date = calendar.advance_period(
          current_date,
          step,
          convention=@time.Following,
        ) {
    @observe.Settings::set(evaluation_date=Some(current_date))

    try {
      for i, index in ibor_indexes {
        let fixing = @indexes.InterestRateIndex::fixing(
          index,
          current_date,
          forecast_todays_fixing=false,
        )
        ibor_quotes[i].set_value(fixing)
      }
      for i, index in swap_indexes {
        let fixing = @indexes.InterestRateIndex::fixing(
          index,
          current_date,
          forecast_todays_fixing=false,
        )
        swap_quotes[i].set_value(fixing)
      }
    } catch {
      error => {
        skipped_dates.push(current_date)
        skipped_dates_error_message.push(error.message())
        continue
      }
    }

    try {
      for i, period in fixing_periods {
        let date = current_date.add_period(period)
        fwd_rates[i] = @yield.YieldTermStructure::forward_rate_period(
          curve,
          date,
          index_tenor,
          index_day_counter,
          @curvebase.Simple,
        ).rate()
      }
    } catch {
      error => {
        failed_dates.push(current_date)
        failed_dates_error_message.push(error.message())
        continue
      }
    }

    if is_first {
      is_first = false
    } else {
      for i in 0..<n_rates {
        fwd_rates_diff[i] = fwd_rates[i] / prev_fwd_rates[i] - 1.0
      }
      statistics.add(fwd_rates_diff)
    }
    let previous_buffer = prev_fwd_rates
    prev_fwd_rates = fwd_rates
    fwd_rates = previous_buffer
  }
}

///|
pub(open) trait HistoricalForwardRatesAnalysis {
  fn skipped_dates(Self) -> Array[@time.Date]
  fn skipped_dates_error_message(Self) -> Array[String]
  fn failed_dates(Self) -> Array[@time.Date]
  fn failed_dates_error_message(Self) -> Array[String]
  fn fixing_periods(Self) -> Array[@time.Period]
}

///|
pub struct HistoricalForwardRatesAnalysisImpl {
  priv skipped_dates : Array[@time.Date]
  priv skipped_dates_error_message : Array[String]
  priv failed_dates : Array[@time.Date]
  priv failed_dates_error_message : Array[String]
  priv fixing_periods : Array[@time.Period]
}

///|
pub fn HistoricalForwardRatesAnalysisImpl::default() -> Self {
  {
    skipped_dates: [],
    skipped_dates_error_message: [],
    failed_dates: [],
    failed_dates_error_message: [],
    fixing_periods: [],
  }
}

///|
pub fn HistoricalForwardRatesAnalysisImpl::new(
  stats : @statistics.SequenceStatistics,
  start_date : @time.Date,
  end_date : @time.Date,
  step : @time.Period,
  fwd_index : &@indexes.InterestRateIndex,
  initial_gap : @time.Period,
  horizon : @time.Period,
  ibor_indexes : ArrayView[@indexes.IborIndex],
  swap_indexes : ArrayView[&@coupons_swaps.SwapIndex],
  yield_curve_day_counter : @time.DayCounter,
  yield_curve_accuracy : Double,
  traits~ : @piecewise.PiecewiseYieldCurveTraits,
  interpolator~ : &@piecewise.BootstrapInterpolator,
) -> Self raise @base.QlError {
  let self = HistoricalForwardRatesAnalysisImpl::default()
  historicalForwardRatesAnalysis(
    stats,
    self.skipped_dates,
    self.skipped_dates_error_message,
    self.failed_dates,
    self.failed_dates_error_message,
    self.fixing_periods,
    start_date,
    end_date,
    step,
    fwd_index,
    initial_gap,
    horizon,
    ibor_indexes,
    swap_indexes,
    yield_curve_day_counter,
    yield_curve_accuracy~,
    traits~,
    interpolator~,
  )
  self
}

///|
// Copy the C++ const-reference results, including mutable Period values (K0033).
pub impl HistoricalForwardRatesAnalysis for HistoricalForwardRatesAnalysisImpl with fn skipped_dates(
  self,
) {
  self.skipped_dates.copy()
}

///|
pub impl HistoricalForwardRatesAnalysis for HistoricalForwardRatesAnalysisImpl with fn skipped_dates_error_message(
  self,
) {
  self.skipped_dates_error_message.copy()
}

///|
pub impl HistoricalForwardRatesAnalysis for HistoricalForwardRatesAnalysisImpl with fn failed_dates(
  self,
) {
  self.failed_dates.copy()
}

///|
pub impl HistoricalForwardRatesAnalysis for HistoricalForwardRatesAnalysisImpl with fn failed_dates_error_message(
  self,
) {
  self.failed_dates_error_message.copy()
}

///|
pub impl HistoricalForwardRatesAnalysis for HistoricalForwardRatesAnalysisImpl with fn fixing_periods(
  self,
) {
  self.fixing_periods.map(period => period.copy())
}

///|
pub extend HistoricalForwardRatesAnalysisImpl with HistoricalForwardRatesAnalysis::{
  skipped_dates,
  skipped_dates_error_message,
  failed_dates,
  failed_dates_error_message,
  fixing_periods,
}
