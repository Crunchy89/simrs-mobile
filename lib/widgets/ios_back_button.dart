import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class IosBackButton extends StatelessWidget {
  const IosBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return CupertinoButton(
      key: const Key('ios-back-button'),
      padding: const EdgeInsets.only(left: 8),
      alignment: Alignment.centerLeft,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      child: Icon(CupertinoIcons.back, color: color, size: 28),
    );
  }
}
