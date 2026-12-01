import 'package:flutter/material.dart';

import '../core/app_data.dart';

class SchoolLogo extends StatelessWidget {
  const SchoolLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppData.logoAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Logo ${AppData.schoolName}',
      errorBuilder: (_, _, _) => Icon(
        Icons.account_balance_outlined,
        size: size * .65,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
