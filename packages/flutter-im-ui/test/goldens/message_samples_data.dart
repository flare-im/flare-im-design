import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';

typedef SampleJson = Map<String, dynamic>;

final _scenario = Directory('../../spec/scenarios').absolute;
List<SampleJson> readMessageSamples() {
  final json =
      jsonDecode(
            File('${_scenario.path}/message-samples.json').readAsStringSync(),
          )
          as SampleJson;
  return List<SampleJson>.from(json['cases'] as List);
}

String _url(SampleJson data, [String key = 'url']) =>
    data[key] as String? ?? '';
String? _local(String url) => url.startsWith('./message-samples-media/')
    ? '${_scenario.path}/${url.substring(2)}'
    : null;
String _imageUrl(String url) {
  final local = _local(url);
  return local == null
      ? url
      : Uri.dataFromBytes(
          File(local).readAsBytesSync(),
          mimeType: url.endsWith('.webp') ? 'image/webp' : 'image/jpeg',
        ).toString();
}

FlareImageContent _image(SampleJson data) => FlareImageContent(
  url: _imageUrl(_url(data)),
  width: (data['width'] as num?)?.toDouble(),
  height: (data['height'] as num?)?.toDouble(),
  alt: data['description'] as String?,
  animated: data['animated'] == true,
  mimeType: data['mimeType'] as String?,
);

