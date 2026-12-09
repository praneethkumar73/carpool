import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/review_and_support_models.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _category = 'Booking Support';
  bool _submitting = false;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitTicket(String uid) async {
    if (_subjectCtrl.text.trim().isEmpty || _descCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both subject and description.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref.read(chatSocialRepositoryProvider).createSupportTicket(
            uid: uid,
            category: _category,
            subject: _subjectCtrl.text,
            description: _descCtrl.text,
          );
      _subjectCtrl.clear();
      _descCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Support ticket submitted! Our team will respond shortly.'),
          backgroundColor: AppColors.tealAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Customer Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Frequently Asked Questions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const ExpansionTile(
            title: Text('How do UPI & Razorpay payments work?'),
            children: [
              Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Passengers pay securely via UPI, Debit/Credit Card, or Net Banking through Razorpay. Funds are held until trip completion and settled to the driver after deducting the platform service fee.',
                ),
              ),
            ],
          ),
          const ExpansionTile(
            title: Text('What is the cancellation & refund policy?'),
            children: [
              Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Cancellations made more than 24 hours before departure receive a 100% refund. Cancellations between 2 and 24 hours receive a 50% refund. Driver cancellations always trigger a 100% passenger refund.',
                ),
              ),
            ],
          ),
          const ExpansionTile(
            title: Text('How do I get the Verified Driver badge?'),
            children: [
              Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Verify your +91 mobile number via OTP, verify your email, and upload your Government ID and Indian Driving Licence under Profile > Identity & Driver Verification.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Raise a Support Ticket',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (user == null)
            const Text('Sign in to submit and track support tickets.')
          else ...[
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: const [
                DropdownMenuItem(value: 'Booking Support', child: Text('Booking Support')),
                DropdownMenuItem(value: 'Payment & Refund', child: Text('Payment & Refund')),
                DropdownMenuItem(value: 'Account & KYC', child: Text('Account & KYC')),
                DropdownMenuItem(value: 'Safety Incident', child: Text('Safety Incident')),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subjectCtrl,
              decoration: const InputDecoration(labelText: 'Subject'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Describe your issue'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submitting ? null : () => _submitTicket(user.uid),
              child: Text(_submitting ? 'Submitting...' : 'Submit Ticket'),
            ),
            const SizedBox(height: 20),
            const Text(
              'My Support Tickets',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<SupportTicketModel>>(
              stream: ref.read(chatSocialRepositoryProvider).watchSupportTickets(user.uid),
              builder: (context, snap) {
                if (!snap.hasData) return const AppLoadingView();
                final tickets = snap.data!;
                if (tickets.isEmpty) {
                  return const Text('No support tickets raised yet.',
                      style: TextStyle(color: AppColors.textMuted));
                }
                return Column(
                  children: tickets
                      .map((t) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(t.subject, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${t.category} • ${t.description}'),
                                  if (t.adminResponse != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        'Admin Reply: ${t.adminResponse}',
                                        style: const TextStyle(
                                          color: AppColors.tealAccent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              trailing: Chip(label: Text(t.status.toUpperCase())),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
