// Ported from QuantLib v1.44 ql/currencies/exchangeratemanager.hpp.
// Ported from QuantLib v1.44 ql/currencies/exchangeratemanager.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl
// Copyright (C) 2004 Decillion Pty(Ltd)

///|
pub(all) struct Entry {
  rate : ExchangeRate
  start_date : @time.Date
  end_date : @time.Date
}

///|
pub impl Default for Entry with fn default() {
  {
    rate: ExchangeRate::empty(),
    start_date: Default::default(),
    end_date: Default::default(),
  }
}

///|
pub fn Entry::new(
  rate : ExchangeRate,
  start_date : @time.Date,
  end_date : @time.Date,
) -> Entry {
  { rate, start_date, end_date, }
}

///|
pub struct ExchangeRateManager {
  priv mut entries_ : Array[Entry]
}

///|
fn known_date(year : Int32, month : Int32, day : Int32) -> @time.Date {
  @time.Date::new(year, month, day) catch {
    _ => abort("invalid date in known exchange-rate data")
  }
}

///|
let exchange_rate_manager : @ref.Ref[ExchangeRateManager?] = @ref.Ref(None)

///|
pub fn ExchangeRateManager::instance() -> ExchangeRateManager {
  match exchange_rate_manager.val {
    Some(manager) => manager
    None => {
      let manager = { entries_: [], }
      manager.add_known_rates()
      exchange_rate_manager.val = Some(manager)
      manager
    }
  }
}

///|
pub fn ExchangeRateManager::add(
  self : ExchangeRateManager,
  rate : ExchangeRate,
  start_date? : @time.Date,
  end_date? : @time.Date,
) -> Unit {
  let start = start_date.unwrap_or(@time.Date::min_date())
  let end = end_date.unwrap_or(@time.Date::max_date())
  self.entries_ = [Entry::new(rate, start, end), ..self.entries_]
}

///|
pub fn ExchangeRateManager::clear(self : ExchangeRateManager) -> Unit {
  self.entries_ = []
  self.add_known_rates()
}

///|
pub fn ExchangeRateManager::lookup(
  self : ExchangeRateManager,
  source : @currency.Currency,
  target : @currency.Currency,
  date? : @time.Date,
  type_? : Type,
) -> ExchangeRate raise @base.QlError {
  if source == target {
    return ExchangeRate::new(source, target, 1.0)
  }
  let lookup_date = match date {
    Some(date) =>
      if date == Default::default() {
        @observe.Settings::current()
        .evaluation_date()
        .unwrap_or(@time.Date::todays_date())
      } else {
        date
      }
    None =>
      @observe.Settings::current()
      .evaluation_date()
      .unwrap_or(@time.Date::todays_date())
  }
  let lookup_type = type_.unwrap_or(Derived)
  if lookup_type == Direct {
    return self.direct_lookup(source, target, lookup_date)
  }
  let source_link = source.triangulation_currency()
  if !source_link.empty() {
    if source_link == target {
      return self.direct_lookup(source, source_link, lookup_date)
    }
    return ExchangeRate::chain(
      self.direct_lookup(source, source_link, lookup_date),
      self.lookup(source_link, target, date=lookup_date, type_=Derived),
    )
  }
  let target_link = target.triangulation_currency()
  if !target_link.empty() {
    if source == target_link {
      return self.direct_lookup(target_link, target, lookup_date)
    }
    return ExchangeRate::chain(
      self.lookup(source, target_link, date=lookup_date, type_=Derived),
      self.direct_lookup(target_link, target, lookup_date),
    )
  }
  self.smart_lookup(source, target, lookup_date, [])
}

///|
fn ExchangeRateManager::direct_lookup(
  self : ExchangeRateManager,
  source : @currency.Currency,
  target : @currency.Currency,
  date : @time.Date,
) -> ExchangeRate raise @base.QlError {
  match self.fetch(source, target, date) {
    Some(rate) => rate
    None =>
      @base.ql_fail(
        "no direct conversion available from \{source.code()} to \{target.code()} for \{date}",
      )
  }
}

///|
fn ExchangeRateManager::smart_lookup(
  self : ExchangeRateManager,
  source : @currency.Currency,
  target : @currency.Currency,
  date : @time.Date,
  forbidden : Array[Int32],
) -> ExchangeRate raise @base.QlError {
  match self.fetch(source, target, date) {
    Some(rate) => return rate
    None => ()
  }
  let forbidden = [source.numeric_code(), ..forbidden]
  for entry in self.entries_ {
    let rate = entry.rate
    if rate.source() == source || rate.target() == source {
      let other = if rate.source() == source {
        rate.target()
      } else {
        rate.source()
      }
      if !forbidden.contains(other.numeric_code()) {
        match self.fetch(source, other, date) {
          Some(head) =>
            try {
              return ExchangeRate::chain(
                head,
                self.smart_lookup(other, target, date, forbidden),
              )
            } catch {
              _ => ()
            }
          None => ()
        }
      }
    }
  }
  @base.ql_fail(
    "no conversion available from \{source.code()} to \{target.code()} for \{date}",
  )
}

///|
fn ExchangeRateManager::fetch(
  self : ExchangeRateManager,
  source : @currency.Currency,
  target : @currency.Currency,
  date : @time.Date,
) -> ExchangeRate? {
  for entry in self.entries_ {
    let rate = entry.rate
    if (
        (rate.source() == source && rate.target() == target) ||
        (rate.source() == target && rate.target() == source)
      ) &&
      date >= entry.start_date &&
      date <= entry.end_date {
      return Some(rate)
    }
  }
  None
}

///|
fn ExchangeRateManager::add_known_rates(self : ExchangeRateManager) -> Unit {
  let forever = @time.Date::max_date()
  let eur = @currencies.eur_currency()
  self.add(
    ExchangeRate::new(eur, @currencies.ats_currency(), 13.7603),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.bef_currency(), 40.3399),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.dem_currency(), 1.95583),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.esp_currency(), 166.386),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.fim_currency(), 5.94573),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.frf_currency(), 6.55957),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.grd_currency(), 340.750),
    start_date=known_date(2001, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.iep_currency(), 0.787564),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.itl_currency(), 1936.27),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.luf_currency(), 40.3399),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.nlg_currency(), 2.20371),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(eur, @currencies.pte_currency(), 200.482),
    start_date=known_date(1999, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(
      @currencies.try_currency(),
      @currencies.trl_currency(),
      1000000.0,
    ),
    start_date=known_date(2005, 1, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(
      @currencies.ron_currency(),
      @currencies.rol_currency(),
      10000.0,
    ),
    start_date=known_date(2005, 7, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(
      @currencies.pen_currency(),
      @currencies.pei_currency(),
      1000000.0,
    ),
    start_date=known_date(1991, 7, 1),
    end_date=forever,
  )
  self.add(
    ExchangeRate::new(
      @currencies.pei_currency(),
      @currencies.peh_currency(),
      1000.0,
    ),
    start_date=known_date(1985, 2, 1),
    end_date=forever,
  )
}
