import 'package:flutter/material.dart';

class PreviewContent extends StatelessWidget {
  const PreviewContent({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        ListTile(title: Text('Compiled from app.dart')),
        ListTile(title: Text('Loaded a sibling source file')),
      ],
    );
  }
}
