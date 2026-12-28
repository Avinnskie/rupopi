import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';
import 'support/fake_shared_wallets.dart' show sharedTx;

/// Dompet bersama dengan [FirestoreSharedWalletStore] yang asli, bukan
/// penggantinya. Hanya server Firebase-nya yang tiruan.
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud sintaPhone;
  late SharedWalletProvider avi;
  late SharedWalletProvider sinta;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 5));

  Future<(FakePhoneCloud, SharedWalletProvider)> member(String name) async {
    final phone = await cloud.newPhone();
    await phone.auth.createUserWithEmailAndPassword(
      email: '$name@contoh.id',
      password: 'rahasia123',
    );
    final provider = SharedWalletProvider(
      store: FirestoreSharedWalletStore(
        firestore: phone.firestore,
        auth: phone.auth,
      ),
    );
    addTearDown(provider.dispose);
    return (phone, provider);
  }

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    (_, avi) = await member('avi');
    (sintaPhone, sinta) = await member('sinta');
    await settle();
  });

  Future<String> makeHome() async {
    final wallet = await avi.create(
      name: 'Rumah Tangga',
      theme: WalletCardTheme.yellow,
      balance: 1000000,
      myName: 'Avi',
    );
    final invite = await avi.invite(wallet.id);
    await sinta.join(await sinta.lookUp(invite.spaced), myName: 'Sinta');
    await settle();
    return wallet.id;
  }

  test('kode undangan hilang setelah dipakai', () async {
    final id = await makeHome();
    expect(cloud.pathsUnder('wallet_invites'), isEmpty);
    expect(sinta.byId(id)!.memberIds, hasLength(2));
    expect(avi.byId(id)!.member(sinta.uid!).name, 'Sinta');
  });

  test('dua orang mencatat bersamaan, saldonya tetap benar', () async {
    final id = await makeHome();
    await Future.wait([
      for (var i = 0; i < 10; i++) ...[
        avi.record(id, sharedTx('a$i', amount: 1000)),
        sinta.record(id, sharedTx('s$i', amount: 2000)),
      ],
    ]);
    await settle();
    expect(cloud.docs['shared_wallets/$id']!['balance'], 970000);
    expect(avi.byId(id)!.balance, 970000);
    expect(avi.entriesOf(id), hasLength(20));
  });

  test('catatan tanpa sinyal menyusul setelah tersambung', () async {
    final id = await makeHome();
    sintaPhone.goOffline();
    await sinta.record(id, sharedTx('s1', amount: 50000));
    expect(sinta.byId(id)!.balance, 950000);
    expect(avi.byId(id)!.balance, 1000000);

    await avi.record(id, sharedTx('a1', amount: 100000));
    await sintaPhone.goOnline();
    await settle();
    expect(avi.byId(id)!.balance, 850000);
    expect(sinta.byId(id)!.balance, 850000);
    expect(avi.entriesOf(id), hasLength(2));
  });

  test('isi struk yang aneh dari anggota lain tidak merusak daftar', () async {
    final id = await makeHome();
    await avi.record(id, sharedTx('a1', amount: 100000));
    final broken = {
      ...cloud.docs['shared_wallets/$id/entries/a1']!,
      'id': 'aneh',
      'receiptItems': [
        {'name': 1, 'quantity': 'x', 'price': 'gratis'},
        'bukan map',
      ],
    };
    cloud.docs['shared_wallets/$id/entries/aneh'] = broken;
    await avi.record(id, sharedTx('a2', amount: 1000));
    await settle();
    expect(sinta.entriesOf(id), hasLength(3));
  });

  test('menghapus akun: dompet sendiri hilang, namanya di bekas dompet '
      'bersama juga', () async {
    final id = await makeHome();
    await avi.create(
      name: 'Sendiri',
      theme: WalletCardTheme.mint,
      balance: 0,
      myName: 'Avi',
    );
    await avi.record(id, sharedTx('a1', amount: 1000));
    final uid = avi.uid!;
    await avi.leaveAllForAccountDeletion();
    await settle();

    expect(sinta.wallets, hasLength(1));
    final home = cloud.docs['shared_wallets/$id']!;
    expect(home['memberIds'], [sinta.uid]);
    expect(home['ownerId'], sinta.uid);
    expect(home['members'][uid]['name'], 'Akun dihapus');
    expect(
      cloud.pathsUnder('shared_wallets').where((p) {
        return p.split('/').length == 2;
      }),
      hasLength(1),
    );
  });
}
