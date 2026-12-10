// Ported from QuantLib v1.44 ql/experimental/commodities/exchangecontract.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct ExchangeContract {
  code_ : String
  expiration_date : @time.Date
  underlying_start_date : @time.Date
  underlying_end_date : @time.Date
}

///|
pub type ExchangeContracts = @sorted_map.SortedMap[@time.Date, ExchangeContract]

///|
pub fn ExchangeContract::new(
  code? : String,
  expiration_date? : @time.Date,
  underlying_start_date? : @time.Date,
  underlying_end_date? : @time.Date,
) -> ExchangeContract raise @base.QlError {
  match (code, expiration_date, underlying_start_date, underlying_end_date) {
    (None, None, None, None) =>
      {
        code_: "",
        expiration_date: @base.null(),
        underlying_start_date: @base.null(),
        underlying_end_date: @base.null(),
      }
    (
      Some(code),
      Some(expiration_date),
      Some(underlying_start_date),
      Some(underlying_end_date),
    ) =>
      {
        code_: code,
        expiration_date,
        underlying_start_date,
        underlying_end_date,
      }
    _ => @base.ql_fail("all exchange contract fields must be provided together")
  }
}

///|
pub fn ExchangeContract::code(self : ExchangeContract) -> String {
  self.code_
}

///|
pub fn ExchangeContract::expiration_date(self : ExchangeContract) -> @time.Date {
  self.expiration_date
}

///|
pub fn ExchangeContract::underlying_start_date(
  self : ExchangeContract,
) -> @time.Date {
  self.underlying_start_date
}

///|
pub fn ExchangeContract::underlying_end_date(
  self : ExchangeContract,
) -> @time.Date {
  self.underlying_end_date
}
