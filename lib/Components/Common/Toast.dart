import 'package:flutter/material.dart';

void showToast(BuildContext context, String message) {
  ScaffoldMessengerState? m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(milliseconds: 2400),
        margin: EdgeInsets.fromLTRB(18, 0, 18, 110),
      ),
    );
}
