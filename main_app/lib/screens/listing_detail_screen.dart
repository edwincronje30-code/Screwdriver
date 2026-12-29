import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/app_session.dart';
import '../data/listing_service.dart';
import '../data/local_store.dart';
import '../widgets/listing_image.dart';
import '../widgets/support_footer.dart';
import 'photo_viewer_screen.dart';

/// Full Advertiser / Listing page:
/// - Up to 6 (Free) or 20 (Paid) pictures in a gallery -> fullscreen lightbox
/// - Description, Services, Non-Services (Requirement 16)
/// - Hidden "Greek" service block shown ONLY when [showGreekBlock] is true
///   (i.e. explicit search for "greek", Requirement 15)
/// - Ratings (1-5 stars) & user comment box (Requirement 17)
/// - "Flag as Possible Scam" button (Requirement 18)
/// - Global support footer
class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    required this.store,
    this.showGreekBlock = false,
  });

  final Listing listing;
  final LocalStore store;
  final bool showGreekBlock;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  final _commentController = TextEditingController();
  final _authorController = TextEditingController();
  int _selectedRating = 5;
  bool _submittingReview = false;
  bool _flagging = false;

  @override
  void initState() {
    super.initState();
    final username = AppSession.instance.username;
    if (username.isNotEmpty) {
      _authorController.text = username;
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _authorController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a comment before submitting.')),
      );
      return;
    }

    setState(() => _submittingReview = true);
    try {
      await ListingService().submitReview(
        advertiserUid: widget.listing.advertiserUid,
        rating: _selectedRating,
        comment: comment,
        authorName: _authorController.text,
        authorUid: AppSession.instance.currentUser.value?.uid,
      );
      _commentController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you! Your rating and comment were posted.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not post review: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  Future<void> _flagAsScam() async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.report_problem, color: Colors.red),
            SizedBox(width: 8),
            Expanded(child: Text('Flag as Possible Scam')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will immediately raise a flashing red alert on this advertiser’s Admin profile for urgent review.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Reason / details (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Submit Scam Flag'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !mounted) return;

    setState(() => _flagging = true);
    try {
      await ListingService().submitScamFlag(
        advertiserUid: widget.listing.advertiserUid,
        advertiserUsername: widget.listing.advertiserUsername,
        advertiserBusinessName: widget.listing.advertiserBusinessName,
        listingId: widget.listing.id,
        listingTitle: widget.listing.title,
        reason: reason,
        reporterUid: AppSession.instance.currentUser.value?.uid,
        reporterName: AppSession.instance.username,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Flagged as possible scam. Admin has been alerted immediately.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit flag: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _flagging = false);
    }
  }

  Widget _buildStarRow(int rating, {double size = 18}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (i) => Icon(
          i < rating ? Icons.star : Icons.star_border,
          color: Colors.amber.shade700,
          size: size,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = widget.listing;
    final store = widget.store;

    return Scaffold(
      appBar: AppBar(
        title: Text(listing.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: ListenableBuilder(
        listenable: store.version,
        builder: (context, _) {
          final saved = store.isInBlackBook(listing.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Gallery (up to 6 for Free / 20 for Paid)
              if (listing.imageUrls.isEmpty)
                Container(
                  height: 200,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: const Center(
                    child: Icon(Icons.image_not_supported_outlined, size: 56),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: listing.imageUrls.length,
                  itemBuilder: (context, index) {
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PhotoViewerScreen(
                            imageUrls: listing.imageUrls,
                            initialIndex: index,
                          ),
                        ),
                      ),
                      child: ListingImage(
                        source: listing.imageUrls[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 16),
              Text(listing.title, style: theme.textTheme.headlineSmall),
              if (listing.advertiserBusinessName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    listing.advertiserBusinessName,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      locationLabel(listing.province, listing.city, listing.suburb),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
                      label: Text(saved ? 'Saved to Black Book' : 'Save to Black Book'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => store.toggleBlackBook(listing),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Requirement 18: "Flag as Possible Scam" button on every Advertiser page.
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade700),
                  minimumSize: const Size.fromHeight(46),
                ),
                icon: _flagging
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.flag_outlined),
                label: const Text('Flag as Possible Scam'),
                onPressed: _flagging ? null : _flagAsScam,
              ),
              const SizedBox(height: 20),
              Text('Description', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                listing.description.isEmpty
                    ? 'No description provided.'
                    : listing.description,
              ),
              if (listing.services.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Services', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: listing.services
                      .map((s) => Chip(
                            avatar: const Icon(Icons.check, size: 16),
                            label: Text(s),
                          ))
                      .toList(),
                ),
              ],
              // Requirement 16: "Non-Services" section on each Advertiser page.
              if (listing.nonServices.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Non-Services (Not Offered)',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: listing.nonServices
                      .map((s) => Chip(
                            avatar: Icon(Icons.block,
                                size: 16, color: Colors.red.shade700),
                            label: Text(s),
                          ))
                      .toList(),
                ),
              ],
              // Requirement 15: Hidden "Greek" service block shown ONLY when
              // explicitly searched for ("greek").
              if (widget.showGreekBlock && listing.hasGreekBlock) ...[
                const SizedBox(height: 20),
                Card(
                  color: Colors.purple.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Greek Service Block',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.purple.shade900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          listing.greekDetails.trim().isNotEmpty
                              ? listing.greekDetails.trim()
                              : 'Available upon enquiry.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Updated ${formatDate(listing.updatedAt)}',
                style: theme.textTheme.bodySmall,
              ),
              const Divider(height: 36),

              // Requirement 17: Rating System & User Comment Box
              Text('Ratings & Comments', style: theme.textTheme.titleLarge),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Leave a Rating & Comment',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: List.generate(5, (i) {
                          final star = i + 1;
                          return IconButton(
                            tooltip: '$star star${star == 1 ? '' : 's'}',
                            icon: Icon(
                              star <= _selectedRating
                                  ? Icons.star
                                  : Icons.star_border,
                              color: Colors.amber.shade700,
                              size: 30,
                            ),
                            onPressed: () =>
                                setState(() => _selectedRating = star),
                          );
                        }),
                      ),
                      TextField(
                        controller: _authorController,
                        decoration: const InputDecoration(
                          labelText: 'Your Name / Username (optional)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _commentController,
                        minLines: 2,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Write a comment…',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.send),
                          label: _submittingReview
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Post Review'),
                          onPressed: _submittingReview ? null : _submitReview,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<ListingReview>>(
                stream: ListingService().watchReviews(listing.advertiserUid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final reviews = snap.data ?? const <ListingReview>[];
                  if (reviews.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('No ratings or comments yet. Be the first!'),
                    );
                  }
                  final avg = reviews
                          .map((r) => r.rating)
                          .reduce((a, b) => a + b) /
                      reviews.length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildStarRow(avg.round(), size: 22),
                          const SizedBox(width: 8),
                          Text(
                            '${avg.toStringAsFixed(1)} / 5 (${reviews.length} review${reviews.length == 1 ? '' : 's'})',
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final r in reviews)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.authorName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                _buildStarRow(r.rating, size: 16),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(r.comment),
                                const SizedBox(height: 4),
                                Text(
                                  formatDate(r.createdAt),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
