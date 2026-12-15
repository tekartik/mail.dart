import 'dart:async';
import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:tekartik_mail_tk/mail_contaktly.dart';
import 'package:tekartik_mail_tk/mail_tk.dart' show debugTkmailApi;
import 'package:test/test.dart';

void main() {
  group('server key', () {
    late List<Map<String, Object?>> sent;
    late TkmailContaktlyMailService service;

    TkmailContaktlyMailService newService() => TkmailContaktlyMailService(
      client: TkmailClientContaktly(
        uri: Uri.parse('https://contaktly.example/command'),
        app: 'contaktly_dev',
        client: MockClient((request) async {
          sent.add((jsonDecode(request.body) as Map).cast<String, Object?>());
          return http.Response(
            jsonEncode({
              'result': {'messageId': 'm1'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
      options: TkmailContaktlyServiceOptions.serverKey(
        serviceId: 'myappv1',
        key: 'FAKE_SERVER_KEY',
      ),
    );

    MailMessage message() => MailMessage(
      from: MailRecipient(email: 'from@example.com'),
      to: [MailRecipient(email: 'to@example.com')],
      subject: 'subject',
      text: 'text',
    );

    setUp(() {
      sent = [];
      service = newService();
    });

    test('one request with the key, no timestamp, no enc', () async {
      var result = await service.sendMail(message());
      expect(result.messageId, 'm1');
      expect(sent, hasLength(1));
      var body = sent.single;
      expect(body['command'], 'sendemail');
      var data = body['data'] as Map;
      expect(data['serviceId'], 'myappv1');
      expect(data['key'], 'FAKE_SERVER_KEY');
      expect(data.containsKey('timestamp'), isFalse);
      expect(data.containsKey('enc'), isFalse);
      expect(
        (((data['message'] as Map)['to'] as List).single as Map)['email'],
        'to@example.com',
      );
    });

    test('the debug log never prints the key', () async {
      var printed = <String>[];
      var saved = debugTkmailApi;
      // Read when the client is created.
      debugTkmailApi = true;
      try {
        service = newService();
        await runZoned(
          () => service.sendMail(message()),
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => printed.add(line),
          ),
        );
      } finally {
        debugTkmailApi = saved;
      }
      var log = printed.join('\n');
      expect(log, contains('to@example.com'));
      expect(log, isNot(contains('FAKE_SERVER_KEY')));
    });

    test('a server service signs nothing', () {
      var options = TkmailContaktlyServiceOptions.serverKey(
        serviceId: 'myappv1',
        key: 'k',
      );
      expect(options.encPaths, isEmpty);
      expect(() => options.encode(const []), throwsStateError);
    });
  });
}
