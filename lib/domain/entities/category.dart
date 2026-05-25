import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Download category entity
class Category extends Equatable {
  final String id;
  final String name;
  final String? iconName;
  final Color color;
  final String? savePath;
  final List<String> extensions; // file extensions this category matches
  final int sortOrder;
  final bool isSystem; // system categories cannot be deleted

  const Category({
    required this.id,
    required this.name,
    this.iconName,
    this.color = const Color(0xFF2563EB),
    this.savePath,
    this.extensions = const [],
    this.sortOrder = 0,
    this.isSystem = false,
  });

  @override
  List<Object?> get props => [id, name, iconName, savePath, extensions, sortOrder];

  @override
  String toString() => 'Category($id, $name)';
}
