import 'package:flutter/material.dart';

/// Tactical/technical domains for skills on the Skills Board.
enum SkillCategory {
  technical('Technical', Icons.sports_soccer_rounded, Color(0xFF10B981)),
  tactical('Tactical', Icons.psychology_rounded, Color(0xFF3B82F6)),
  physical('Physical', Icons.bolt_rounded, Color(0xFFF59E0B)),
  mental('Mental', Icons.military_tech_rounded, Color(0xFFA855F7)),
  custom('Custom', Icons.star_rounded, Color(0xFFEC4899));

  const SkillCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  static SkillCategory fromName(String? value) {
    return SkillCategory.values.firstWhere(
      (c) => c.name == value,
      orElse: () => SkillCategory.custom,
    );
  }
}

/// A reusable skill/feature card stored on the Skills Board.
@immutable
class SkillDefinition {
  const SkillDefinition({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
  });

  final String id;
  final String name;
  final SkillCategory category;
  final String description;

  SkillDefinition copyWith({
    String? id,
    String? name,
    SkillCategory? category,
    String? description,
  }) {
    return SkillDefinition(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'description': description,
      };

  factory SkillDefinition.fromJson(Map<String, dynamic> json) {
    return SkillDefinition(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: SkillCategory.fromName(json['category'] as String?),
      description: json['description'] as String? ?? '',
    );
  }
}

/// A skill/feature assigned to a specific player with a proficiency rating (1..100)
/// and a click counter ([count]) tracking how many times the skill was performed.
@immutable
class PlayerSkillEntry {
  const PlayerSkillEntry({
    required this.skillId,
    this.rating = 75,
    this.count = 0,
    this.notes = '',
  });

  final String skillId;
  final int rating;
  final int count;
  final String notes;

  PlayerSkillEntry copyWith({
    String? skillId,
    int? rating,
    int? count,
    String? notes,
  }) {
    return PlayerSkillEntry(
      skillId: skillId ?? this.skillId,
      rating: (rating ?? this.rating).clamp(1, 100),
      count: (count ?? this.count).clamp(0, 9999),
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'skillId': skillId,
        'rating': rating,
        'count': count,
        'notes': notes,
      };

  factory PlayerSkillEntry.fromJson(Map<String, dynamic> json) {
    return PlayerSkillEntry(
      skillId: json['skillId'] as String? ?? '',
      rating: ((json['rating'] as num?)?.toInt() ?? 75).clamp(1, 100),
      count: ((json['count'] as num?)?.toInt() ?? 0).clamp(0, 9999),
      notes: json['notes'] as String? ?? '',
    );
  }
}

/// Starter skills pre-populated on the Skills Board so coaches can begin immediately.
const List<SkillDefinition> kDefaultSkillsBoard = [
  SkillDefinition(
    id: 'skill_dribbling',
    name: '1v1 Dribbling',
    category: SkillCategory.technical,
    description: 'Beating defenders in tight spaces and wide channels',
  ),
  SkillDefinition(
    id: 'skill_finishing',
    name: 'Clinical Finishing',
    category: SkillCategory.technical,
    description: 'Composure and accuracy inside the penalty box',
  ),
  SkillDefinition(
    id: 'skill_long_pass',
    name: 'Long Passing',
    category: SkillCategory.technical,
    description: 'Switching play and breaking lines with long balls',
  ),
  SkillDefinition(
    id: 'skill_first_touch',
    name: 'First Touch',
    category: SkillCategory.technical,
    description: 'Cushioning high-speed passes under pressure',
  ),
  SkillDefinition(
    id: 'skill_set_pieces',
    name: 'Set Pieces',
    category: SkillCategory.technical,
    description: 'Free kicks, corners, and dead-ball delivery',
  ),
  SkillDefinition(
    id: 'skill_vision',
    name: 'Tactical Vision',
    category: SkillCategory.tactical,
    description: 'Spotting through-balls and progressive passing lanes',
  ),
  SkillDefinition(
    id: 'skill_pressing',
    name: 'High Pressing',
    category: SkillCategory.tactical,
    description: 'Triggering coordinated counter-press traps',
  ),
  SkillDefinition(
    id: 'skill_positioning',
    name: 'Spatial Positioning',
    category: SkillCategory.tactical,
    description: 'Holding compact defensive shape and finding half-spaces',
  ),
  SkillDefinition(
    id: 'skill_pace',
    name: 'Explosive Pace',
    category: SkillCategory.physical,
    description: 'Top sprint speed and recovery runs',
  ),
  SkillDefinition(
    id: 'skill_stamina',
    name: 'High Stamina',
    category: SkillCategory.physical,
    description: 'Sustaining intensity across 90 minutes',
  ),
  SkillDefinition(
    id: 'skill_aerial',
    name: 'Aerial Dominance',
    category: SkillCategory.physical,
    description: 'Winning defensive and attacking headers',
  ),
  SkillDefinition(
    id: 'skill_leadership',
    name: 'Leadership',
    category: SkillCategory.mental,
    description: 'Organizing teammates and driving match tempo',
  ),
  SkillDefinition(
    id: 'skill_composure',
    name: 'Composure',
    category: SkillCategory.mental,
    description: 'Calm decision-making under heavy pressing',
  ),
];
