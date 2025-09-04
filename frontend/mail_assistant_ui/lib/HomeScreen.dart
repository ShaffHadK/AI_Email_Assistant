import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:email_classifier/EmailSummary.dart';
import 'package:email_classifier/EmailSummaryCard.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<EmailSummary> _summaries = [];
  WebSocketChannel? _channel;
  bool _isConnected = false;
  final String BACKEND_URL = "localhost:8000";  // <--change it accordingly

  @override
  void initState() {
    super.initState();
    _connectWebSocket();
  }

  void _connectWebSocket() {
    print('Attempting to connect to WebSocket at ws://$BACKEND_URL/ws');
    try {
      _channel = WebSocketChannel.connect(Uri.parse('ws://$BACKEND_URL/ws'));
      setState(() => _isConnected = true);

      _channel!.stream.listen(
            (message) {
          print('🎉 MESSAGE RECEIVED: $message');
          setState(() {
            _summaries.insert(0, EmailSummary.fromJson(jsonDecode(message)));
          });
        },
        onDone: () {
          print('🛑 WebSocket connection closed.');
          if (mounted) {
            setState(() => _isConnected = false);
            Future.delayed(const Duration(seconds: 5), _connectWebSocket);
          }
        },
        onError: (error) {
          print('❌ WEBSOCKET ERROR: $error');
          if (mounted) {
            setState(() => _isConnected = false);
            Future.delayed(const Duration(seconds: 5), _connectWebSocket);
          }
        },
      );
    } catch (e) {
      print('❌ FAILED TO INITIATE WEBSOCKET: $e');
    }
  }

  @override
  void dispose() {
    _channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inbox Summaries'),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20.0),
            child: Tooltip(
              message: _isConnected ? 'Connected' : 'Disconnected',
              child: Icon(
                Icons.circle,
                color: _isConnected ? Theme.of(context).colorScheme.primary : Colors.redAccent,
                size: 14,
              ),
            ),
          )
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _summaries.isEmpty
            ? _buildEmptyState()
            : _buildSummariesList(),
      ),
    );
  }

  Widget _buildSummariesList() {
    return ListView.builder(
      key: const ValueKey('summariesList'),
      padding: const EdgeInsets.all(8),
      itemCount: _summaries.length,
      itemBuilder: (context, index) {
        return EmailSummaryCard(summary: _summaries[index]);
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      key: const ValueKey('emptyState'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.mark_email_unread_outlined, size: 80, color: Colors.grey[700]),
          const SizedBox(height: 20),
          Text(
            'Waiting for new business emails...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}