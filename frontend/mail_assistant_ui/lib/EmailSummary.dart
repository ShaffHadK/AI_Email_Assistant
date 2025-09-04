// Data model for our email summaries
class EmailSummary {
  final String id;
  final String subject;
  final String summary;

  EmailSummary({required this.id, required this.subject, required this.summary});

  factory EmailSummary.fromJson(Map<String, dynamic> json) {
    return EmailSummary(
      id: json['id'],
      subject: json['subject'],
      summary: json['summary'],
    );
  }
}
