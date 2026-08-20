import 'package:flutter/material.dart';

import '../../../utils/utils.dart';

class ServerDot extends StatelessWidget {
  const ServerDot({super.key, required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: mainColorsList[index % mainColorsList.length],
        shape: BoxShape.circle,
      ),
    );
  }
}

class ServerDots extends StatelessWidget {
  const ServerDots({
    super.key,
    required this.serverUrls,
    required this.allServers,
    this.size = 6.0,
  });

  final List<String> serverUrls;
  final List<String> allServers;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: serverUrls.map((url) {
        final idx = allServers.indexOf(url);
        if (idx == -1) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(right: kDefaultPadding / 4 - 2),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: mainColorsList[idx % mainColorsList.length],
              shape: BoxShape.circle,
            ),
          ),
        );
      }).toList(),
    );
  }
}
