import 'package:flutter_test/flutter_test.dart';
import 'package:rendel/src/core/handoff.dart';

/// A conversation carried between doors (channels plan §5.6): only an address
/// with a well-formed token is Rendel's to open.
void main() {
  const token = 'AbCdEfGhIjKlMnOpQrStUvWxYz012345';

  test('reads the token an address carries', () {
    expect(handoffTokenOf(Uri.parse('https://grove.example/open?rendel_handoff=$token&utm=x')), token);
  });

  test('leaves every other address to the app', () {
    expect(handoffTokenOf(Uri.parse('https://grove.example/product/42')), isNull);
    expect(handoffTokenOf(Uri.parse('grove://open?rendel_handoff=short')), isNull);
    expect(handoffTokenOf(Uri.parse('grove://open?rendel_handoff=$token!')), isNull);
  });
}
