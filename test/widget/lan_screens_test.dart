import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_client.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_host.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_protocol.dart';
import 'package:ludo_3d/features/multiplayer/presentation/lan_lobby_screen.dart';
import 'package:ludo_3d/features/multiplayer/presentation/lan_screen.dart';

import 'app_smoke_test.dart' show app, frames;

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532); // 390 x 844 pt
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('Wi-Fi Play screen: host button, nearby rooms, join by address', (tester) async {
    phone(tester);
    await tester.pumpWidget(await app(const LanScreen()));
    await frames(tester, 5);
    expect(find.text('HOST A ROOM'), findsOneWidget);
    expect(find.text('Rooms nearby'), findsOneWidget);
    expect(find.text('JOIN'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '192.168');
    await tester.tap(find.text('JOIN'));
    await frames(tester, 3);
    expect(find.textContaining('Type the address shown on the host phone'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 2);
  });

  testWidgets('room screen: host sees address, guest joins, start enables when ready', (tester) async {
    phone(tester);
    final host = (await tester.runAsync(() => LanHost.open(
          hostName: 'Host',
          characterId: 'panda',
          rules: LudoRules.classic,
          announce: false,
          bindAddress: InternetAddress.loopbackIPv4,
          basePort: 49000 + Random().nextInt(1000),
        )))!;
    host.addresses = ['192.168.1.23'];
    await tester.pumpWidget(await app(LanLobbyScreen(host: host)));
    await frames(tester, 5);
    expect(find.text('Room open on this network'), findsOneWidget);
    expect(find.textContaining('192.168.1.23'), findsOneWidget);
    expect(find.text('Waiting for a player…'), findsNWidgets(3));
    expect(find.text('START MATCH'), findsOneWidget);

    final guest = LanClient(name: 'Asha', characterId: 'fox');
    await tester.runAsync(() async {
      await guest.connect(HostAddress('127.0.0.1', host.port));
      for (var i = 0; i < 100 && host.lobby.members.length < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await frames(tester, 3);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.textContaining('Waiting for Asha to be ready'), findsOneWidget);

    await tester.runAsync(() async {
      guest.setReady(true);
      for (var i = 0; i < 100 && !host.lobby.canStart; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await frames(tester, 3);
    expect(host.lobby.canStart, isTrue, reason: host.lobby.toJson().toString());
    expect(find.textContaining('to be ready'), findsNothing);

    await tester.runAsync(() async {
      guest.dispose();
      await host.close();
    });
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 2);
  });
}
