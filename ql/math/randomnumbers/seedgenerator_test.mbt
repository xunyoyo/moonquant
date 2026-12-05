///|
test "SeedGenerator returns values in the 32-bit range" {
  let generator = @randomnumbers.SeedGenerator::instance()
  let seed = generator.get()
  assert_true(seed <= 0xffffffffUL)
}
