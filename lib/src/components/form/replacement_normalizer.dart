/// Internal contract between a field and the validation engine. A correction
/// must be representable by the control before it is revalidated or submitted.
abstract interface class ReplacementNormalizer {
  /// Returns the value the field can display and publish for this proposal.
  Object? normalizeReplacement(Object? value);
}
