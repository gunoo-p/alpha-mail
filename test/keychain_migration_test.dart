import 'package:alpha_mail/mail/mail_account.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The mock cannot model accessibility: this checks the data survives.
  tearDown(() => MailAccount.iosForTest = null);

  test('saveAll and loadAll round-trip', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await MailAccount.saveAll([MailAccount('a@naver.com', 'pw')]);
    expect((await MailAccount.loadAll()).single.address, 'a@naver.com');
    await MailAccount.saveAll([]);
    expect(await MailAccount.loadAll(), isEmpty);
  });

  test('iOS migration keeps the saved accounts and runs once', () async {
    MailAccount.iosForTest = true;
    FlutterSecureStorage.setMockInitialValues({
      'naver': '[{"address":"a@naver.com","secret":"pw"}]',
    });
    expect((await MailAccount.loadAll()).single.address, 'a@naver.com');
    expect((await MailAccount.loadAll()).single.secret, 'pw');
  });

  test('saveRenewed replaces stored accounts only', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await MailAccount.saveAll([
      MailAccount('a@naver.com', 'old'),
      MailAccount('b@naver.com', 'pb'),
    ]);
    await MailAccount.saveRenewed([MailAccount('a@naver.com', 'new')]);
    var got = await MailAccount.loadAll();
    expect(got.map((a) => '${a.address}:${a.secret}'), [
      'a@naver.com:new',
      'b@naver.com:pb',
    ]);
    await MailAccount.saveAll([MailAccount('b@naver.com', 'pb')]);
    await MailAccount.saveRenewed([MailAccount('a@naver.com', 'new')]);
    got = await MailAccount.loadAll();
    expect(got.map((a) => a.address), ['b@naver.com']);
  });
}
