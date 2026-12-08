import 'package:flutter/material.dart';

/// Symbole statt Text: Die Oberfläche kommt ohne Sprache aus. Tests prüfen
/// gegen diese Konstanten.
abstract final class AppSymbols {
  static const confirm = Icons.check_rounded;
  static const back = Icons.arrow_back_rounded;
  static const lock = Icons.lock_rounded;
  static const delete = Icons.backspace_outlined;

  static const solvable = Icons.check_circle_rounded;
  static const correct = Icons.verified_rounded;
  static const invalid = Icons.block_rounded;

  static const boardNotFound = Icons.grid_off_rounded;
  static const noSolution = Icons.help_outline_rounded;
  static const photoUnreadable = Icons.broken_image_rounded;
  static const cameraDenied = Icons.no_photography_rounded;
  static const cameraUnavailable = Icons.videocam_off_rounded;
}
