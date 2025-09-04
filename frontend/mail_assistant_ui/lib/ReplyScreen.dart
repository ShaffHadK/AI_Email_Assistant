import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:email_classifier/EmailSummary.dart';

class ReplyScreen extends StatefulWidget {
  final EmailSummary summary;
  const ReplyScreen({super.key, required this.summary});

  @override
  State<ReplyScreen> createState() => _ReplyScreenState();
}

class _ReplyScreenState extends State<ReplyScreen> {
  final _intentController = TextEditingController();
  String? _generatedPreview;
  bool _isGeneratingPreview = false;
  bool _isSending = false;
  final String BACKEND_URL = "localhost:8000"; // <--change it accordingly

  Future<void> _generatePreview() async {
    if (_intentController.text.isEmpty) return;
    FocusScope.of(context).unfocus(); // Dismiss keyboard
    setState(() {
      _isGeneratingPreview = true;
      _generatedPreview = null;
    });

    try {
      final response = await http.post(
        Uri.parse('http://$BACKEND_URL/generate-reply'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'summary': widget.summary.summary,
          'user_intent': _intentController.text,
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() => _generatedPreview = data['generated_text']);
      } else {
        throw Exception('Server error: Failed to generate preview');
      }
    } catch (e) {
      _showErrorSnackBar('Error generating preview: ${e.toString()}');
    } finally {
      setState(() => _isGeneratingPreview = false);
    }
  }

  Future<void> _sendReply() async {
    if (_generatedPreview == null || _generatedPreview!.isEmpty) return;
    setState(() => _isSending = true);

    try {
      final response = await http.post(
        Uri.parse('http://$BACKEND_URL/send-reply'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message_id': widget.summary.id,
          'reply_text': _generatedPreview!,
        }),
      );
      if (response.statusCode == 200) {
        _showSuccessSnackBar('Reply sent successfully!');
        Navigator.of(context).pop();
      } else {
        throw Exception('Server error: Failed to send reply');
      }
    } catch (e) {
      _showErrorSnackBar('Error sending reply: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: Theme.of(context).colorScheme.error,
    ));
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: Theme.of(context).colorScheme.primary,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Draft Reply'),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildSectionCard(
            title: 'Original Email',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.summary.subject, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text("Summary: ${widget.summary.summary}", style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildSectionCard(
            title: 'Your Intent',
            child: Column(
              children: [
                TextField(
                  controller: _intentController,
                  decoration: const InputDecoration(
                    labelText: 'Your short reply intent...',
                    hintText: 'e.g., "agree, schedule for 3pm tomorrow"',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isGeneratingPreview ? null : _generatePreview,
                    icon: _isGeneratingPreview
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.auto_awesome),
                    label: Text(_isGeneratingPreview ? 'Generating...' : 'Generate Preview'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _generatedPreview != null
                ? _buildPreviewSection()
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewSection() {
    return Column(
      key: const ValueKey('preview'),
      children: [
        _buildSectionCard(
          title: 'AI Generated Preview',
          child: Text(_generatedPreview!, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: (_generatedPreview == null || _isSending) ? null : _sendReply,
            icon: _isSending
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_outlined),
            label: Text(_isSending ? 'Sending...' : 'Confirm and Send Reply'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.secondary,
              foregroundColor: Theme.of(context).colorScheme.onSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({required String title, required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[800]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 24),
            child,
          ],
        ),
      ),
    );
  }
}