FlareMessageContent sampleContent(SampleJson content) {
  final type = content['contentType'] as String;
  final data = content[type] as SampleJson;
  final title = data['title'] as String? ?? '';
  final id = data['id'] as String? ?? '';
  switch (type) {
    case 'text':
      return FlareTextContent(
        data['text'] as String,
        mentions: [
          for (final mention in data['mentions'] as List? ?? [])
            FlareTextMentionSpan(
              start: mention['start'] as int,
              length: mention['length'] as int,
            ),
        ],
      );
    case 'image':
      return _image(data);
    case 'image_group':
      return FlareImageGroupContent(
        images: List<SampleJson>.from(
          data['images'] as List,
        ).map(_image).toList(),
        description: data['description'] as String,
      );
    case 'video':
      return FlareVideoContent(
        url: _url(data),
        poster: _imageUrl(_url(data, 'posterUrl')),
        durationSec: data['durationSeconds'] as int,
        description: data['description'] as String?,
      );
    case 'audio':
      return FlareAudioContent(
        fileName: data['name'] as String?,
        url: _url(data),
        durationSec: data['durationSeconds'] as int,
        unplayed: data['unplayed'] == true,
      );
    case 'file':
      return FlareFileContent(
        name: data['fileName'] as String,
        url: _url(data),
        sizeBytes: data['sizeBytes'] as int,
      );
    case 'location':
      return FlareLocationContent(
        name: data['name'] as String,
        address: data['address'] as String,
        latitude: data['latitude'] as double,
        longitude: data['longitude'] as double,
      );
    case 'card':
      return FlareCardContent(
        title: title,
        userId: data['cardType'] == 'user' ? id : null,
        kind: data['cardType'] == 'user'
            ? FlareCardKind.personal
            : FlareCardKind.group,
        sourceLabel: data['sourceLabel'] as String?,
      );
    case 'link_card':
      return FlareLinkCardContent(
        url: _url(data),
        title: title,
        siteName: data['siteName'] as String?,
        readingTimeLabel: data['readingTimeLabel'] as String?,
        imageUrl: _imageUrl(_url(data, 'thumbnailUrl')),
        description: data['description'] as String?,
      );
    case 'sticker':
      return FlareStickerContent(
        url: _imageUrl(_url(data)),
        label: data['label'] as String?,
      );
    case 'emoji':
      return FlareEmojiContent(
        data['emoji'] as String,
        label: data['label'] as String?,
      );
    case 'rich_text':
      return FlareRichTextContent(
        title: title,
        docJson: data['docJson'] as String,
        plainText: data['plainText'] as String,
      );
    case 'system':
    case 'notification':
      return FlareNotificationContent(data['text'] as String);
    case 'placeholder':
      return FlarePlaceholderContent(
        data['label'] as String,
        description: data['description'] as String?,
        kind: switch (data['reason']) {
          'decrypt_failed' || 'hidden' => FlarePlaceholderKind.hidden,
          'fallback' => FlarePlaceholderKind.unsupported,
          'expired' => FlarePlaceholderKind.expired,
          _ => FlarePlaceholderKind.unknown,
        },
      );
    case 'forward':
      return FlareForwardContent(
        title: title,
        mode: FlareForwardMode.fromWire(data['mode'] as int),
        items: [
          for (final item in List<SampleJson>.from(data['items'] as List))
            FlareForwardItem(
              senderName: item['senderName'] as String,
              plainText: item['plainText'] as String,
              content: item['content'] == null
                  ? null
                  : sampleContent(item['content'] as SampleJson),
            ),
        ],
      );
    case 'app_card':
      return switch (data['cardType']) {
        'vote' => FlarePollContent(
          id: id,
          title: title,
          options: List<String>.from(data['options'] as List),
          subtitle: data['subtitle'] as String?,
          rules: switch (data['rules']) {
            {
              'multiple': final bool multiple,
              'anonymous': final bool anonymous,
              'participantCount': final int participantCount,
            } =>
              (
                multiple: multiple,
                anonymous: anonymous,
                participantCount: participantCount,
              ),
            _ => null,
          },
        ),
        'task' => FlareTaskContent(
          id: id,
          title: title,
          detail: data['detail'] as String,
          done: data['done'] as bool,
        ),
        'schedule' => FlareCalendarContent(
          id: id,
          title: title,
          timeRange: data['timeRange'] as String,
        ),
        'announcement' => FlareAnnouncementContent(
          id: id,
          title: title,
          body: data['body'] as String,
        ),
        'mini_program' => FlareMiniAppContent(
          appId: data['appId'] as String,
          title: title,
          pagePath: data['pagePath'] as String,
          description: data['description'] as String,
          thumbnailUrl: _imageUrl(_url(data, 'thumbnailUrl')),
        ),
        _ => FlareGenericContent(
          contentType: type,
          label: title,
          summary: data['summary'] as String?,
        ),
      };
    case 'custom':
      return FlareGenericContent(
        contentType: 'custom:${data['customType']}',
        label: title,
        summary: (data['summary'] as String?)?.split('\n').skip(1).join('\n'),
        payloadJson: jsonEncode(data),
      );
    case 'thread':
      return FlareGenericContent(
        contentType: type,
        label: title,
        summary: data['summary'] as String?,
      );
    default:
      throw FormatException('Unknown tagged fixture content: $type');
  }
}

FlareMessageCardAction _cardAction(SampleJson action) => FlareMessageCardAction(
  action: FlareMessageIntentAction.values.byName(action['action'] as String),
  label: action['label'] as String,
  appearance: FlareMessageCardActionAppearance.values.byName(
    action['appearance'] as String? ?? 'primary',
  ),
);

FlareMessageCardPresentation? _cardPresentation(SampleJson? data) {
  if (data == null) return null;
  return FlareMessageCardPresentation(
    kind: data['kind'] == null
        ? null
        : FlareMessageCardKind.values.byName(data['kind'] as String),
    date: switch (data['date']) {
      {'month': final String month, 'day': final String day} => (
        month: month,
        day: day,
      ),
      _ => null,
    },
    progress: switch (data['progress']) {
      {
        'completed': final int completed,
        'total': final int total,
        'label': final String label,
      } =>
        (completed: completed, total: total, label: label),
      _ => null,
    },
    note: data['note'] as String? ?? '',
    recipientName: data['recipientName'] as String?,
    amountLabel: data['amountLabel'] as String?,
    done: data['done'] as bool?,
    headerAction: data['headerAction'] == null
        ? null
        : _cardAction(data['headerAction'] as SampleJson),
    label: data['label'] as String,
    title: data['title'] as String,
    body: data['body'] as String? ?? '',
    status: data['status'] as String? ?? '',
    participants: List<String>.from(data['participants'] as List? ?? []),
    previewUrl: data['previewUrl'] == null
        ? null
        : _imageUrl(data['previewUrl'] as String),
    details: [
      for (final detail in List<SampleJson>.from(
        data['details'] as List? ?? [],
      ))
        (label: detail['label'] as String, value: detail['value'] as String),
    ],
    actions: List<SampleJson>.from(
      data['actions'] as List? ?? [],
    ).map(_cardAction).toList(),
  );
}

