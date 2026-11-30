// Tenant isolation of the device cache / offline queue: the scope every cache
// key and queued write is tagged with must change when the account changes.
// (SQLite itself cannot run in desktop tests without an extra dev dependency;
// the queries using this scope are covered by the on-device checklist.)
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calviq/services/local_db_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('scope = farm admin id + user id saved at login', () async {
    SharedPreferences.setMockInitialValues({'admin_id': 'farmA', 'logged_in_user_id': 'u1'});
    expect(await LocalDbService.accountScope(), 'farmA:u1');
  });

  test('another farm, or another user of the same farm, gets a different scope', () async {
    SharedPreferences.setMockInitialValues({'admin_id': 'farmA', 'logged_in_user_id': 'u1'});
    final a = await LocalDbService.accountScope();
    SharedPreferences.setMockInitialValues({'admin_id': 'farmB', 'logged_in_user_id': 'u9'});
    final b = await LocalDbService.accountScope();
    SharedPreferences.setMockInitialValues({'admin_id': 'farmA', 'logged_in_user_id': 'u2'});
    final c = await LocalDbService.accountScope();
    expect({a, b, c}.length, 3);
  });

  test('logged out (ids removed) never matches a real account', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await LocalDbService.accountScope(), ':');
  });
}
