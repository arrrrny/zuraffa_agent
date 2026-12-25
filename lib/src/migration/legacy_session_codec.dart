/// Reads the retired zuraffa_agent v7 JSONL session format and maps it onto
/// pi's canonical session tree.
///
/// This is a DATA migration: no v7 code is imported, no v7 type is
/// re-declared, and nothing here writes the legacy file. The legacy JSONL is
/// parsed as raw maps (the shape the v7 `JsonlSessionStorage` wrote) and each
/// entry is converted into a pi [SessionTreeEntry], preserving the tree's
/// ids and parent links so every branch survives.
library;

import 'dart:convert';

import 'package:pi/pi.dart';

part 'legacy_session_codec/models.dart';
part 'legacy_session_codec/codec.dart';
part 'legacy_session_codec/helpers.dart';
