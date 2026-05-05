import 'package:flutter/material.dart';

Future<void> showSuccessAnimation(BuildContext context, Color color) async {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text(
        "İşlem Başarılı",
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

Future<bool?> showGlassConfirmDialog(
  BuildContext context,
  String title,
  String message,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text("İptal"),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text("Onayla"),
        ),
      ],
    ),
  );
}