FlareMessageData sampleMessage(SampleJson row) {
  final id = row['id'] as String;
  final time = row['time'] as String;
  final status = FlareMessageDeliveryStatus.values.byName(
    row['status'] as String,
  );
  final summary = row['readSummary'] as SampleJson?;
  return FlareMessageData(
    id: id,
    serverId: id,
    cardPresentation: _cardPresentation(row['cardPresentation'] as SampleJson?),
    senderId: row['senderId'] as String,
    senderName: row['senderName'] as String,
    content: sampleContent(row['content'] as SampleJson),
    timeLabel: time,
    sentAtMs: DateTime.parse(
      '2025-12-13T${time.isEmpty ? '00:00' : time}:00+08:00',
    ).millisecondsSinceEpoch,
    status: status,
    uploadProgress: row['uploadProgress'] as int?,
    uploadPaused: row['transfer'] == 'paused',
    lifecycle: row['ephemeral'] != null
        ? FlareMessageLifecycle(
            ephemeral: FlareMessageEphemeralState.values.byName(
              row['ephemeral'] as String,
            ),
          )
        : null,
    replyTo: row['replyTo'] == null
        ? null
        : FlareReplyTarget(
            messageId: row['replyTo'] as String,
            senderName: row['quoteSenderName'] as String,
            summary: row['quotePreview'] as String,
          ),
    readSummary: summary == null
        ? null
        : FlareMessageReadSummary(
            total: summary['total'] as int,
            readCount: summary['readCount'] as int,
            unreadCount: summary['unreadCount'] as int,
          ),
  );
}

final sampleRenderers = <String, FlareContentBuilder>{
  'custom:plugin.call.record': (context, content, render) {
    final card =
        jsonDecode((content as FlareGenericContent).payloadJson!) as SampleJson;
    final duration = (card['duration'] as String? ?? '00:00')
        .split(':')
        .map(int.parse)
        .toList();
    return FlareCallRecordCard(
      media: card['video'] == true ? FlareCallMode.video : FlareCallMode.audio,
      scope: card['group'] == true
          ? FlareCallRecordScope.group
          : FlareCallRecordScope.single,
      state: card['live'] == true
          ? FlareCallRecordState.ongoing
          : FlareCallRecordState.ended,
      endReason: FlareCallEndReason.values.byName(
        card['result'] as String? ?? 'completed',
      ),
      durationSeconds: duration[0] * 60 + duration[1],
      joinedCount: card['count'] as int?,
      initiatorName: card['group'] == true
          ? (render.self ? '我' : render.senderName)
          : null,
      viewerIsInitiator: render.self,
      canJoin: card['canJoin'] == true,
      canCallBack: card['group'] != true,
      onJoin: () {},
      onCallBack: () {},
    );
  },
  'custom:plugin.redpacket.card': (context, content, render) {
    final packet = content as FlareGenericContent;
    final data = jsonDecode(packet.payloadJson!) as SampleJson;
    return FlareRedPacketCard(
      blessing: packet.label,
      brandName: 'Flare 红包',
      statusLabel: data['statusLabel'] as String?,
      onOpen: () {},
    );
  },
};
