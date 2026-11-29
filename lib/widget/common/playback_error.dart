import 'package:flutter/material.dart';

void showPlaybackError(BuildContext context) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Lecture impossible')));
}
