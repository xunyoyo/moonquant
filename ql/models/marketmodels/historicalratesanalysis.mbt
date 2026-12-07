// Ported from QuantLib v1.44 ql/models/marketmodels/historicalratesanalysis.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/historicalratesanalysis.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
pub struct HistoricalRatesAnalysis {
  stats : @statistics.SequenceStatistics
  skipped_dates : Array[@time.Date]
  skipped_dates_error_message : Array[String]
}

///|
pub fn historicalRatesAnalysis(
  statistics : @statistics.SequenceStatistics,
  skipped_dates : Array[@time.Date],
  skipped_dates_error_message : Array[String],
  start_date : @time.Date,
  end_date : @time.Date,
  step : @time.Period,
  indexes : ArrayView[&@indexes.InterestRateIndex],
) -> Unit raise @base.QlError {
  skipped_dates.clear()
  skipped_dates_error_message.clear()
  let n_rates = indexes.length()
  statistics.reset(dimension=n_rates)
  let sample = Array::make(n_rates, 0.0)
  let prev_sample = Array::make(n_rates, 0.0)
  let sample_diff = Array::make(n_rates, 0.0)
  let calendar = @indexes.InterestRateIndex::fixing_calendar(indexes[0])
  let mut current_date = calendar.advance(
    start_date,
    1,
    @time.Days,
    convention=@time.Following,
  )
  let mut first = true
  while current_date <= end_date {
    let fixing_result = try_fixings(indexes, current_date, sample)
    match fixing_result {
      Some(message) => {
        skipped_dates.push(current_date)
        skipped_dates_error_message.push(message)
      }
      None => {
        if !first {
          for i in 0..<n_rates {
            sample_diff[i] = sample[i] / prev_sample[i] - 1.0
          }
          statistics.add(sample_diff)
        } else {
          first = false
        }
        for i in 0..<n_rates {
          prev_sample[i] = sample[i]
        }
      }
    }
    current_date = calendar.advance_period(
      current_date,
      step,
      convention=@time.Following,
    )
  }
}

///|
fn try_fixings(
  indexes : ArrayView[&@indexes.InterestRateIndex],
  fixing_date : @time.Date,
  sample : Array[Double],
) -> String? {
  let result = try {
    for i in 0..<indexes.length() {
      sample[i] = @indexes.InterestRateIndex::fixing(
        indexes[i],
        fixing_date,
        forecast_todays_fixing=false,
      )
    }
    Ok(())
  } catch {
    error => Err(error.message())
  }
  match result {
    Ok(_) => None
    Err(message) => Some(message)
  }
}

///|
pub fn HistoricalRatesAnalysis::new(
  stats : @statistics.SequenceStatistics,
  start_date : @time.Date,
  end_date : @time.Date,
  step : @time.Period,
  indexes : ArrayView[&@indexes.InterestRateIndex],
) -> Self raise @base.QlError {
  let skipped_dates : Array[@time.Date] = []
  let skipped_dates_error_message : Array[String] = []
  historicalRatesAnalysis(
    stats, skipped_dates, skipped_dates_error_message, start_date, end_date, step,
    indexes,
  )
  { stats, skipped_dates, skipped_dates_error_message, }
}

///|
pub fn HistoricalRatesAnalysis::skipped_dates(self : Self) -> Array[@time.Date] {
  // C++ returns const references. Return copies so callers cannot mutate state, per K0033.
  self.skipped_dates.copy()
}

///|
pub fn HistoricalRatesAnalysis::skipped_dates_error_message(
  self : Self,
) -> Array[String] {
  self.skipped_dates_error_message.copy()
}

///|
pub fn HistoricalRatesAnalysis::stats(
  self : Self,
) -> @statistics.SequenceStatistics {
  self.stats
}
