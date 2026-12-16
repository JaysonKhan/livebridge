/// The bounds of `session.configure` `keyterms` (`packages/protocol/src/messages.ts`): speech-to-text closes the
/// session past 100 terms or 1000 characters, and the gateway refuses anything over these.
const int kMaxKeyterms = 50;
const int kMaxKeytermLength = 50;
const int kMaxKeytermsTotalLength = 1000;

/// The names and terms in [text] as the person typed them: separated by commas or line breaks, trimmed, each once
/// (the first spelling of a term written twice in different case).
List<String> parseKeyterms(String text) {
  final seen = <String>{};
  return [
    for (final part in text.split(RegExp(r'[,\n]')))
      if (part.trim() case final term when term.isNotEmpty && seen.add(term.toLowerCase())) term,
  ];
}

/// Whether the gateway takes [terms]: few enough, none too long, not too long in all.
bool keytermsFit(List<String> terms) =>
    terms.length <= kMaxKeyterms &&
    terms.every((t) => t.length <= kMaxKeytermLength) &&
    terms.fold(0, (sum, t) => sum + t.length) <= kMaxKeytermsTotalLength;
