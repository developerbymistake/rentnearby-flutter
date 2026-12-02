import '../../config/shell_kind.dart';
import '../owner_core/session/owner_session_hooks.dart';
import '../owner_core/session/shell_teardown.dart';
import '../trip/traveller_session.dart';

abstract final class SeekerSession {
  static const String name = 'seeker_home';

  static void register() {
    OwnerSessionHooks.register(name, (_, _) {});
    ShellTeardown.register(ShellKind.seeker, TravellerSession.clearExplore);
  }
}
