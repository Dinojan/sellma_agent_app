import 'package:flutter/material.dart';

void showLoadingDialog(BuildContext context, {String? msg}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return Center(
        // center the popup
        child: Material(
          color: Colors.transparent, // remove default dialog background
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.all(5),
                child: Image.asset(
                  'assets/images/coin2.gif',
                  //fit: BoxFit.fitWidth,
                  width: 80, // increase image width
                  height: 80,
                ),
              ),
              if (msg != null) ...[
                Text(
                  '$msg ...',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

void hideLoadingDialog(BuildContext context) {
  Navigator.of(context, rootNavigator: true).pop();
}
