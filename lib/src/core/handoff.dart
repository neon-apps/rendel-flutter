/// A conversation carried between doors (channels plan §5.6): the address a
/// handoff answers carries `rendel_handoff=<token>`, which [Rendel.handleLink]
/// redeems once. The token is the server's to check; here it is only read.
library;

/// The query parameter a handoff's address carries its token in.
const handoffParam = 'rendel_handoff';

final _token = RegExp(r'^[A-Za-z0-9_-]{32}$');

/// The handoff token in [uri], or null when it carries none.
String? handoffTokenOf(Uri uri) {
  final token = uri.queryParameters[handoffParam];
  return token != null && _token.hasMatch(token) ? token : null;
}
