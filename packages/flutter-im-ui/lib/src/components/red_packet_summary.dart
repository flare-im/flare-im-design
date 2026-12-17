import 'package:flutter/material.dart';

import '../models/plugin_view.dart';
import 'flare_result_view.dart';

/// A packet's server facts or the exact draft being reviewed.
Widget flareRedPacketSummary(List<(String, String)> rows, {Key? key}) =>
    FlareDescriptionRows(
      key: key,
      variant: FlareDescriptionRowsVariant.aligned,
      fields: [
        for (final (label, value) in rows)
          FlarePluginField(label: label, value: value),
      ],
    );
