import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// supabase-dart logs whole sessions (tokens, email) at FINEST: a library logger must never
/// print below INFO, while the app's own logger keeps every level in a debug build.
void main() {
  test('library loggers stay at INFO and above; the synapse logger keeps every level', () {
    AppLogger.init();
    final Logger supabaseAuth = Logger('supabase.auth');
    expect(supabaseAuth.isLoggable(Level.FINEST), isFalse);
    expect(supabaseAuth.isLoggable(Level.FINE), isFalse);
    expect(supabaseAuth.isLoggable(Level.CONFIG), isFalse);
    expect(supabaseAuth.isLoggable(Level.INFO), isTrue);
    expect(supabaseAuth.isLoggable(Level.WARNING), isTrue);
    expect(Logger('synapse').isLoggable(Level.FINE), isTrue);
  });
}
