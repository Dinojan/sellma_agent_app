import 'package:flutter/material.dart';

Future<void> showAlertDialog(
  BuildContext context,
  String alertType, {
  String? msg,
}) {
  final screenWidth = MediaQuery.of(context).size.width;
  final dialogWidth = screenWidth > 600
      ? screenWidth *
            0.5 // Desktop or large screen → 50%
      : screenWidth * 0.9; // Small screens → 90%

  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: dialogWidth, // ✅ responsive width
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/images/logo.png', width: 100, height: 80),
                const SizedBox(height: 10),
                Text(
                  alertType == 'error'
                      ? 'Oops!'
                      : alertType == 'success'
                      ? 'Success!'
                      : alertType == 'warning'
                      ? 'Warning!'
                      : 'Info',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: alertType == 'error'
                        ? Colors.red
                        : alertType == 'success'
                        ? Colors.green
                        : alertType == 'warning'
                        ? Colors.orange
                        : Colors.blue,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  msg ?? '',
                  style: const TextStyle(color: Colors.black),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    hideAlertDialog(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color.fromARGB(80, 25, 115, 250),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('OK', style: TextStyle(fontSize: 18)),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void hideAlertDialog(BuildContext context) {
  Navigator.of(context, rootNavigator: true).pop();
}
