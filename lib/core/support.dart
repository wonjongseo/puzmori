import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'text.dart';

const supportAddress = 'visionwill3322@gmail.com';
const _channel = MethodChannel('puzmori/support');

String supportSubject(int language, {required bool bug}) =>
    'Puzmori - ${tr(bug ? 'supportBug' : 'supportInquiry', language)}';

String supportBody(
  int language, {
  required bool bug,
  required String platform,
}) => [
  tr(bug ? 'supportBugTemplate' : 'supportInquiryTemplate', language),
  '',
  'Platform: $platform',
  tr('supportVersion', language),
].join('\n');

Uri supportUri(String subject, String body) => Uri(
  scheme: 'mailto',
  path: supportAddress,
  query:
      'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
);

Future<void> showSupport(
  BuildContext context,
  int language, {
  required bool bug,
}) async {
  final subject = supportSubject(language, bug: bug);
  final body = supportBody(
    language,
    bug: bug,
    platform: Theme.of(context).platform.name,
  );
  await showDialog<void>(
    context: context,
    builder: (_) =>
        _SupportDialog(language: language, subject: subject, body: body),
  );
}

class _SupportDialog extends StatefulWidget {
  const _SupportDialog({
    required this.language,
    required this.subject,
    required this.body,
  });
  final int language;
  final String subject;
  final String body;

  @override
  State<_SupportDialog> createState() => _SupportDialogState();
}

class _SupportDialogState extends State<_SupportDialog> {
  bool opening = false;
  String? notice;
  String t(String key) => tr(key, widget.language);

  Future<void> _open() async {
    if (opening) return;
    setState(() {
      opening = true;
      notice = null;
    });
    bool opened = false;
    try {
      opened =
          await _channel.invokeMethod<bool>('openEmail', {
            'uri': supportUri(widget.subject, widget.body).toString(),
            'subject': widget.subject,
            'body': widget.body,
          }) ??
          false;
    } on PlatformException {
      // A device may have no configured mail app.
    } on MissingPluginException {
      // Unsupported host: the copy actions remain available.
    }
    if (!mounted) return;
    setState(() {
      opening = false;
      if (!opened) notice = t('supportUnavailable');
    });
  }

  Future<void> _copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (mounted) setState(() => notice = t('supportCopied'));
    } on PlatformException {
      if (mounted) setState(() => notice = t('supportCopyFailed'));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.subject),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('supportExplain')),
          const SizedBox(height: 12),
          const SelectableText(supportAddress),
          const SizedBox(height: 12),
          SelectableText(widget.body),
          if (notice != null) ...[
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Text(notice!)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: opening ? null : () => Navigator.pop(context),
        child: Text(t('cancel')),
      ),
      TextButton(
        onPressed: opening ? null : () => _copy(supportAddress),
        child: Text(t('supportCopyAddress')),
      ),
      TextButton(
        onPressed: opening
            ? null
            : () => _copy('${widget.subject}\n\n${widget.body}'),
        child: Text(t('supportCopyDraft')),
      ),
      FilledButton.icon(
        onPressed: opening ? null : _open,
        icon: const Icon(Icons.mail_outline_rounded),
        label: Text(t('supportOpenMail')),
      ),
    ],
  );
}
