import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/widget/comment_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CommentListWidget extends StatelessWidget {
  final List<Duty> commentList;

  const CommentListWidget({super.key, required this.commentList});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.all(16.0),
      itemCount: commentList.length,
      itemBuilder: (context, index) {
        final Duty commentData = commentList[index];
        int date = commentData.date.day;
        String weekdayString = DateFormat('EEEE').format(commentData.date);
        return Column(
          children: [
            CommentCard(
              day: date,
              weekday: weekdayString,
              comment: commentData.comment,
            ),
            const SizedBox(height: 16.0),
          ],
        );
      },
    );
  }
}
