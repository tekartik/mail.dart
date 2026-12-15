import 'package:cv/cv.dart';
import 'package:tekartik_mail/mail_mixin.dart';
import 'package:tekartik_mail_tk/mail_tk_contaklty.dart';
import 'package:tekartik_mail_tk/src/constants_contaktly.dart';
import 'package:tekartik_mail_tk/src/tkmail_client_contaktly.dart';

/// Service options.
class TkmailContaktlyServiceOptions {
  /// Service id.
  final String serviceId;

  /// Enc paths
  final List<String> encPaths;

  /// Encryptor
  final String Function(List<Object?> values) encode;

  /// The bearer key of a server service, null for a public service (signed
  /// with [encPaths] and [encode]).
  final String? key;

  /// Constructor, a public service: each message signed with [encPaths] and
  /// [encode], after a timestamp request.
  TkmailContaktlyServiceOptions({
    required this.serviceId,
    required this.encPaths,
    required this.encode,
  }) : key = null;

  /// A server service: its bearer [key], held by the caller's server (never
  /// in a client), sent with each message in one request, no timestamp, no
  /// signature. The service chooses the sender; the recipients come from the
  /// message, within the service's limits.
  TkmailContaktlyServiceOptions.serverKey({
    required this.serviceId,
    required String this.key,
  }) : encPaths = const [],
       encode = _noEncode;
}

String _noEncode(List<Object?> values) =>
    throw StateError('A server service sends its key, it signs nothing');

/// Http api
class TkmailContaktlyMailService with MailServiceMixin implements MailService {
  /// Service options.
  final TkmailContaktlyServiceOptions options;

  /// AWS SES client.
  final TkmailClientContaktly client;

  /// Constructor.
  TkmailContaktlyMailService({required this.client, required this.options});

  @override
  Future<SendMailResult> sendMail(MailMessage message) async {
    var key = options.key;
    if (key != null) {
      // A server service: one request, its key instead of a signature.
      var query = ApiSendMailQueryContaktly()
        ..serviceId.v = options.serviceId
        ..message.v = message.toApiMailMessage()
        ..key.v = key;
      var request = ApiSendMailRequestContaktly()
        ..app.v = client.app
        ..command.v = commandContaktlySendEmail
        ..query.v = query;
      return SendMailResultFromApi(await client.sendEmail(request));
    }
    var getTimestampRequest = ApiGetTimestampRequestContaktly()
      ..app.v = client.app
      ..command.v = commandContaktlyGetTimestamp;
    var timestamp = (await client.getTimestamp(
      getTimestampRequest,
    )).timestamp.v!;
    var query = ApiSendMailQueryContaktly()
      ..serviceId.v = options.serviceId
      ..timestamp.v = timestamp
      ..message.v = message.toApiMailMessage();
    query.enc.v = options.encode(
      options.encPaths
          .map((path) => query.valueAtPath(keyPartsFromString(path)))
          .toList(),
    );
    var request = ApiSendMailRequestContaktly()
      ..app.v = client.app
      ..command.v = commandContaktlySendEmail
      ..query.v = query;

    var response = await client.sendEmail(request);

    return SendMailResultFromApi(response);
  }
}
