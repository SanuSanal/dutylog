import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/widget/comment_card.dart';
import 'package:flutter/material.dart';

class CommentListWidget extends StatelessWidget {
  final List<Duty> commentList;

  const CommentListWidget({super.key, required this.commentList});

  @override
  Widget build(BuildContext context) {
    if (commentList.isEmpty) return const SizedBox(height: 16);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text('Comments', style: Theme.of(context).textTheme.titleLarge),
          for (final duty in commentList) CommentCard(duty: duty),
        ],
      ),
    );
  }
}
