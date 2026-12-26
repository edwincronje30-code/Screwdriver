import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared/shared.dart';

import '../data/listing_service.dart';
import '../data/storage_service.dart';
import '../widgets/listing_image.dart';
import '../widgets/location_cascade.dart';

/// Create/edit one listing: title, description, service tags,
/// Province->City->Suburb location, and up to 6 pictures
/// (existing URLs + newly picked files, compressed on upload).
class ListingEditScreen extends StatefulWidget {
  const ListingEditScreen({
    super.key,
    required this.catalog,
    required this.advertiserUid,
    required this.listing,
  });

  final SaLocationCatalog catalog;
  final String advertiserUid;

  /// Null = creating a new listing.
  final Listing? listing;

  @override
  State<ListingEditScreen> createState() => _ListingEditScreenState();
}

class _ListingEditScreenState extends State<ListingEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagController = TextEditingController();

  String? _province;
  String? _city;
  String? _suburb;
  List<String> _services = [];
  List<String> _existingUrls = [];
  final List<String> _removedUrls = [];
  final List<File> _pendingFiles = [];
  bool _isActive = true;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.listing == null;
  int get _imageCount => _existingUrls.length + _pendingFiles.length;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    if (listing != null) {
      _titleController.text = listing.title;
      _descriptionController.text = listing.description;
      _services = List.of(listing.services);
      _province = listing.province;
      _city = listing.city;
      _suburb = listing.suburb.isEmpty ? null : listing.suburb;
      _existingUrls = List.of(listing.imageUrls);
      _isActive = listing.isActive;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _addTag() {
    final tag = _tagController.text.trim();
    if (tag.isEmpty) return;
    if (!_services.contains(tag)) {
      setState(() => _services = [..._services, tag]);
    }
    _tagController.clear();
  }

  Future<void> _pickImages() async {
    final remaining = ListingLimits.maxImages - _imageCount;
    if (remaining <= 0) return;
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;
    setState(() {
      for (final xfile in picked.take(remaining)) {
        _pendingFiles.add(File(xfile.path));
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_province == null || _city == null) {
      setState(() => _error = 'Select a province and city/town.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final listingService = ListingService();
      final storageService = StorageService();

      // Listing id first (new doc id up-front) so image paths can use it.
      final listingId = widget.listing?.id ??
          FirebaseFirestore.instance.collection(Collections.listings).doc().id;

      final uploadedUrls = <String>[];
      for (var i = 0; i < _pendingFiles.length; i++) {
        final url = await storageService.uploadListingImage(
          file: _pendingFiles[i],
          advertiserUid: widget.advertiserUid,
          listingId: listingId,
          index: _existingUrls.length + i,
        );
        uploadedUrls.add(url);
      }

      // ListingService.saveListing stamps the live advertiser subscription
      // fields from advertisers/{uid}; rules verify they match exactly.
      final clientMap = <String, dynamic>{
        'advertiserUid': widget.advertiserUid,
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'services': _services,
        'province': _province,
        'city': _city,
        'suburb': _suburb ?? '',
        'imageUrls': [..._existingUrls, ...uploadedUrls],
        'isActive': _isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await listingService.saveListing(
        existingId: listingId,
        isNew: _isNew,
        clientMap: clientMap,
      );

      // Best-effort cleanup of removed pictures.
      for (final url in _removedUrls) {
        await storageService.deleteByUrl(url);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = 'Save failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'New Listing' : 'Edit Listing')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g. Plumber — burst geysers & leaks',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty) return 'Title is required';
                if (text.length > ListingLimits.maxTitleLength) {
                  return 'Max ${ListingLimits.maxTitleLength} characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              minLines: 4,
              maxLines: 8,
              validator: (v) => (v?.length ?? 0) > ListingLimits.maxDescriptionLength
                  ? 'Max ${ListingLimits.maxDescriptionLength} characters'
                  : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tagController,
                    decoration: const InputDecoration(
                      labelText: 'Service / tag',
                      hintText: 'e.g. Geyser repair',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addTag(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(onPressed: _addTag, child: const Text('Add')),
              ],
            ),
            if (_services.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _services
                    .map(
                      (tag) => Chip(
                        label: Text(tag),
                        deleteIcon: const Icon(Icons.close, size: 18),
                        onDeleted: () =>
                            setState(() => _services.remove(tag)),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 20),
            Text('Location', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            LocationCascade(
              catalog: widget.catalog,
              province: _province,
              city: _city,
              suburb: _suburb,
              onProvinceChanged: (v) => setState(() => _province = v),
              onCityChanged: (v) => setState(() => _city = v),
              onSuburbChanged: (v) => setState(() => _suburb = v),
            ),
            const SizedBox(height: 20),
            Text(
              'Pictures ($_imageCount/${ListingLimits.maxImages})',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_imageCount > 0)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: _imageCount,
                itemBuilder: (context, index) {
                  final isExisting = index < _existingUrls.length;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (isExisting)
                        ListingImage(
                          source: _existingUrls[index],
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined),
                        )
                      else
                        Image.file(
                          _pendingFiles[index - _existingUrls.length],
                          fit: BoxFit.cover,
                        ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: 'Remove picture',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            setState(() {
                              if (isExisting) {
                                _removedUrls.add(_existingUrls.removeAt(index));
                              } else {
                                _pendingFiles
                                    .removeAt(index - _existingUrls.length);
                              }
                            });
                          },
                        ),
                      ),
                      if (!isExisting)
                        const Positioned(
                          left: 6,
                          bottom: 6,
                          child: Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('New', style: TextStyle(fontSize: 11)),
                          ),
                        ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _imageCount >= ListingLimits.maxImages
                    ? 'Maximum ${ListingLimits.maxImages} pictures reached'
                    : 'Add Pictures from Gallery',
              ),
              onPressed:
                  _imageCount >= ListingLimits.maxImages ? null : _pickImages,
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: Text(_isActive ? 'Active — visible to public' : 'Inactive — hidden from public'),
              value: _isActive,
              onChanged: (v) => setState(() => _isActive = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isNew ? 'Create Listing' : 'Save Changes'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
