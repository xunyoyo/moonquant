///|
/// Decodes the text of a golden JSON fixture into its test-specific schema.
pub fn[T : @json.FromJson] read_golden_json(text : StringView) -> T raise {
  @json.from_json(@json.parse(text, reject_duplicate_keys=true))
}

///|
pub using @observe {with_saved_settings}
